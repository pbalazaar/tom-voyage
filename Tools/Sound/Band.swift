import Foundation

/// One note of a tune, after the bars have been put in the order in which the band plays them.
struct Event {
    var at: Double, long: Double, pitch: Double, strength: Double   // in quarters
    let staff: Int, section: Int
    let beat: Double                    // where in the bar
    let bar: Int                        // counted within the section
    /// Counted from the top and from the bottom among the notes that begin together in one staff.
    let above: Int, below: Int
    /// Whether a higher note of the same staff is still held, so that this one only accompanies it.
    let covered: Bool
    var top: Bool { above == 0 && !covered }
    var low: Bool { below == 0 }
    var alone: Bool { above + below == 0 }
}

/// Somebody in the band: how the instrument is played.
final class Voice: @unchecked Sendable {
    let long: Instrument?, short: Instrument?
    /// Notes shorter than this are tongued or plucked, in seconds.
    let swap: Double
    let attack: Double, release: Double
    /// How long a struck or plucked note rings on.
    let ring: Double
    let lowest: Double, highest: Double

    init(long: Instrument? = nil, short: Instrument? = nil, swap: Double = 0.24, attack: Double = 0.012, release: Double = 0.09, ring: Double = 0, range: ClosedRange<Double>) {
        self.long = long; self.short = short; self.swap = swap; self.attack = attack; self.release = release; self.ring = ring
        lowest = range.lowerBound; highest = range.upperBound
    }

    func play(_ m: inout Mix, _ note: Double, _ strength: Double, at: Double, for seconds: Double, gain: Double, pan: Double, turn: Int) {
        var note = note
        while note < lowest { note += 12 }
        while note > highest { note -= 12 }
        if let i = seconds < swap ? short ?? long : long ?? short {
            let (r, move) = i.pick(note, strength, turn: turn)
            // A blown or bowed note needs a moment to speak. The player begins earlier, so that it is there on the beat.
            let early = ring > 0 ? 0 : min(r.rise, i === short ? 0.03 : 0.06), from = max(0, r.rise - early) * (ring > 0 ? 0 : 1)
            m.play(r, Stroke(at: at - early, gain: gain, pitch: move, from: from, length: max(0.05, seconds + early) + ring, attack: ring > 0 ? 0.0008 : from > 0 ? max(0.02, attack) : attack, release: release, pan: pan))
        }
    }
}

/// What one player reads from the score.
struct Part {
    let voice: Voice
    /// How loud the part is as a whole, against the melody, in decibels.
    let level: Double
    let pan: Double
    /// Decides for each note whether to play it, and how many semitones away.
    let reads: (Event) -> Double?
    /// How much of its length a note keeps.
    var hold = 1.0
}

struct Beat { let prop: String, at: Double, gain: Double, stroke: Stroke }

struct Tune {
    let name: String, score: String
    /// The bars to be played, in order; every range begins a new section.
    let form: [Range<Int>]
    let tempo: Double
    /// How the tempo breathes: 1 is even, 1.1 a tenth slower. Gets the section, its length in bars and the place within it.
    var breath: (Int, Double, Double) -> Double = { _, _, _ in 1 }
    let parts: [Part]
    /// The drummer's pattern for a bar, from the section, the bar and the number of bars in the section.
    var drums: (Int, Int, Int) -> [Beat] = { _, _, _ in [] }
    var drumLevel = -13.0
    var loud = -18.0
    var tail = 0.9, wet = -11.0
    var change: (inout [Event]) -> Void = { _ in }
}

/// Plays tunes so that their end leads into their beginning.
final class Band: @unchecked Sendable {
    let scores = NSString(string: "~/Library/Caches/tom-voyage/scores").expandingTildeInPath
    var report: [String] = []

    func events(_ t: Tune) -> (events: [Event], bar: Double, length: Double) {
        let s = Score(scores + "/" + t.score), bar = Double(s.meter[0].1) * 4 / Double(s.meter[0].2)
        var out: [Event] = [], start = 0.0
        for (k, bars) in t.form.enumerated() {
            let from = Double(bars.lowerBound) * bar, to = Double(bars.upperBound) * bar
            let inside = s.notes.filter { $0.at >= from - 0.02 && $0.at < to - 0.02 }
            for n in inside {
                let staff = inside.filter { $0.staff == n.staff }, mates = staff.filter { abs($0.at - n.at) < 0.04 }, at = n.at - from
                out.append(Event(at: start + at, long: n.long, pitch: Double(n.pitch), strength: n.strength, staff: n.staff, section: k, beat: (at + 0.001).truncatingRemainder(dividingBy: bar), bar: Int((at + 0.02) / bar),
                                 above: mates.filter { $0.pitch > n.pitch }.count, below: mates.filter { $0.pitch < n.pitch }.count,
                                 covered: staff.contains { $0.pitch > n.pitch && $0.at < n.at - 0.04 && $0.at + $0.long > n.at + 0.12 }))
            }
            start += to - from
        }
        t.change(&out)
        return (out, bar, start)
    }

    func record(_ t: Tune, only: Int? = nil) -> Mix {
        let (events, bar, length) = events(t)
        // From quarters to seconds, in steps of a sixteenth.
        let steps = Int(length * 4)
        var clock = [0.0], begin = 0.0
        for bars in t.form {
            let n = Double(bars.count) * bar
            for i in 0..<Int(n * 4) { clock.append(clock.last! + 15 / t.tempo * t.breath(t.form.firstIndex(of: bars)!, Double(bars.count), Double(i) / 4 / bar)) }
            begin += n
        }
        func time(_ q: Double) -> Double {
            let x = q * 4, i = min(steps, Int(x))
            return i >= steps ? clock[steps] + (x - Double(steps)) * 15 / t.tempo : clock[i] + (clock[i + 1] - clock[i]) * (x - Double(i))
        }
        let total = time(length), room = Room(size: (13, 9, 6), tail: t.tail, seed: 11)
        var stems = [Mix?](repeating: nil, count: t.parts.count + 1)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: t.parts.count + 1) { p in
            if let only, only != p { return }
            // A moment before the beginning, because some players start early.
            var m = Mix(total + 5), dice = Dice(UInt64(p * 7919 + 17)), turn = 0
            let lead = 0.2
            if p < t.parts.count {
                let part = t.parts[p]
                for e in events {
                    guard let move = part.reads(e) else { continue }
                    let a = time(e.at), long = (time(e.at + e.long) - a) * part.hold
                    // The first beat of a bar weighs a little more than the rest.
                    let weight = e.beat < 0.05 ? 0.8 : (e.beat * 2).truncatingRemainder(dividingBy: 1) > 0.05 ? -0.9 : 0
                    part.voice.play(&m, e.pitch + move, e.strength, at: lead + max(-0.15, a + dice.bell() * 0.007), for: long, gain: (e.strength - 0.7) * 22 + weight + dice.bell() * 0.8, pan: part.pan, turn: turn)
                    turn += 1
                }
            } else {
                var at = 0.0
                for (k, bars) in t.form.enumerated() { for b in 0..<bars.count {
                    for x in t.drums(k, b, bars.count) {
                        guard let path = Shelf.shared.all.first(where: { ($0 as NSString).lastPathComponent.hasPrefix(x.prop) }) else { fatalError("no prop \(x.prop)") }
                        var s = x.stroke
                        s.at = lead + max(-0.15, time(at + x.at) + dice.bell() * 0.005); s.gain += x.gain + dice.bell()
                        m.play(Shelf.shared.take(path), s)
                    }
                    at += bar
                } }
            }
            // The end rings on into the beginning.
            let n = Int((total * rate).rounded()), skip = Int(lead * rate)
            var round = Mix(0); round.l = Array(m.l[skip..<skip + n]); round.r = Array(m.r[skip..<skip + n])
            for i in skip + n..<m.l.count where i - skip - n < n { round.l[i - skip - n] += m.l[i]; round.r[i - skip - n] += m.r[i] }
            for i in 0..<skip { round.l[n - skip + i] += m.l[i]; round.r[n - skip + i] += m.r[i] }
            if round.peak > 0 { round.scale((p < t.parts.count ? t.parts[p].level : t.drumLevel) - 20 - round.overall()) }
            lock.withLock { stems[p] = round }
        }
        var m = Mix(0)
        for s in stems { if let s { if m.l.isEmpty { m = s } else { m.add(s) } } }
        // The room, too, goes round.
        var twice = Mix(0); twice.l = m.l + m.l; twice.r = m.r + m.r
        var wet = room.echo(twice)
        wet.filter { .low(cut: 160) }; wet.filter { .high(cut: 6500) }
        wet.l = Array(wet.l[m.l.count...]); wet.r = Array(wet.r[m.r.count...])
        m.add(wet, t.wet)
        m.scale(t.loud - m.overall())
        m.limit(-1.5)
        return m
    }
}
