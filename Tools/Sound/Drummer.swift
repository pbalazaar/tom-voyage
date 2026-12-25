import Foundation

/// The theatre's drummer: a box of props, a few instruments, and a little sound for everything that happens on the stage.
/// The names are those of `Effect` in the game; each has several takes, so that nothing sounds like a machine.
final class Drummer: @unchecked Sendable {
    typealias Take = (inout Mix) -> Void
    struct Cue { let name: String, loud: Double, echo: Double, takes: [Take] }

    // MARK: Instruments

    private lazy var violin = Instrument("Solo Violin/Pizz", octave: 0, layers: ["_p_", "_f_"])
    private lazy var bass = Instrument("Solo Contrabass/Pizz", octave: 1)
    private lazy var cello = Instrument("Cello Section/pizzT", octave: 1)
    private lazy var harp = Instrument("Concert Harp/", octave: 0)
    private lazy var glock = Instrument("/Glockenspiel/", octave: 1, layers: ["soft", "medium", "loud"], bars: true)
    private lazy var vibes = Instrument("Vibes_soft", octave: 1, bars: true)
    private lazy var chimes = Instrument("Hand Chimes/", octave: 1, bars: true)
    private lazy var xylophone = Instrument("Xylophone/", octave: 1, layers: ["pp", "ff"], bars: true)
    private lazy var marimba = Instrument("/Marimba/", octave: 1, layers: ["soft", "med"], bars: true)
    private lazy var trumpet = Instrument("Trumpet/stac", octave: 1, layers: ["v2", "v3"])
    private lazy var muted = Instrument("straightM-sus", octave: 1)
    private lazy var harmon = Instrument("harmonM-sus", octave: 1, layers: ["v1", "v3"])
    private lazy var open = Instrument("Trumpet/susvib", octave: 1)
    private lazy var trombone = Instrument("OldTrombone/Vibrato", octave: 1)
    private lazy var fall = Instrument("OldTrombone/Fall", octave: 1)
    private lazy var tuba = Instrument("Tuba/stac", octave: 1)
    private lazy var clarinet = Instrument("Clarinet/stac", octave: 1)
    private lazy var oboe = Instrument("Oboe/Stacc", octave: 1, layers: ["v2", "v3"])
    private lazy var bassoon = Instrument("Bassoon/stac", octave: 1)
    private lazy var fiddle = Instrument("Solo Violin/Arco Vib", octave: 0)

    /// A prop from the box, by its file name.
    private func prop(_ name: String) -> Recording {
        guard let p = Shelf.shared.all.first(where: { ($0 as NSString).lastPathComponent.hasPrefix(name) }) else { fatalError("no prop \(name)") }
        return Shelf.shared.take(p)
    }

    // MARK: Cues

    lazy var cues: [Cue] = [
        // Tom jumps every second or so: a plucked string that slides up a little, and a breath of cloth. Nothing to get tired of.
        cue("jump", -27, echo: -15, takes([67, 69, 72, 64, 74]) { [self] m, k, n in
            m.play(violin, n, 0.2, turn: k, Stroke(bend: [(0, -2.6), (0.075, 0)], length: 0.13, release: 0.13, low: 170))
            m.play(prop("cloth_\([2, 4, 3, 2, 4][k])"), Stroke(gain: -17, pitch: 6 + Double(k), length: 0.09, attack: 0.02, release: 0.1, low: 900))
        }),
        cue("airJump", -25, echo: -13, takes([(67.0, 72.0), (69, 74), (72, 76), (64, 69)]) { [self] m, k, n in
            m.play(violin, n.0, 0.3, turn: k, Stroke(gain: -2, bend: [(0, -1.5), (0.05, 0)], length: 0.08, release: 0.08, low: 170))
            m.play(violin, n.1, 0.6, turn: k, Stroke(at: 0.075, bend: [(0, -2), (0.06, 0)], length: 0.16, release: 0.16, low: 170))
            m.play(prop("stir_dl3_rr\(k + 1)"), Stroke(gain: -13, from: 0.6 + Double(k), length: 0.09, attack: 0.08, release: 0.16, low: 1800))
        }),

        // What Tom lands on is what one hears.
        cue("landSand", -30, echo: -18, takes(3) { [self] m, k in
            m.play(prop("footstep_grass_00\(k + 1)"), Stroke(pitch: -3, high: 5200))
            m.play(prop("footstep_carpet_00\(k)"), Stroke(gain: -3, pitch: -2))
            m.play(prop("Cajon_hit3_p_rr\(k % 2 + 1)"), Stroke(gain: -7, pitch: -4, high: 600))
        }),
        cue("landStone", -30, echo: -13, takes(3) { [self] m, k in
            m.play(prop("footstep_concrete_00\(k + 1)"), Stroke(pitch: -1))
            m.play(prop("footstep_carpet_00\(k + 1)"), Stroke(gain: -4))
            m.play(prop("Cajon_hit3_p_rr\(k % 2 + 1)"), Stroke(gain: -5, pitch: -2, high: 900))
        }),
        cue("landLeaf", -30, echo: -18, takes(3) { [self] m, k in
            m.play(prop("footstep_grass_00\([0, 3, 4][k])"), Stroke())
            m.play(prop("footstep_carpet_00\(k)"), Stroke(gain: -6, pitch: -1))
            m.play(prop("Cajon_hit3_p_rr\(k % 2 + 1)"), Stroke(gain: -8, pitch: -3, high: 700))
        }),
        cue("landSnow", -30, echo: -20, takes(3) { [self] m, k in
            m.play(prop("footstep_snow_00\([0, 1, 3][k])"), Stroke(length: 0.16, release: 0.1))
            m.play(prop("Cajon_hit3_p_rr\(k % 2 + 1)"), Stroke(gain: -9, pitch: -4, high: 500))
        }),
        cue("landWood", -29, echo: -14, takes(3) { [self] m, k in
            m.play(prop("impact_wood_medium_00\(k)"), Stroke(pitch: 2))
            m.play(prop("footstep_wood_00\(k)"), Stroke(gain: -4))
            m.play(prop("impact_plank_medium_00\(k + 1)"), Stroke(gain: -10, pitch: 3, length: 0.08, release: 0.06))
        }),
        cue("landIce", -30, echo: -13, takes(3) { [self] m, k in
            m.play(prop("footstep_concrete_00\(k)"), Stroke(pitch: 4))
            m.play(prop("impact_glass_light_00\(k)"), Stroke(gain: -9, pitch: -4, high: 5000))
            m.play(prop("Cajon_hit3_p_rr\(k % 2 + 1)"), Stroke(gain: -6, pitch: 1, high: 900))
        }),

        // A slapstick, a hollow head, and three notes tumbling off.
        cue("stomp", -21, echo: -14, takes([[91.0, 88, 84], [93, 88, 84], [91, 86, 81]]) { [self] m, k, n in
            m.play(prop("slapstick_rr\(k + 1)"), Stroke(gain: -5, pitch: -2))
            m.play(prop("wood_click_f_rr\(k % 2 + 1)"), Stroke(pitch: -5 - Double(k)))
            m.play(prop("Cajon_hit2_f_rr\(k % 2 + 1)"), Stroke(gain: -4, pitch: -3, high: 1500))
            for (i, x) in n.enumerated() { m.play(xylophone, x, 0.2, Stroke(at: 0.05 + Double(i) * 0.052, gain: -10 - Double(i) * 2, length: 0.12, release: 0.14, high: 7000)) }
        }),

        // A long string, bent and let go: it shoots up and swings out. The kettledrum's pedal goes with it.
        cue("spring", -22, echo: -14, takes([48.0, 50, 46]) { [self] m, k, n in
            let boing: [(Double, Double)] = [(0, 0), (0.085, 12), (0.15, 8.4), (0.215, 11.4), (0.28, 9), (0.345, 10.9), (0.41, 9.6), (0.48, 10.2)]
            m.play(cello, n, turn: k, Stroke(bend: boing, length: 0.34, release: 0.3, low: 110))
            m.play(bass, n - 12, turn: k, Stroke(gain: -5, bend: boing, length: 0.3, release: 0.26, low: 90))
            m.play(violin, n + 12, 0.6, turn: k, Stroke(gain: -9, bend: boing, length: 0.25, release: 0.3, low: 200))
            m.play(prop("Timpani5_Hit_v3"), Stroke(gain: -7, bend: [(0.02, 0), (0.12, 7)], length: 0.16, release: 0.2, low: 90))
        }),
        cue("clang", -23, echo: -13, takes(3) { [self] m, k in
            m.play(prop("Cowbell2_Normal_v3"), Stroke(pitch: [-3, -4, -2][k]))
            m.play(prop("impact_tin_medium_00\(k)"), Stroke(gain: -5, pitch: 1))
            m.play(prop("impact_metal_light_00\([1, 2, 4][k])"), Stroke(gain: -9))
        }),

        // Coin after coin climbs a scale.
        cue("coin", -24, echo: -12, takes([79, 81, 84, 86, 88, 91, 93, 96, 98, 100]) { [self] m, _, n in
            m.play(glock, n, 0.1, Stroke(gain: -3 - (n - 79) * 0.12, length: 0.2, release: 0.42, high: 9000))
            m.play(vibes, n - 12, 0.5, Stroke(gain: -4, length: 0.16, release: 0.34, low: 200))
        }),
        // A run up the harp for each of the three stars, higher every time.
        cue("star", -19, echo: -9, takes([60.0, 62, 65]) { [self] m, k, root in
            let run = [0.0, 4, 7, 9, 12, 16, 19, 21, 24, 28].map { root + $0 }
            for (i, x) in run.enumerated() {
                let t = 0.036 * Double(i) + 0.0012 * Double(i * i)
                m.play(harp, x, 0.7, Stroke(at: t, gain: -9 + Double(i) * 0.7, length: 0.7, release: 0.5, pan: -0.45 + Double(i) * 0.1))
            }
            for (i, x) in [31.0, 36].enumerated() { m.play(glock, root + x, 0.5, Stroke(at: 0.46 + Double(i) * 0.075, gain: -4 - Double(i), length: 0.7, release: 0.7, pan: 0.2)) }
            for x in [16.0, 19, 24] { m.play(chimes, root + x, 0.5, Stroke(at: 0.47, gain: -8, length: 0.8, release: 0.7)) }
            m.play(prop("Triangle1_Hit_v2"), Stroke(at: 0.47, gain: -14, length: 0.6, release: 0.6, pan: 0.35))
        }),
        cue("heart", -21, echo: -10, takes([(67.0, 76.0), (69, 77)]) { [self] m, _, n in
            for (i, x) in [n.0, n.1].enumerated() {
                let t = Double(i) * 0.15
                m.play(vibes, x, 0.5, Stroke(at: t, gain: -1, length: i == 0 ? 0.2 : 0.55, release: 0.4))
                m.play(harp, x - 12, 0.5, Stroke(at: t, gain: -3, length: 0.5, release: 0.4))
                m.play(chimes, x + 12, 0.5, Stroke(at: t, gain: -10, length: 0.4, release: 0.4))
            }
        }),
        // Two muted trumpets and the side drum.
        cue("flag", -20, echo: -11, takes([0.0, 2]) { [self] m, k, up in
            let line: [(Double, Double, Double)] = [(0, 67, 64), (0.115, 72, 67), (0.23, 76, 72)]
            for (i, (t, a, b)) in line.enumerated() {
                let last = i == 2
                m.play(trumpet, a + up, 0.4, turn: k, Stroke(at: t, gain: last ? -3 : -4, length: last ? 0.24 : 0.09, release: 0.1, pan: -0.15))
                m.play(trumpet, b + up, 0.4, turn: k + 1, Stroke(at: t + 0.006, gain: -7, length: last ? 0.24 : 0.09, release: 0.1, pan: 0.2))
                if last {
                    m.play(muted, a + up, Stroke(at: t, gain: -5, length: 0.34, attack: 0.02, release: 0.16, pan: -0.15))
                    m.play(muted, b + up, Stroke(at: t, gain: -8, length: 0.34, attack: 0.02, release: 0.16, pan: 0.2))
                }
                m.play(prop("snare_hit_vl8_rr\(i % 2 + 1)"), Stroke(at: t, gain: -11, length: 0.12, release: 0.1))
            }
            m.play(prop("snare_hit_vl4_rr1"), Stroke(at: 0.17, gain: -17, length: 0.1, release: 0.05))
            m.play(prop("splash_vl4_rr\(k + 1)"), Stroke(at: 0.23, gain: -15, length: 0.35, release: 0.4))
        }),

        // A trumpet with a harmon mute can say anything, "meow" as well.
        cue("hurt", -20, echo: -15, takes([70.0, 72, 68]) { [self] m, k, n in
            let slide: [(Double, Double)] = [(0, -3), (0.07, 1.5), (0.16, 1), (0.34, -5.5)]
            m.play(prop("slapstick_quiet_rr\(k % 2 + 1)"), Stroke(gain: -13, pitch: -3))
            // Closed, open, closed again: the hand in front of the mute.
            m.play(harmon, n, 0.9, turn: k, Stroke(at: 0.012, gain: -4, bend: slide, from: 0.05, length: 0.24, attack: 0.02, release: 0.13, high: 1100))
            m.play(harmon, n, 0.9, turn: k, Stroke(at: 0.05, bend: slide.map { ($0.0 - 0.038, $0.1) }, from: 0.088, length: 0.1, attack: 0.07, release: 0.16, low: 1000, high: 3800))
            m.play(muted, n, Stroke(at: 0.03, gain: -9, bend: slide.map { ($0.0 - 0.018, $0.1) }, from: 0.2, length: 0.14, attack: 0.05, release: 0.14, high: 2600))
        }),
        cue("lost", -20, echo: -12, takes([55.0, 57]) { [self] m, k, n in
            let sink: [(Double, Double)] = [(0, -0.6), (0.05, 0), (0.14, 0), (0.56, -8)]
            m.play(trombone, n, turn: k, Stroke(bend: sink, length: 0.42, attack: 0.012, release: 0.16, pan: 0.1))
            m.play(harmon, n + 12, 0.9, Stroke(gain: -5, bend: sink, from: 0.05, length: 0.4, attack: 0.02, release: 0.18, high: 2600))
            m.play(prop("bassdrum_hit_mp1"), Stroke(at: 0.58, gain: -3, length: 0.12, release: 0.3))
            m.play(prop("Cajon_hit3_p_rr\(k + 1)"), Stroke(at: 0.58, gain: -6))
            m.play(prop("hh_foot_vl5_rr\(k + 1)"), Stroke(at: 0.58, gain: -15))
        }),

        // Real water: a big stone in a tank for the weight, a small one in a pond for the spray.
        cue("splash", -21, echo: -15, takes(3) { [self] m, k in
            let big = prop("splash-big"), small = prop("splash-small")
            m.play(big, Stroke(pitch: [0.0, 1.5, -1.5][k], from: 0.25 - big.begun, length: 0.3, attack: 0.004, release: 0.6, low: 90))
            m.play(small, Stroke(at: 0.03, gain: -6, pitch: [-2.0, 0, -3][k], length: 0.5, release: 0.3, low: 300))
        }),
        cue("stroke", -29, echo: -17, takes(4) { [self] m, k in
            let big = prop("splash-big"), air = prop("water-bubbles")
            m.play(big, Stroke(pitch: [-3.0, -2, -4, -1][k], from: [0.5, 0.7, 0.92, 1.1][k] - big.begun, length: 0.07, attack: 0.07, release: 0.2, low: 160, high: 2600))
            m.play(air, Stroke(at: 0.06, gain: -7, from: [3.42, 6.02, 9.02, 13.12][k] - air.begun, length: 0.08, attack: 0.02, release: 0.1, low: 120))
        }),
        // Air, blown through a straw, and a vibraphone that is glad about it.
        cue("breath", -24, echo: -14, takes(3) { [self] m, k in
            let air = prop("water-bubbles")
            m.play(air, Stroke(pitch: 2, from: [3.4, 8.98, 13.1][k] - air.begun, length: 0.36, attack: 0.004, release: 0.12, low: 120))
            for (i, n) in [72.0, 76, 79].enumerated() { m.play(vibes, n + [0, 2, -3][k], Stroke(at: 0.12 + Double(i) * 0.075, gain: -7, length: 0.22, release: 0.35)) }
        }),

        cue("grab", -29, echo: -17, takes(3) { [self] m, k in
            m.play(prop(["handle_small_leather.", "handle_small_leather_2", "belt_handle_1"][k]), Stroke(pitch: -4, high: 5500))
            m.play(prop("cloth_\(k + 2)"), Stroke(gain: -4, pitch: 2, length: 0.08, release: 0.08))
            m.play(prop("footstep_carpet_00\(k)"), Stroke(gain: -8, pitch: 4))
        }),

        // Stone and ice: small cracks, falling pieces, a pane that bursts.
        cue("crack", -26, echo: -14, takes(3) { [self] m, k in
            var dice = Dice(UInt64(40 + k))
            for i in 0..<4 {
                m.play(prop("impact_mining_00\((i + k) % 5)"), Stroke(at: Double(i) * 0.05 + dice.even() * 0.025, gain: -2 - dice.even() * 6, pitch: 5 + dice.even() * 5, length: 0.03, release: 0.05, low: 500, high: 6500))
            }
            m.play(prop("impact_plank_medium_00\(k)"), Stroke(gain: -8, pitch: 5, length: 0.05, release: 0.05))
        }),
        cue("iceCrack", -26, echo: -12, takes(3) { [self] m, k in
            var dice = Dice(UInt64(60 + k))
            for i in 0..<4 {
                m.play(prop("impact_glass_light_00\((i + k) % 5)"), Stroke(at: Double(i) * 0.047 + dice.even() * 0.03, gain: -1 - dice.even() * 7, pitch: -2 + dice.even() * 7, length: 0.05, release: 0.07, low: 600))
            }
            m.play(prop("impact_mining_00\(k)"), Stroke(gain: -8, pitch: 9, length: 0.03, release: 0.06, low: 900))
        }),
        cue("crumble", -25, echo: -12, takes(3) { [self] m, k in
            var dice = Dice(UInt64(80 + k))
            for i in 0..<6 {
                let t = i == 0 ? 0 : 0.05 + Double(i) * 0.055 + dice.even() * 0.04
                m.play(prop("impact_mining_00\((i * 2 + k) % 5)"), Stroke(at: t, gain: i == 0 ? 0 : -3 - Double(i) * 1.3 - dice.even() * 3, pitch: -6 + dice.even() * 8, length: 0.16, release: 0.16, pan: dice.even() * 0.7 - 0.35, high: 4200))
            }
            m.play(prop("Cajon_hit3_mp_rr\(k % 2 + 1)"), Stroke(gain: -5, pitch: -6, high: 500))
            m.play(prop("footstep_snow_00\(k + 1)"), Stroke(at: 0.1, gain: -9, pitch: 3, low: 300))
        }),
        cue("shatter", -22, echo: -11, takes(3) { [self] m, k in
            var dice = Dice(UInt64(100 + k))
            m.play(prop("impact_glass_heavy_00\([1, 3, 4][k])"), Stroke())
            m.play(prop("impact_glass_medium_00\(k)"), Stroke(at: 0.012, gain: -2, pitch: 2))
            for i in 0..<6 {
                m.play(prop("impact_glass_light_00\((i + k) % 5)"), Stroke(at: 0.05 + Double(i) * 0.045 + dice.even() * 0.03, gain: -4 - Double(i) * 1.8, pitch: 4 + dice.even() * 8, length: 0.08, release: 0.1, pan: dice.even() * 1.2 - 0.6, low: 900))
            }
            m.play(prop("Triangle6_Hit_v2"), Stroke(at: 0.03, gain: -15, pitch: 3, length: 0.2, release: 0.3))
        }),

        // The goose is an oboe, as the duck always was.
        cue("honk", -22, echo: -14, takes([(62.0, 60.0), (63, 60), (61, 59)]) { [self] m, k, n in
            for (t, x, long) in [(0.0, n.0, 0.09), (0.17, n.1, 0.17)] {
                let b: [(Double, Double)] = [(0, -1.2), (0.03, 0.4), (0.18, -1.2)]
                m.play(oboe, x, 0.9, turn: k, Stroke(at: t, bend: b, length: long, release: 0.06))
                m.play(oboe, x + 0.35, 0.9, turn: k + 1, Stroke(at: t + 0.004, gain: -4, bend: b, length: long, release: 0.06))
                m.play(bassoon, x, turn: k, Stroke(at: t, gain: -5, bend: b, length: long, release: 0.06, low: 300))
            }
        }),
        cue("spit", -25, echo: -17, takes(3) { [self] m, k in
            m.play(prop("Darbuka_2_hit_vl1_rr\(k % 2 + 1)"), Stroke(pitch: 3 + Double(k)))
            m.play(prop("guiro_short\(["", "2", "5"][k])"), Stroke(at: 0.015, gain: -9, pitch: 4, length: 0.07, release: 0.05))
            m.play(prop("stir_dl3_rr\(k + 1)"), Stroke(gain: -11, from: 2, length: 0.03, attack: 0.004, release: 0.08, low: 1500))
        }),
        cue("sizzle", -26, echo: -15, takes(3) { [self] m, k in
            m.play(prop("susCymb1_scrape_1"), Stroke(gain: -2, pitch: Double(k), from: 0.05, length: 0.14, attack: 0.02, release: 0.45, low: 1500))
            m.play(prop("flutter_rr\(k + 1)"), Stroke(gain: -4, from: 1.2 + Double(k), length: 0.1, attack: 0.015, release: 0.42, low: 2200))
            m.play(prop("cloth_1"), Stroke(gain: -6, pitch: -5, length: 0.16, attack: 0.02, release: 0.2, high: 900))
        }),

        // Emperor Pavo.
        cue("fan", -19, echo: -12, takes([0.0, 2]) { [self] m, k, up in
            m.play(prop("Ratchet1_Fast"), Stroke(gain: -6, from: 1.4 + Double(k), length: 0.3, release: 0.08, high: 7000))
            for i in 0..<12 { m.play(harp, 62 + up + [0, 2, 5, 7, 9, 12, 14, 17, 19, 21, 24, 26][i], 0.7, Stroke(at: 0.02 + Double(i) * 0.026, gain: -7 + Double(i) * 0.5, length: 0.35, release: 0.4, pan: -0.5 + Double(i) * 0.09)) }
            m.play(prop("Tamb1_Shake_rr\(k + 1)"), Stroke(at: 0.24, gain: -8))
        }),
        cue("rise", -21, echo: -13, takes(2) { [self] m, k in
            for (i, t) in [0.0, 0.17, 0.32, 0.45, 0.57].enumerated() {
                m.play(prop("cloth_\([1, 3, 1, 3, 1][i])"), Stroke(at: t, gain: -5 + Double(i) - Double(max(0, i - 2)) * 3, pitch: -7 + Double(i) + Double(k), length: 0.1, attack: 0.03, release: 0.12, high: 2600))
                m.play(prop("stir_dl2_rr\(i % 4 + 1)"), Stroke(at: t, gain: -13, pitch: -5, from: 1 + Double(i), length: 0.05, attack: 0.04, release: 0.1, high: 3000))
            }
            m.play(prop("windchimes_fastAsc1"), Stroke(at: 0.1, gain: -20, from: 0.1, length: 0.5, attack: 0.2, release: 0.5))
        }),
        cue("slam", -16, echo: -11, takes(2) { [self] m, k in
            m.play(prop("bassdrum_hit_\(k == 0 ? "ff" : "f.")"), Stroke(length: 0.35, release: 0.5))
            m.play(prop("Cajon_hit3_f_rr\(k + 1)"), Stroke(gain: -5, pitch: -5))
            m.play(prop("TomH_HitM_v4_rr\(k + 1)"), Stroke(gain: -4, pitch: -8, length: 0.3, release: 0.3))
            m.play(prop("cymbal_crash1_short\(k + 1)"), Stroke(gain: -11, length: 0.2, release: 0.3))
            m.play(prop("gong_mf"), Stroke(gain: -9, length: 0.5, release: 0.7))
        }),
        cue("hit", -17, echo: -11, takes([0.0, 2, 4]) { [self] m, k, up in
            m.play(prop("slapstick_rr\(k + 1)"), Stroke(gain: -1))
            m.play(prop("Timpani4_Hit_v4"), Stroke(gain: -4, length: 0.3, release: 0.3))
            m.play(prop("cymbal_crash1_short\(k % 2 + 1)"), Stroke(gain: -8))
            for (i, x) in [84.0, 79, 76, 72, 67, 72].enumerated() { m.play(xylophone, x + up, 0.8, Stroke(at: 0.1 + Double(i) * 0.058, gain: -5 - Double(i) * 0.7 + (i == 5 ? 3 : 0), length: 0.14, release: 0.2)) }
            m.play(prop("Cowbell1_Normal_v2"), Stroke(at: 0.45, gain: -12))
        }),

        // MARK: The band stands up

        cue("win", -18, echo: -9, takes(1) { [self] m, _ in band(&m) }),
        cue("ray", -18, echo: -7, takes(1) { [self] m, _ in
            for i in 0..<22 {
                let x = 48.0 + [0, 4, 7, 9][i % 4] + Double(i / 4) * 12, t = 0.05 * Double(i) * (1.12 - Double(i) * 0.006)
                m.play(harp, min(x, 100), 0.7, Stroke(at: t, gain: -10 + Double(i) * 0.25, length: 1.2, release: 0.9, pan: -0.6 + Double(i) * 0.055))
            }
            m.play(prop("susCymb1_cresc_1.5s"), Stroke(gain: -11, length: 1.3, attack: 0.3, release: 1.6))
            m.play(prop("windchimes_asc1"), Stroke(at: 0.2, gain: -17, length: 1.6, attack: 0.3, release: 1))
            for (n, p) in [(60.0, -0.3), (67, 0.2), (76, -0.1), (79, 0.3)] {
                m.play(fiddle, n, Stroke(at: 0.75, gain: -10, length: 1.5, attack: 0.45, release: 0.9, pan: p))
            }
            for (n, t) in [(72.0, 1.1), (76, 1.1), (79, 1.1), (84, 1.1), (88, 1.24), (91, 1.38)] { m.play(chimes, n, Stroke(at: t, gain: -8, length: 1, release: 0.9)) }
            m.play(vibes, 72, Stroke(at: 1.1, gain: -8, length: 1, release: 0.9)); m.play(vibes, 79, Stroke(at: 1.1, gain: -9, length: 1, release: 0.9))
            m.play(prop("Triangle1_Hit_v2"), Stroke(at: 1.1, gain: -15, length: 1, release: 0.8))
            m.play(prop("bassdrum_hit_mp1"), Stroke(at: 1.1, gain: -9, length: 0.4, release: 0.5))
        }),

        // Paper and wood for the menus.
        cue("tick", -33, echo: -18, takes(3) { [self] m, k in m.play(prop("wood_click_pp_rr\(k + 1)"), Stroke(pitch: 2 + Double(k) * 0.7, length: 0.05, release: 0.06)) }),
        cue("select", -26, echo: -14, takes([84.0, 86]) { [self] m, k, n in
            m.play(prop("wood_click_mp"), Stroke(pitch: Double(k), length: 0.08, release: 0.08))
            m.play(glock, n, 0.1, Stroke(at: 0.03, gain: -7, length: 0.12, release: 0.3))
            m.play(vibes, n - 12, Stroke(at: 0.03, gain: -8, length: 0.12, release: 0.3))
        }),
        cue("stamp", -20, echo: -16, takes(2) { [self] m, k in
            m.play(prop("book_place_\(k + 2)"), Stroke(pitch: -3))
            m.play(prop("impact_wood_heavy_00\(k)"), Stroke(gain: -2))
            m.play(prop("Cajon_hit3_mp_rr\(k + 1)"), Stroke(gain: -5, pitch: -2, high: 900))
            m.play(prop("book_flip_\(k + 2)"), Stroke(at: 0.12, gain: -20, length: 0.15, release: 0.1))
        }),
        // The stars in the passport come one right after the other.
        cue("shine", -22, echo: -11, takes([88.0, 91, 96]) { [self] m, _, n in
            m.play(glock, n, 0.3, Stroke(length: 0.3, release: 0.5))
            m.play(chimes, n - 12, Stroke(gain: -3, length: 0.3, release: 0.5))
            m.play(prop("Triangle6_Hit_v2"), Stroke(gain: -15, length: 0.2, release: 0.3))
        }),
        cue("key", -20, echo: -11, takes([0.0]) { [self] m, _, up in
            m.play(prop("handle_coins_2"), Stroke(gain: -9, pitch: 2))
            m.play(prop("Sleighbells_Hit_rr2"), Stroke(at: 0.02, gain: -9, length: 0.3, release: 0.3))
            for (i, x) in [76.0, 83, 88].enumerated() {
                m.play(chimes, x + up, Stroke(at: 0.04 + Double(i) * 0.09, gain: -4, length: 0.5, release: 0.5))
                m.play(glock, x + 12 + up, 0.4, Stroke(at: 0.04 + Double(i) * 0.09, gain: -9, length: 0.4, release: 0.5))
            }
        }),
        cue("gate", -21, echo: -11, takes(1) { [self] m, _ in
            m.play(prop("metal_latch"), Stroke(gain: -2, pitch: -4))
            m.play(prop("Cowbell2_Muted_v3"), Stroke(at: 0.02, gain: -10, pitch: -6))
            m.play(prop("Ratchet1_Slow"), Stroke(at: 0.22, gain: -5, pitch: -5, from: 5, length: 0.95, attack: 0.03, release: 0.12, high: 5000))
            m.play(prop("creak_2"), Stroke(at: 0.25, gain: -8, pitch: -4, attack: 0.05))
            m.play(prop("creak_1"), Stroke(at: 0.8, gain: -10, pitch: -5, attack: 0.05))
            m.play(prop("bassdrum_roll_fast_pp."), Stroke(at: 0.2, gain: -8, from: 3, length: 0.95, attack: 0.3, release: 0.1))
            m.play(prop("impact_wood_heavy_002"), Stroke(at: 1.24, gain: 2, pitch: -3))
            m.play(prop("bassdrum_hit_mf1"), Stroke(at: 1.24, gain: 1, length: 0.15, release: 0.35))
            m.play(prop("impact_plank_medium_001"), Stroke(at: 1.245, gain: -4, pitch: -3))
        }),
        // Sun and moon change places like the two halves of a clock's tick.
        cue("turn", -29, echo: -13, takes([(1.0, -4.0), (-4, 1)]) { [self] m, _, n in
            let (a, b) = n
            m.play(prop("wood_click3_vl1"), Stroke(pitch: a, length: 0.08, release: 0.08))
            m.play(prop("wood_click3_vl2"), Stroke(at: 0.095, gain: -1, pitch: b, length: 0.1, release: 0.1))
        }),
        // All aboard.
        cue("depart", -24, echo: -10, takes([0.0, 0.5]) { [self] m, k, up in
            m.play(prop("Main_TrainMed_Short"), Stroke(gain: -2, pitch: -5 + up, length: 0.11, release: 0.09, low: 250))
            m.play(prop("Main_TrainMed_Short"), Stroke(at: 0.2, pitch: -5 + up, length: 0.3, release: 0.2, low: 250))
            m.play(prop("Main_TrainLow_Short"), Stroke(gain: -7, pitch: up, length: 0.11, release: 0.09, low: 250))
            m.play(prop("Main_TrainLow_Short"), Stroke(at: 0.2, gain: -5, pitch: up, length: 0.3, release: 0.2, low: 250))
        }),
        // Repeats every 0.42 s while something big rolls: soft at both ends, so that the takes flow into one another.
        cue("rumble", -22, echo: -14, takes(4) { [self] m, k in
            var dice = Dice(UInt64(120 + k))
            m.play(prop("bassdrum_roll_fast_mf."), Stroke(from: 3 + Double(k) * 1.9, length: 0.42, attack: 0.16, release: 0.42))
            m.play(prop("Timpani1_Roll_v3"), Stroke(gain: -6, pitch: -3, from: 2 + Double(k) * 2.2, length: 0.42, attack: 0.16, release: 0.42))
            for i in 0..<4 { m.play(prop("impact_mining_00\((i + k) % 5)"), Stroke(at: 0.06 + Double(i) * 0.12 + dice.even() * 0.05, gain: -9 - dice.even() * 4, pitch: -11 + dice.even() * 5, length: 0.2, release: 0.2, pan: dice.even() - 0.5, high: 1800)) }
        }),
    ]

    private func cue(_ name: String, _ loud: Double, echo: Double, _ takes: [Take]) -> Cue { Cue(name: name, loud: loud, echo: echo, takes: takes) }
    private func takes(_ n: Int, _ play: @escaping (inout Mix, Int) -> Void) -> [Take] { (0..<n).map { k in { m in play(&m, k) } } }
    /// One take for each of the notes, or for each pair or row of them.
    private func takes(_ notes: [Double], _ play: @escaping (inout Mix, Int, Double) -> Void) -> [Take] { each(notes, play) }
    private func takes(_ notes: [(Double, Double)], _ play: @escaping (inout Mix, Int, (Double, Double)) -> Void) -> [Take] { each(notes, play) }
    private func takes(_ notes: [[Double]], _ play: @escaping (inout Mix, Int, [Double]) -> Void) -> [Take] { each(notes, play) }
    private func each<T>(_ notes: [T], _ play: @escaping (inout Mix, Int, T) -> Void) -> [Take] { notes.enumerated().map { k, n in { m in play(&m, k, n) } } }

    /// A bugle call with everybody in it, for the end of a level.
    private func band(_ m: inout Mix) {
        // Time, trumpets from the top, then what the low brass plays.
        let bars: [(Double, [Double], [Double], Double)] = [
            (0, [72, 67, 64], [48], 0.1), (0.14, [72, 67, 64], [], 0.1), (0.28, [76, 72, 67], [52], 0.1), (0.42, [79, 76, 72], [55, 43], 0.22),
            (0.72, [77, 74, 71], [53], 0.1), (0.86, [79, 74, 71], [55], 0.1), (1.0, [84, 79, 76, 72], [48, 36, 60], 1.05),
        ]
        for (i, (t, high, low, long)) in bars.enumerated() {
            let end = i == bars.count - 1
            for (k, x) in high.enumerated() {
                let p = [-0.25, 0.1, 0.3, -0.05][k], g = [-2.0, -5, -6, -8][k]
                m.play(trumpet, x, 0.9, turn: i + k, Stroke(at: t + Double(k) * 0.004, gain: g, length: min(long, 0.3), release: 0.09, pan: p))
                if end || long > 0.2 { m.play(open, x, Stroke(at: t + 0.01, gain: g - 1, from: 0.03, length: long, attack: 0.03, release: 0.22, pan: p)) }
                m.play(clarinet, x + (x < 80 ? 12 : 0), turn: k, Stroke(at: t, gain: g - 9, length: min(long, 0.4), release: 0.1, pan: -p))
            }
            for x in low {
                m.play(x < 50 ? tuba : trombone, x, turn: i, Stroke(at: t, gain: -5, length: min(long, 0.7), attack: 0.005, release: 0.14, pan: 0.3))
                if end { m.play(trombone, max(48, x), turn: 1, Stroke(at: t, gain: -7, length: long, attack: 0.01, release: 0.25, pan: 0.35)) }
            }
            m.play(prop("snare_hit_vl\(end || i == 3 ? "12" : "8")_rr\(i % 2 + 1)"), Stroke(at: t, gain: -9, length: 0.2, release: 0.1))
        }
        for i in 0..<5 { m.play(prop("snare_hit_vl4_rr\(i % 2 + 1)"), Stroke(at: 0.58 + Double(i) * 0.028, gain: -17 + Double(i), length: 0.05, release: 0.04)) }
        for (t, p) in [(0.0, 5.0), (0.42, 0), (1.0, 5), (1.17, 0), (1.34, 5)] { m.play(prop("Timpani3_Hit_v\(t == 1 || t == 1.34 ? 4 : 3)"), Stroke(at: t, gain: t > 1 ? -8 : -6, pitch: p - 5, length: 0.3, release: 0.3)) }
        m.play(prop("cymbal_crash1_mf2"), Stroke(at: 1, gain: -8, length: 0.9, release: 1.2))
        m.play(prop("bassdrum_hit_mf1"), Stroke(at: 1, gain: -6, length: 0.3, release: 0.4))
        for i in 0..<9 { m.play(harp, 60 + [0, 4, 7, 12, 16, 19, 24, 28, 31][i], 0.7, Stroke(at: 0.98 + Double(i) * 0.03, gain: -10, length: 0.8, release: 0.6, pan: -0.4 + Double(i) * 0.08)) }
        for (i, x) in [96.0, 91, 96].enumerated() { m.play(glock, x, 0.6, Stroke(at: 1.0 + Double(i) * 0.17, gain: -9, length: 0.5, release: 0.6)) }
    }

    // MARK: Work

    private let room = Room(size: (9, 7, 4), tail: 0.5, seed: 3)

    /// One take, in the room and at its loudness.
    func record(_ c: Cue, _ k: Int) -> Mix {
        var m = Mix(4.2)
        c.takes[k](&m)
        // Speakers of a phone give nothing below; there it would only take strength from the rest.
        m.filter { .low(cut: 45) }
        var wet = room.echo(m)
        wet.filter { .low(cut: 180) }
        m.add(wet, c.echo)
        m.scale(c.loud - m.loudest())
        m.limit()
        m.trim()
        return m
    }
}
