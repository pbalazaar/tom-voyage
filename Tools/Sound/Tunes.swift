import Foundation

/// Famous old pieces, arranged for a small theatre band of the 1930s.
final class Library: @unchecked Sendable {
    // MARK: The players

    private lazy var piano = Voice(long: Instrument("Upright Piano, Knight/Sustains/Player_vl", octave: 1, layers: ["vl1", "vl2"]), release: 0.16, ring: 0.03, range: 21...105)
    private lazy var clarinet = Voice(long: Instrument("Clarinet/susLong", octave: 1), short: Instrument("Clarinet/stac", octave: 1), swap: 0.2, range: 50...92)
    private lazy var flute = Voice(long: Instrument("Flute/susvib", octave: 1), short: Instrument("Flute/stac", octave: 1), swap: 0.2, range: 60...96)
    private lazy var piccolo = Voice(long: Instrument("Piccolo/", "sustain", octave: 1), short: Instrument("Piccolo/", "staccato", octave: 1), swap: 0.25, range: 74...106)
    private lazy var muted = Voice(long: Instrument("straightM-sus", octave: 1), attack: 0.008, release: 0.07, range: 53...84)
    private lazy var trumpet = Voice(long: Instrument("Trumpet/susvib", octave: 1), short: Instrument("Trumpet/stac", octave: 1, layers: ["v2", "v3"]), swap: 0.3, range: 53...84)
    private lazy var trombone = Voice(long: Instrument("OldTrombone/Vibrato", octave: 1), release: 0.12, range: 40...67)
    private lazy var tuba = Voice(short: Instrument("Tuba/stac", octave: 1), swap: 99, release: 0.12, range: 29...58)
    private lazy var oboe = Voice(short: Instrument("Oboe/Stacc", octave: 1, layers: ["v2", "v3"]), swap: 99, range: 58...89)
    private lazy var bassoon = Voice(short: Instrument("Bassoon/stac", octave: 1), swap: 99, range: 34...70)
    private lazy var violin = Voice(long: Instrument("Solo Violin/Arco Vib", octave: 0), short: Instrument("Solo Violin/spic", octave: 1), swap: 0.22, attack: 0.02, release: 0.11, range: 55...100)
    private lazy var plucked = Voice(short: Instrument("Solo Violin/Pizz", octave: 0, layers: ["_p_", "_f_"]), swap: 99, release: 0.2, ring: 0.5, range: 55...96)
    private lazy var violas = Voice(short: Instrument("Viola Section/pizz", octave: 1, layers: ["v1", "v2"]), swap: 99, release: 0.2, ring: 0.5, range: 48...86)
    private lazy var cellos = Voice(short: Instrument("Cello Section/pizzT", octave: 1), swap: 99, release: 0.25, ring: 0.6, range: 36...76)
    private lazy var bass = Voice(short: Instrument("Solo Contrabass/Pizz", octave: 1), swap: 99, release: 0.2, ring: 0.12, range: 28...55)
    private lazy var banjo = Voice(short: Instrument("Banjo_Common", octave: -1), swap: 99, release: 0.07, ring: 0, range: 40...74)
    private lazy var harp = Voice(short: Instrument("Concert Harp/", octave: 0), swap: 99, release: 0.6, ring: 1.6, range: 31...100)
    private lazy var vibes = Voice(short: Instrument("Vibes_soft", octave: 1, bars: true), swap: 99, release: 0.4, ring: 0.5, range: 56...89)
    private lazy var glock = Voice(short: Instrument("/Glockenspiel/", octave: 1, layers: ["soft", "medium"], bars: true), swap: 99, release: 0.5, ring: 0.6, range: 79...108)
    private lazy var marimba = Voice(short: Instrument("/Marimba/", octave: 1, layers: ["soft", "med"], bars: true), swap: 99, release: 0.2, ring: 0.3, range: 41...96)
    private lazy var xylophone = Voice(short: Instrument("Xylophone/", octave: 1, layers: ["pp"], bars: true), swap: 99, release: 0.15, ring: 0.2, range: 67...108)

    /// For checking that all of them are in tune.
    var everybody: [(String, Voice)] {
        [("piano", piano), ("clarinet", clarinet), ("flute", flute), ("piccolo", piccolo), ("muted trumpet", muted), ("trumpet", trumpet), ("trombone", trombone), ("tuba", tuba), ("oboe", oboe), ("bassoon", bassoon),
         ("violin", violin), ("plucked violin", plucked), ("violas", violas), ("cellos", cellos), ("bass", bass), ("banjo", banjo), ("harp", harp), ("vibes", vibes), ("glock", glock), ("marimba", marimba), ("xylophone", xylophone)]
    }

    // MARK: Ways of reading

    /// Everything in one staff.
    private func all(_ staff: Int, _ up: Double = 0) -> (Event) -> Double? { { $0.staff == staff ? up : nil } }
    /// The melody: the top note of the upper staff, in some of the sections.
    private func melody(_ sections: Set<Int>, _ up: Double = 0) -> (Event) -> Double? { { $0.staff == 0 && $0.top && sections.contains($0.section) ? up : nil } }
    /// The note below the melody, so that two can play together.
    private func second(_ sections: Set<Int>, _ up: Double = 0) -> (Event) -> Double? { { $0.staff == 0 && $0.above == 1 && !$0.covered && sections.contains($0.section) ? up : nil } }
    /// The deepest note of the lower staff where it is a bass and not a chord.
    private func deep(_ below: Double = 52, _ sections: Set<Int>? = nil) -> (Event) -> Double? {
        { $0.staff == 1 && $0.low && $0.pitch < below && sections?.contains($0.section) ?? true ? 0 : nil }
    }
    /// What the left hand strikes after the beat.
    private func chords(_ from: Double = 50) -> (Event) -> Double? { { $0.staff == 1 && !$0.alone && $0.pitch >= from ? 0 : nil } }

    // MARK: Drums

    private func hat(_ at: Double, _ gain: Double = 0) -> Beat { Beat(prop: "hh_foot_vl3_rr\(Int(at * 2) % 2 + 1)", at: at, gain: gain, stroke: Stroke(length: 0.12, release: 0.08)) }
    private func brush(_ at: Double, _ gain: Double = 0) -> Beat { Beat(prop: "snare_hit_vl4_rr\(Int(at * 4) % 2 + 1)_top", at: at, gain: gain, stroke: Stroke(length: 0.1, release: 0.08, low: 250)) }
    private func kick(_ at: Double, _ gain: Double = 0) -> Beat { Beat(prop: "marching_kick_vl4_rr\(Int(at) % 2 + 1)", at: at, gain: gain, stroke: Stroke(length: 0.16, release: 0.1)) }
    private func splash(_ at: Double, _ gain: Double = 0) -> Beat { Beat(prop: "splash_vl4_rr1", at: at, gain: gain, stroke: Stroke(length: 0.4, release: 0.5)) }
    private func block(_ at: Double, _ gain: Double = 0, _ pitch: Double = 0) -> Beat { Beat(prop: "wood_click_mp", at: at, gain: gain, stroke: Stroke(pitch: pitch, length: 0.1, release: 0.08)) }

    /// Two quarters: the foot on the beat, a brush after it, a little roll into every eighth bar.
    private func ragtime(_ blocks: Set<Int> = []) -> (Int, Int, Int) -> [Beat] {
        { [self] section, bar, bars in
            var b = [kick(0, 0), kick(1, -3), brush(0.5, -4), brush(1.5, -2), hat(0.5, -5), hat(1.5, -5)]
            if bar == 0 && section > 0 { b.append(splash(0, -3)) }
            if bar % 8 == 7 { b += [brush(1.25, -7), brush(1.75, -4)] }
            if blocks.contains(section) { b += [block(0, -6), block(0.75, -5, 3), block(1.5, -5)] }
            return b
        }
    }

    /// Three quarters: the foot on two and three.
    private func waltz(_ section: Int, _ bar: Int, _ bars: Int) -> [Beat] { [kick(0, -2), hat(1, -3), hat(2, -4), brush(2, -9)] + (bar == 0 && section > 0 ? [splash(0, -6)] : []) }
    /// Long, short, two: the rhythm of Havana.
    private func habanera(_ section: Int, _ bar: Int, _ bars: Int) -> [Beat] { [kick(0, -1), brush(0.75, -6), brush(1, -3), brush(1.5, -4), shake(0.5, -9), shake(1.5, -9)] }
    private func shake(_ at: Double, _ gain: Double = 0) -> Beat { Beat(prop: "Tamb1_Shake_rr\(Int(at) % 2 + 1)", at: at, gain: gain, stroke: Stroke(length: 0.12, release: 0.1, low: 2500)) }
    private func triangle(_ at: Double, _ gain: Double = 0, _ long: Double = 0.7) -> Beat { Beat(prop: "Triangle1_Hit_v1", at: at, gain: gain, stroke: Stroke(length: long, release: 0.5)) }
    private func drum(_ at: Double, _ gain: Double = 0) -> Beat { Beat(prop: "bassdrum_hit_mp1", at: at, gain: gain, stroke: Stroke(length: 0.3, release: 0.35)) }
    private func crash(_ at: Double, _ gain: Double = 0) -> Beat { Beat(prop: "cymbal_crash1_mp1", at: at, gain: gain, stroke: Stroke(length: 0.8, release: 0.9)) }
    private func choke(_ at: Double, _ gain: Double = 0) -> Beat { Beat(prop: "cymbal_crash1_short2", at: at, gain: gain, stroke: Stroke(length: 0.2, release: 0.25)) }
    private func roll(_ at: Double, _ long: Double, _ gain: Double = 0) -> Beat { Beat(prop: "bassdrum_roll_fast_mf.", at: at, gain: gain, stroke: Stroke(from: 3, length: long, attack: long * 0.7, release: 0.3)) }
    private func snare(_ at: Double, _ gain: Double = 0) -> Beat { Beat(prop: "snare_hit_vl8_rr\(Int(at * 4) % 2 + 1)_top", at: at, gain: gain, stroke: Stroke(length: 0.14, release: 0.1, low: 150)) }

    /// Slow pieces breathe: a little forward in the middle of a phrase, and back at its end.
    private func rubato(_ phrase: Double, _ amount: Double) -> (Int, Double, Double) -> Double {
        { _, bars, b in 1 + amount * cos(2 * .pi * b / phrase) * 0.6 + (b > bars - 1 ? amount * 1.5 : 0) }
    }
    /// The chord that Satie sets on the second beat; what is not chord is melody.
    private func chord(_ e: Event) -> Bool { abs(e.beat - 1) < 0.05 && e.long > 1.9 && e.pitch < 68 }

    // MARK: The programme

    lazy var tunes: [Tune] = [
        // Scott Joplin, 1902
        Tune(name: "entertainer", score: "entertainer.mid", form: [4..<20, 20..<36, 36..<52, 52..<68], tempo: 84,
             breath: { s, bars, b in b > bars - 1 && s % 2 == 1 ? 1.05 : 1 },
             parts: [
                Part(voice: clarinet, level: 0, pan: -0.25, reads: melody([0, 3])),
                Part(voice: flute, level: -1, pan: 0.2, reads: melody([1])),
                Part(voice: clarinet, level: -5, pan: -0.25, reads: second([1])),
                Part(voice: muted, level: -1, pan: 0.3, reads: melody([2])),
                Part(voice: clarinet, level: -5, pan: -0.25, reads: second([2])),
                Part(voice: violin, level: -4, pan: 0.35, reads: second([3])),
                Part(voice: xylophone, level: -10, pan: 0.45, reads: melody([3], 12)),
                Part(voice: piano, level: -5, pan: -0.05, reads: all(0)),
                Part(voice: piano, level: -7, pan: -0.05, reads: all(1)),
                Part(voice: bass, level: -6, pan: 0.1, reads: deep(52, [0, 1]), hold: 0.9),
                Part(voice: tuba, level: -6, pan: 0.15, reads: deep(52, [2, 3]), hold: 0.8),
                Part(voice: banjo, level: -10, pan: -0.45, reads: chords(), hold: 0.7),
             ],
             drums: ragtime([2]), drumLevel: -14),
        // Scott Joplin, 1899: two strains, the first again, the trio and the last
        Tune(name: "maple", score: "maple.mid", form: [16..<32, 32..<47, 63..<64, 64..<80, 80..<95, 111..<112, 112..<127, 143..<144], tempo: 110,
             parts: [
                Part(voice: clarinet, level: 0, pan: -0.25, reads: melody([0, 6, 7])),
                Part(voice: muted, level: -1, pan: 0.3, reads: melody([1, 2])),
                Part(voice: clarinet, level: -5, pan: -0.25, reads: second([1, 2])),
                Part(voice: flute, level: -1, pan: 0.2, reads: melody([3])),
                Part(voice: violin, level: -1, pan: 0.3, reads: melody([4, 5])),
                Part(voice: clarinet, level: -5, pan: -0.25, reads: second([4, 5])),
                Part(voice: trumpet, level: -3, pan: 0.3, reads: melody([6, 7])),
                Part(voice: xylophone, level: -11, pan: 0.45, reads: melody([3, 6, 7])),
                Part(voice: piano, level: -4, pan: -0.05, reads: all(0)),
                Part(voice: piano, level: -7, pan: -0.05, reads: all(1)),
                Part(voice: bass, level: -6, pan: 0.1, reads: deep(53, [0, 3, 4, 5]), hold: 0.9),
                Part(voice: tuba, level: -6, pan: 0.15, reads: deep(53, [1, 2, 6, 7]), hold: 0.8),
                Part(voice: banjo, level: -9, pan: -0.45, reads: chords(), hold: 0.7),
             ],
             drums: ragtime([4]), drumLevel: -13),
        // Scott Joplin, 1908
        Tune(name: "pineapple", score: "PineappleRag.mid", form: [20..<36, 52..<68], tempo: 90,
             parts: [
                Part(voice: clarinet, level: 0, pan: -0.25, reads: melody([0])),
                Part(voice: muted, level: -1, pan: 0.3, reads: melody([1])),
                Part(voice: violin, level: -4, pan: 0.35, reads: second([1])),
                Part(voice: marimba, level: -9, pan: -0.4, reads: melody([0, 1])),
                Part(voice: piano, level: -5, pan: -0.05, reads: all(0)),
                Part(voice: piano, level: -7, pan: -0.05, reads: all(1)),
                Part(voice: bass, level: -5, pan: 0.1, reads: deep(53), hold: 0.9),
                Part(voice: banjo, level: -9, pan: -0.45, reads: chords(), hold: 0.75),
             ],
             drums: ragtime([0]), drumLevel: -14),
        // Scott Joplin, 1909: "A Mexican Serenade"
        Tune(name: "solace", score: "solace.mid", form: [20..<36, 52..<68], tempo: 62, breath: rubato(4, 0.035),
             parts: [
                Part(voice: clarinet, level: 0, pan: -0.2, reads: melody([0])),
                Part(voice: violin, level: 0, pan: 0.25, reads: melody([1])),
                Part(voice: flute, level: -6, pan: 0.3, reads: second([0], 12)),
                Part(voice: clarinet, level: -5, pan: -0.2, reads: second([1])),
                Part(voice: piano, level: -6, pan: -0.05, reads: all(0)),
                Part(voice: piano, level: -7, pan: -0.05, reads: all(1)),
                Part(voice: banjo, level: -9, pan: -0.4, reads: all(1, 12), hold: 1.2),
                Part(voice: bass, level: -5, pan: 0.1, reads: deep(53)),
             ],
             drums: habanera, drumLevel: -18, loud: -19, tail: 1.1, wet: -10),
        // Scott Joplin, 1905: "A Concert Waltz"
        Tune(name: "bethena", score: "bethena.mid", form: [8..<24, 24..<28, 44..<60, 60..<67], tempo: 136, breath: rubato(8, 0.05),
             parts: [
                Part(voice: violin, level: 0, pan: 0.2, reads: melody([0, 1])),
                Part(voice: clarinet, level: -5, pan: -0.25, reads: second([0, 1])),
                Part(voice: flute, level: 0, pan: 0.15, reads: melody([2, 3])),
                Part(voice: clarinet, level: -3, pan: -0.25, reads: second([2, 3])),
                Part(voice: glock, level: -13, pan: 0.4, reads: melody([2], 12)),
                Part(voice: piano, level: -6, pan: -0.05, reads: all(0)),
                Part(voice: piano, level: -7, pan: -0.05, reads: all(1)),
                Part(voice: violas, level: -9, pan: -0.4, reads: chords()),
                Part(voice: bass, level: -5, pan: 0.1, reads: deep(53)),
             ],
             drums: waltz, drumLevel: -17, loud: -19, tail: 1.1, wet: -10),

        // Erik Satie, 1888
        Tune(name: "gymnopedie-1", score: "gymnopedie_1.mid", form: [0..<21, 21..<39], tempo: 80, breath: rubato(4, 0.03),
             parts: [
                Part(voice: flute, level: 0, pan: 0.1, reads: { [self] e in e.staff == 0 && e.section == 0 && !chord(e) && e.top ? 0 : nil }),
                Part(voice: clarinet, level: 0, pan: -0.1, reads: { [self] e in e.staff == 0 && e.section == 1 && !chord(e) && e.top ? 0 : nil }),
                Part(voice: vibes, level: -7, pan: -0.3, reads: { [self] e in chord(e) || e.staff == 0 && e.section == 1 && !e.top ? 0 : nil }),
                Part(voice: harp, level: -8, pan: 0.3, reads: { [self] e in chord(e) || e.staff == 0 && !e.top ? 0 : nil }),
                Part(voice: cellos, level: -7, pan: 0, reads: { e in e.staff == 1 && e.beat < 0.05 ? 0 : nil }),
                Part(voice: bass, level: -7, pan: 0.05, reads: { e in e.staff == 1 && e.low && e.beat < 0.05 ? 0 : nil }),
             ],
             loud: -20, tail: 1.6, wet: -8),
        Tune(name: "gymnopedie-3", score: "gymnopedie_3.mid", form: [0..<28], tempo: 78, breath: rubato(4, 0.03),
             parts: [
                Part(voice: clarinet, level: 0, pan: -0.1, reads: { [self] e in e.staff == 0 && !chord(e) && e.top ? 0 : nil }),
                Part(voice: violin, level: -8, pan: 0.25, reads: { [self] e in e.staff == 0 && !chord(e) && e.top && e.bar >= 14 ? 0 : nil }),
                Part(voice: vibes, level: -8, pan: -0.3, reads: { [self] e in chord(e) ? 0 : nil }),
                Part(voice: harp, level: -7, pan: 0.3, reads: { [self] e in chord(e) || e.staff == 0 && !e.top ? 0 : nil }),
                Part(voice: cellos, level: -7, pan: 0, reads: { e in e.staff == 1 && e.beat < 0.05 ? 0 : nil }),
                Part(voice: bass, level: -8, pan: 0.05, reads: { e in e.staff == 1 && e.low && e.beat < 0.05 ? 0 : nil }),
             ],
             loud: -20, tail: 1.6, wet: -8),

        // Claude Debussy, 1891: the first Arabesque, up to where it changes its mind
        Tune(name: "arabesque", score: "debussy_Arabesque_1.mid", form: [0..<5, 5..<17, 17..<26, 26..<38], tempo: 114, breath: rubato(4, 0.045),
             parts: [
                Part(voice: harp, level: -4, pan: -0.15, reads: { e in e.staff == 0 ? 0 : nil }),
                Part(voice: harp, level: -5, pan: 0.15, reads: { e in e.staff == 1 ? 0 : nil }),
                Part(voice: flute, level: 0, pan: 0.15, reads: melody([1, 3])),
                Part(voice: clarinet, level: 0, pan: -0.2, reads: melody([2])),
                Part(voice: clarinet, level: -6, pan: -0.2, reads: second([1, 3])),
                Part(voice: vibes, level: -11, pan: -0.4, reads: melody([0, 1, 2, 3])),
                Part(voice: cellos, level: -9, pan: 0.05, reads: deep(56)),
             ],
             loud: -20, tail: 1.5, wet: -8),
        // Claude Debussy, 1905: how Clair de lune ends
        Tune(name: "clair", score: "debussy_Ste_Bergamesq_Clair.mid", form: [50..<59, 59..<72], tempo: 72, breath: rubato(2, 0.05),
             parts: [
                Part(voice: harp, level: -5, pan: -0.15, reads: { e in e.staff == 1 ? 0 : nil }),
                Part(voice: harp, level: -6, pan: 0.15, reads: { e in e.staff == 0 ? 0 : nil }),
                Part(voice: flute, level: 0, pan: 0.15, reads: { e in e.staff == 0 && e.top && (e.long > 0.3 || e.pitch > 71) ? 0 : nil }),
                Part(voice: clarinet, level: -4, pan: -0.2, reads: { e in e.staff == 0 && e.above == 1 && (e.long > 0.3 || e.pitch > 71) ? 0 : nil }),
                Part(voice: vibes, level: -11, pan: -0.35, reads: { e in e.staff == 0 && e.long > 0.4 ? 0 : nil }),
                Part(voice: cellos, level: -9, pan: 0.05, reads: { e in e.staff == 1 && e.low && e.long > 1.2 ? 0 : nil }),
             ],
             loud: -20, tail: 1.7, wet: -7),

        // Pyotr Tchaikovsky, 1876: January, by the fireside
        Tune(name: "january", score: "Tschaikowsky-op37.1.mid", form: [0..<11, 11..<21], tempo: 74, breath: rubato(2, 0.05),
             parts: [
                Part(voice: clarinet, level: 0, pan: -0.15, reads: melody([0])),
                Part(voice: violin, level: 0, pan: 0.2, reads: melody([1])),
                Part(voice: flute, level: -5, pan: 0.2, reads: { e in e.staff == 0 && e.above == 1 && e.section == 0 && e.long > 0.4 ? 12 : nil }),
                Part(voice: clarinet, level: -5, pan: -0.15, reads: second([1])),
                Part(voice: piano, level: -6, pan: -0.05, reads: all(0)),
                Part(voice: piano, level: -7, pan: -0.05, reads: all(1)),
                Part(voice: harp, level: -10, pan: 0.35, reads: all(1)),
                Part(voice: cellos, level: -8, pan: 0.05, reads: deep(60)),
             ],
             loud: -20, tail: 1.3, wet: -9),
        // Pyotr Tchaikovsky, 1878: the wooden soldiers
        Tune(name: "soldiers", score: "05MarchOfTheWoodenSoldiers.mid", form: [0..<16, 16..<32, 32..<48], tempo: 128,
             parts: [
                Part(voice: piccolo, level: -2, pan: 0.2, reads: melody([0, 2], 12), hold: 0.8),
                Part(voice: flute, level: -1, pan: 0.15, reads: melody([1]), hold: 0.8),
                Part(voice: clarinet, level: -3, pan: -0.25, reads: second([0, 1, 2]), hold: 0.8),
                Part(voice: glock, level: -9, pan: 0.4, reads: melody([0, 1, 2], 12)),
                Part(voice: plucked, level: -5, pan: 0.3, reads: melody([0, 1, 2])),
                Part(voice: violas, level: -5, pan: -0.35, reads: all(1)),
                Part(voice: bassoon, level: -7, pan: -0.1, reads: { e in e.staff == 1 && e.low ? -12 : nil }, hold: 0.8),
                Part(voice: harp, level: -10, pan: 0, reads: all(1)),
             ],
             drums: { [self] s, b, n in [brush(0, 0), brush(0.75, -6), brush(1, -2), brush(1.75, -7), triangle(0, b % 2 == 0 ? -4 : -9)] + (b % 8 == 7 ? [brush(1.25, -5), brush(1.5, -4)] : []) }, drumLevel: -14, loud: -19),
        // Johann Strauss, 1868: Thunder and Lightning, up to where it begins again
        Tune(name: "polka", score: "blitz.mid", form: [0..<4, 4..<20, 20..<36, 36..<60, 60..<76, 76..<117], tempo: 158,
             parts: [
                Part(voice: violin, level: 0, pan: 0.25, reads: melody([0, 1, 2, 3, 4, 5]), hold: 0.9),
                Part(voice: flute, level: -5, pan: 0.05, reads: melody([1, 3, 5])),
                Part(voice: piccolo, level: -8, pan: 0.1, reads: melody([2, 4], 12)),
                Part(voice: clarinet, level: -4, pan: -0.25, reads: second([0, 1, 2, 3, 4, 5])),
                Part(voice: trumpet, level: -5, pan: 0.35, reads: melody([2, 4])),
                Part(voice: piano, level: -8, pan: -0.05, reads: all(0)),
                Part(voice: violas, level: -7, pan: -0.4, reads: chords(48), hold: 0.7),
                Part(voice: banjo, level: -11, pan: -0.45, reads: chords(48), hold: 0.6),
                Part(voice: tuba, level: -6, pan: 0.15, reads: deep(50), hold: 0.8),
                Part(voice: bass, level: -7, pan: 0.1, reads: deep(50)),
             ],
             drums: { [self] s, b, n in
                var x = [drum(0, -4), snare(0.5, -7), drum(1, -7), snare(1.5, -6)]
                if s == 0 { x = b == 0 ? [crash(0, 0), roll(0.5, 0.6, -2)] : b == 2 ? [crash(0, -2), roll(0.5, 0.6, -2)] : [] }
                if s > 0 && b % 8 == 0 { x.append(choke(0, -4)) }
                if s == 4 && b % 8 < 2 { x = [crash(0, -3), roll(0, 0.7, 0)] }
                if s > 0 && b % 8 == 7 { x += [snare(1.25, -9), snare(1.75, -7)] }
                return x
             }, drumLevel: -10),

        // Edvard Grieg, 1875: Anitra's Dance, for strings and a triangle
        Tune(name: "anitra", score: "anitra/anitrasdance.mid", form: [2..<22, 22..<39, 39..<53, 53..<68, 68..<86], tempo: 166, breath: rubato(8, 0.035),
             parts: [
                Part(voice: violin, level: 0, pan: 0.2, reads: { e in e.staff == 0 && e.top ? 0 : nil }),
                Part(voice: clarinet, level: -6, pan: -0.15, reads: { e in e.staff == 0 && e.top && [1, 3].contains(e.section) ? 0 : nil }),
                Part(voice: flute, level: -6, pan: 0.05, reads: { e in e.staff == 0 && e.top && [2, 4].contains(e.section) ? 0 : nil }),
                Part(voice: plucked, level: -6, pan: 0.35, reads: { e in e.staff == 1 || e.staff == 0 && !e.top ? 0 : nil }),
                Part(voice: violas, level: -6, pan: -0.3, reads: { e in e.staff == 2 || e.staff == 3 ? 0 : nil }),
                Part(voice: cellos, level: -6, pan: 0.0, reads: { e in e.staff == 4 || e.staff == 5 ? 0 : nil }),
                Part(voice: bass, level: -6, pan: 0.1, reads: { e in e.staff == 6 ? 0 : nil }),
                Part(voice: harp, level: -12, pan: -0.4, reads: { e in e.staff == 2 || e.staff == 4 ? 0 : nil }),
             ],
             drums: { [self] s, b, n in b % 4 == 0 ? [triangle(0, 0), shake(1, -8), shake(2, -8)] : b % 2 == 0 ? [triangle(0, -5), shake(2, -9)] : [shake(1, -9)] }, drumLevel: -16, loud: -19, tail: 1.1, wet: -10),
        // Edvard Grieg, 1891: the trolls come marching
        Tune(name: "trolls", score: "Troldtog.mid", form: [0..<2, 2..<18, 18..<34, 34..<50, 50..<67], tempo: 148,
             parts: [
                Part(voice: clarinet, level: 0, pan: -0.2, reads: melody([0, 1, 3]), hold: 0.85),
                Part(voice: violin, level: -2, pan: 0.25, reads: melody([2, 3, 4]), hold: 0.85),
                Part(voice: muted, level: -4, pan: 0.35, reads: melody([2, 3])),
                Part(voice: bassoon, level: -4, pan: -0.1, reads: { e in e.staff == 0 && e.top ? -12 : nil }, hold: 0.8),
                Part(voice: violas, level: -6, pan: -0.35, reads: { e in e.staff == 0 && !e.top ? 0 : nil }),
                Part(voice: piano, level: -8, pan: 0, reads: all(0)),
                Part(voice: cellos, level: -5, pan: 0, reads: all(1)),
                Part(voice: bass, level: -5, pan: 0.1, reads: { e in e.staff == 1 && e.low ? 0 : nil }),
                Part(voice: tuba, level: -8, pan: 0.2, reads: { e in e.staff == 1 && e.low && [2, 3].contains(e.section) ? 0 : nil }, hold: 0.8),
             ],
             drums: { [self] s, b, n in [2, 3].contains(s) ? [drum(0, -2), brush(0.5, -8), drum(1, -5), brush(1.5, -6)] + (b == 0 ? [choke(0, -3)] : []) : [drum(0, -6), drum(1, -9), block(1.5, -14, -5)] }, drumLevel: -13, tail: 1.1),
        // Edvard Grieg, 1875: in the hall of the mountain king, faster and faster
        Tune(name: "king", score: "Dans_l_antre_du_roi_de_la_montagne.mid", form: [0..<1, 1..<9, 9..<17, 41..<49, 49..<57, 57..<65, 65..<73, 73..<88], tempo: 100,
             breath: { s, bars, b in 1 / [1.3, 1.36, 1.44, 1.56, 1.72, 1.86, 2.0, 2.1][s] * (s == 7 && b > 13 ? 1.15 : 1) },
             parts: [
                Part(voice: bassoon, level: -1, pan: -0.15, reads: { e in e.staff == 0 && e.top && e.section < 3 ? 0 : nil }, hold: 0.9),
                Part(voice: cellos, level: -2, pan: 0, reads: { e in e.staff == 0 && e.section < 4 ? 0 : nil }),
                Part(voice: clarinet, level: -2, pan: -0.25, reads: { e in e.staff == 0 && e.top && e.section >= 2 ? 0 : nil }, hold: 0.9),
                Part(voice: violin, level: 0, pan: 0.25, reads: { e in e.staff == 0 && e.top && e.section >= 3 ? 0 : nil }, hold: 0.9),
                Part(voice: flute, level: -5, pan: 0.05, reads: { e in e.staff == 0 && e.top && e.section >= 4 ? 0 : nil }),
                Part(voice: trumpet, level: -5, pan: 0.35, reads: { e in e.staff == 0 && !e.top && e.section >= 4 ? 0 : nil }),
                Part(voice: trombone, level: -7, pan: 0.3, reads: { e in e.staff == 1 && !e.low && e.section >= 4 ? 0 : nil }, hold: 0.8),
                Part(voice: piano, level: -8, pan: 0, reads: { e in e.section >= 3 ? 0 : nil }),
                Part(voice: bass, level: -4, pan: 0.1, reads: { e in e.staff == 1 && e.low ? 0 : nil }),
                Part(voice: tuba, level: -6, pan: 0.2, reads: { e in e.staff == 1 && e.low && e.section >= 3 ? 0 : nil }, hold: 0.8),
             ],
             drums: { [self] s, b, n in
                switch s {
                case 0: [roll(0, 1.6, -8)]
                case 1, 2: b % 4 == 3 ? [triangle(3, -10)] : []
                case 3: [drum(0, -8), drum(2, -8)] + (b == n - 1 ? [roll(2, 0.7, -2)] : [])
                case 4, 5: [drum(0, -3), snare(1, -8), drum(2, -4), snare(3, -7)] + (b % 4 == 0 ? [choke(0, -4)] : [])
                case 6: [drum(0, -2), snare(1, -6), snare(1.5, -9), drum(2, -3), snare(3, -5), snare(3.5, -8)] + (b % 2 == 0 ? [choke(0, -3)] : [])
                default: b < 6 ? [drum(0, -2), snare(1, -6), drum(2, -3), snare(3, -5), choke(0, -4)] : b < 12 ? [crash(0, -2), drum(0, 0)] : b == n - 1 ? [crash(1, 0), drum(1, 0)] : b == n - 2 ? [roll(0, 1.2, 0)] : []
                }
             }, drumLevel: -10, loud: -18, tail: 1.2, wet: -10),
    ]
}
