import Foundation

/// Recordings of one instrument, note by note.
final class Instrument: @unchecked Sendable {
    private struct Key { let note: Double, layer: Int, recording: Recording }
    private let keys: [Key], layers: Int
    let lowest: Double, highest: Double
    private(set) var stray: [String] = []

    /// - Parameters:
    ///   - words: what the path of the recordings contains
    ///   - octave: how many octaves the notes sound above their name
    ///   - layers: words for the ways of playing, from soft to loud
    ///   - bars: whether it is made of bars or bells, whose overtones say nothing about the note
    init(_ words: String..., octave: Int, layers: [String] = [""], bars: Bool = false, quiet: Double = -34) {
        let names = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11]
        let form = try! NSRegularExpression(pattern: "(?:^|[_ -])([A-G])(#?)(-?[0-9])(?=[_ .-]|$)")
        let files = Shelf.shared.all.filter { f in words.allSatisfy { f.contains($0) } }
        var all = [Key?](repeating: nil, count: files.count), odd: [String] = []
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: files.count) { i in
            let file = (files[i] as NSString).lastPathComponent
            guard let layer = layers.firstIndex(where: { $0.isEmpty || file.contains($0) }), let m = form.matches(in: file, range: NSRange(file.startIndex..., in: file)).last else { return }
            func part(_ k: Int) -> String { String(file[Range(m.range(at: k), in: file)!]) }
            let n = Double(names[part(1)]! + (part(2) == "#" ? 1 : 0) + 12 * (Int(part(3))! + 1 + octave)), r = Shelf.shared.take(files[i], quiet: quiet)
            // No player is perfectly in tune with another, and now and then a recording has the wrong name.
            let off = r.distance(from: n, overtones: bars ? 1 : 6)
            r.off = off ?? 0
            lock.withLock { all[i] = Key(note: n, layer: layer, recording: r); if abs(off ?? 9) > 0.45 { odd.append("\(file) \(off.map { String(format: "%+.2f", $0) } ?? "?")") } }
        }
        keys = all.compactMap { $0 }
        precondition(!keys.isEmpty, "no recordings of \(words)")
        self.layers = layers.count; stray = odd
        lowest = keys.map(\.note).min()!; highest = keys.map(\.note).max()!
    }

    /// The recording closest to a note, and how far it has to be moved. `strength` is 0 … 1, `turn` changes between several takes.
    func pick(_ note: Double, _ strength: Double = 0.7, turn: Int = 0) -> (Recording, Double) {
        let wanted = min(layers - 1, Int(strength * Double(layers)))
        func cost(_ k: Key) -> Double { abs(k.note - note) + Double(abs(k.layer - wanted)) * 2.5 }
        let best = keys.map(cost).min()!, close = keys.filter { cost($0) < best + 0.01 }, k = close[turn % close.count]
        return (k.recording, note - k.note)
    }
}

extension Mix {
    /// Plays a recording at an even loudness: 0 dB is the same for a gong and for a fingertip.
    mutating func play(_ r: Recording, _ s: Stroke) {
        var s = s
        s.gain -= 20 * log10(r.loud) + 20
        add(r, s)
    }
    mutating func play(_ i: Instrument, _ note: Double, _ strength: Double, turn: Int, _ s: Stroke) {
        let (r, move) = i.pick(note, strength, turn: turn)
        var s = s
        s.pitch += move
        play(r, s)
    }
    mutating func play(_ i: Instrument, _ note: Double, _ strength: Double, _ s: Stroke) { play(i, note, strength, turn: 0, s) }
    mutating func play(_ i: Instrument, _ note: Double, turn: Int, _ s: Stroke) { play(i, note, 0.7, turn: turn, s) }
    mutating func play(_ i: Instrument, _ note: Double, _ s: Stroke) { play(i, note, 0.7, turn: 0, s) }
}
