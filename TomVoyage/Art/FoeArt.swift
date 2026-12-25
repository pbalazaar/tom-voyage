import CoreGraphics
import Foundation

/// The creatures. Each picture stands on 0, 0 and faces right.
enum FoeArt {
    enum Skin: String, CaseIterable {
        case crab, beetle, scarab, snail, vole
        case gull, vulture, hornet, owl
        case goose, armadillo, toad, hare, jelly, puffer, porcupine, cobra, wisp, icicle, boulder, snowball
    }

    static func skin(_ kind: Foe.Kind, _ realm: Realm) -> Skin {
        switch kind {
        case .walker: [.coral: .crab, .ember: .beetle, .mist: .snail, .hush: .vole][realm] ?? .scarab
        case .flyer: [.coral: .gull, .mist: .hornet, .hush: .owl][realm] ?? .vulture
        case .bobber: realm == .mist ? .hornet : .owl
        case .goose: .goose
        case .roller: .armadillo
        case .hopper: realm == .hush ? .hare : .toad
        case .jelly: .jelly
        case .puffer: .puffer
        case .prickly: .porcupine
        case .spitter: .cobra
        case .wisp: .wisp
        case .icicle: .icicle
        case .tumbler: realm == .hush ? .snowball : .boulder
        }
    }

    /// How many pictures a creature has, and what the last ones are for.
    static func frames(_ s: Skin) -> Int {
        switch s {
        case .crab, .beetle, .scarab, .snail, .vole, .porcupine: 4     // walking
        case .gull, .vulture, .owl, .jelly: 4                          // one beat
        case .hornet, .wisp: 2
        case .goose: 9              // 0-3 walk, 4 honk, 5-6 charge, 7-8 dizzy
        case .armadillo: 9          // 0-7 roll, 8 flattened
        case .toad, .hare: 2        // sit, leap
        case .puffer: 4             // from small to swollen
        case .cobra: 3              // sway, sway, spit
        case .icicle: 1
        case .boulder, .snowball: 8 // rolling
        }
    }

    static let size = CGSize(width: 176, height: 162), feet = CGPoint(x: 84, y: 22)
    private static let ink = Ink(0x17203f), cream = Tone(0xc9c0b4, 0xfffaec)

    static func paint(_ s: Skin, _ i: Int, facing: Double, scale: Double) -> CGImage {
        figure(s, i).image(size.width, size.height, feet: feet, scale: scale, facing: facing)
    }

    private static func eye(_ f: inout Figure, _ x: Double, _ y: Double, _ r: Double, look: Double = 0.35) {
        f.flat(ellipse(x, y, r, r * 1.12), Ink(0xfffaec))
        f.flat(ellipse(x + r * look, y - r * 0.05, r * 0.5, r * 0.62), ink)
    }

    private static func figure(_ s: Skin, _ i: Int) -> Figure {
        var f = Figure()
        let beat = Double(i) / 4 * 2 * .pi
        switch s {
        case .crab:
            let red = Tone(0x8f1f33, 0xf0593a)
            for side in [-1.0, 1] { for k in 0..<3 {
                let lift = max(0, sin(beat + Double(k) * 2.1 + (side > 0 ? 0 : 1.5))) * 5
                let x = side * (13 + Double(k) * 6)
                f.form(limb([(side * 12, 13), (x + side * 7, 13 + lift * 0.5), (x + side * 10, lift)], [3.2, 2.8, 1.6]), red, 1.4)
            } }
            let up = sin(beat) * 2.5
            for side in [-1.0, 1] {
                f.form(limb([(side * 21, 20), (side * 33, 24), (side * 34, 34 + up * side)], [4, 4, 4]), red, 1.6)
                let claw = P("M-8 2 C-13 -8 -8 -20 2 -21 C-2 -15 -1 -12 2 -9 C4 -13 8 -16 12 -15 C14 -6 8 5 0 6 C-4 6 -6 5 -8 2 Z")
                f.form(claw.placed(side * 34, 38 + up * side, 0.86, flip: side), red, 2.2)
            }
            for x in [-9.0, 9] { f.form(limb([(x, 32), (x * 1.15, 44)], [2.4, 2.2]), red, 1); eye(&f, x * 1.15, 48, 6.4) }
            f.form(P("M-27 -12 C-30 -30 -15 -39 0 -39 C15 -39 30 -30 27 -12 C22 -5 -22 -5 -27 -12 Z"), red, 4)
            f.line(P("M-8 -16 Q0 -11 8 -16"), ink, 2.2)
            for x in [-16.0, 16] { f.flat(ellipse(x, 21, 3.4, 2.4), Ink(0xffb08a)) }

        case .beetle, .scarab:
            let shell = s == .beetle ? Tone(0x4a1836, 0xb9354a) : Tone(0x0c3f55, 0x2fa79c)
            let gold = s == .beetle ? Ink(0xf6a93b) : Ink(0xffd25e)
            for k in 0..<3 {
                let x = -16 + Double(k) * 15, lift = max(0, sin(beat + Double(k) * 2.1)) * 6
                f.form(limb([(x, 14), (x + 3, 8 + lift), (x + 7, lift * 0.7)], [3.4, 2.8, 2]), Tone(0x1c1430, 0x54304e), 1.2)
            }
            f.form(P("M18 -8 C16 -22 24 -28 31 -26 C39 -24 41 -14 37 -8 C32 -3 22 -3 18 -8 Z"), Tone(0x1c1430, 0x54304e), 2)
            f.form(P("M32 -24 C35 -36 42 -42 50 -41 C45 -36 42 -30 39 -20 Z"), Tone(0x6e3b28, 0xe9a04e), 1.6)
            eye(&f, 31, 17, 4.6)
            f.form(P("M-32 -8 C-34 -32 -14 -43 4 -41 C20 -39 27 -26 25 -9 C10 -5 -20 -5 -32 -8 Z"), shell, 4)
            f.line(P("M-31 -12 C-10 -10 6 -14 13 -38"), shell.dark, 2.2)
            for (x, y, r) in [(-16.0, 24.0, 3.6), (-4, 32, 3), (-6, 18, 3.2), (-22, 15, 2.4)] { f.flat(ellipse(x, y, r), gold) }

        case .snail:
            let body = Tone(0x24505a, 0x94c57a), crawl = sin(beat) * 2.5
            f.form(P("M-34 0 C-30 -8 -18 -12 0 -12 L20 -12 C22 -24 26 -30 33 -30 C41 -30 43 -20 41 -10 C40 -2 34 0 26 0 Z").placed(crawl * 0.4, 0), body, 2.4)
            for x in [30.0, 38] {
                f.form(limb([(x + crawl * 0.4, 26), (x + 2 + crawl, 38), (x + 4 + crawl, 46)], [2, 1.7, 1.5]), body, 0.8)
                eye(&f, x + 4 + crawl, 48, 4)
            }
            f.line(P("M32 -13 Q36 -10 40 -13"), ink, 1.8)
            f.form(ellipse(-4, 31, 25, 24), Tone(0x8f3b2c, 0xf0a04e), 4)
            let coil = CGMutablePath()
            for k in 0...60 {
                let a = Double(k) / 60 * 4.4 * .pi, r = 19 - Double(k) / 60 * 17
                let q = CGPoint(x: -4 + cos(a) * r, y: 31 + sin(a) * r * 0.95)
                k == 0 ? coil.move(to: q) : coil.addLine(to: q)
            }
            f.line(coil, Ink(0x8f3b2c), 3)

        case .vole:
            let coat = Tone(0x4b2c3c, 0xb27b58), step = sin(beat)
            for (x, k) in [(-11.0, step), (11, -step)] { f.form(ellipse(x + k * 5, 4 + max(0, k) * 4, 8, 4.6), Tone(0x3a2030, 0xe8a07a), 1.4) }
            f.form(P("M-26 -10 C-30 -34 -14 -44 2 -44 C20 -44 30 -32 27 -12 C22 -2 -20 -2 -26 -10 Z").placed(0, abs(step) * 2), coat, 4)
            f.form(P("M4 -6 C0 -16 8 -26 18 -26 C28 -24 28 -12 24 -7 C18 -3 8 -3 4 -6 Z").placed(0, abs(step) * 2), cream, 2)
            for x in [-6.0, 10] { f.form(ellipse(x, 45 + abs(step) * 2, 6, 5.6), coat, 1.6) }
            eye(&f, 14, 32 + abs(step) * 2, 5)
            f.flat(ellipse(27, 25 + abs(step) * 2, 3.4, 2.8), Ink(0xe0736a))
            f.form(P("M-27 -20 C-10 -12 10 -12 28 -20 L28 -13 C10 -5 -10 -5 -27 -13 Z").placed(0, abs(step) * 2 - 2), Tone(0x1d5a7a, 0x4fb0c0), 1.6)

        case .gull, .vulture:
            let gull = s == .gull, up = [1.0, 0.25, -0.8, 0.15][i]
            let coat = gull ? Tone(0x8fa5b8, 0xfffdf2) : Tone(0x331a38, 0x7d4a62)
            let wing = gull ? Tone(0x7f97ae, 0xe6edf0) : Tone(0x2a1430, 0x643a56)
            func side(_ depth: Double) -> CGPath {
                P("M-10 0 C-16 -16 -30 -34 -54 -42 C-46 -30 -44 -26 -47 -22 C-40 -20 -38 -16 -39 -12 C-32 -11 -30 -8 -30 -4 C-22 -3 -4 0 8 4 Z")
                    .copyScaled(y: up >= 0 ? 0.55 + 0.45 * up : up * 0.75).placed(-2, 22, depth, turn: up >= 0 ? (1 - up) * 0.5 - 0.1 : -0.1)
            }
            f.form(side(0.82).placed(9, 3), wing.mixed(Ink(0x24305a), 0.25), 2)
            f.form(P("M-34 -16 L-52 -22 L-46 -14 L-52 -8 L-32 -10 Z"), coat, 2)
            f.form(P("M-36 -13 C-28 -26 -8 -30 8 -28 C20 -27 26 -20 24 -13 C16 -5 -20 -4 -36 -13 Z"), coat, 3)
            if gull {
                f.form(P("M12 -30 C14 -38 30 -40 34 -31 C36 -24 28 -18 20 -19 C14 -20 11 -24 12 -30 Z"), coat, 2.4)
                f.form(P("M32 -31 L47 -27 L33 -23 Z"), Tone(0xc9591f, 0xffa630), 1.4)
                eye(&f, 27, 31, 3.6)
                f.line(P("M22 -36 L31 -34"), ink, 2)
            } else {
                f.form(P("M12 -22 C10 -32 22 -36 28 -30 C32 -24 26 -16 18 -16 Z"), cream, 1.8)
                f.form(P("M18 -30 C18 -42 32 -44 37 -36 C39 -30 32 -24 24 -26 Z"), Tone(0xa8404e, 0xf08a74), 2)
                f.form(P("M35 -38 C44 -39 49 -33 46 -26 C42 -29 38 -30 34 -30 Z"), Tone(0xb9752a, 0xffd27a), 1.4)
                eye(&f, 31, 36, 3.4)
                f.line(P("M25 -42 L35 -39"), ink, 2)
            }
            f.form(side(1), wing, 2.6)

        case .hornet:
            let buzz = i == 0 ? 0.0 : 1.0
            for (dx, k) in [(8.0, 0.8), (0, 1)] {
                f.flat(P("M0 0 C-14 -10 -30 -30 -24 -40 C-14 -44 2 -20 4 -2 Z").placed(dx - 4, 38, k, turn: -buzz * 0.7 + 0.2), Ink(0xf4fbf4, 0.82))
            }
            f.form(P("M-40 -12 L-26 -20 L-26 -10 Z"), Tone(0x17203f, 0x3c456f), 1)
            f.form(P("M-34 -14 C-30 -30 -14 -36 0 -34 C8 -32 10 -14 2 -10 C-12 -5 -28 -6 -34 -14 Z"), Tone(0xc9731f, 0xffd04a), 3)
            for x in [-26.0, -14, -3] { f.flat(P("M0 0 C3 -8 3 -16 0 -23 L5 -23 C8 -16 8 -8 5 0 Z").placed(x, x < -20 ? 8 : 7), ink) }
            f.form(ellipse(16, 23, 13, 12.4), Tone(0xc9731f, 0xffd04a), 2.6)
            eye(&f, 21, 25, 5.4)
            f.line(P("M14 -34 L25 -30"), ink, 2.6)
            f.line(P("M10 -34 Q10 -44 17 -47"), ink, 1.8)
            f.line(P("M17 -14 Q22 -11 26 -14"), ink, 1.8)

        case .owl:
            let up = [1.0, 0.2, -0.8, 0.2][i], coat = Tone(0x3c4d7c, 0xb7c6e0)
            for side in [-1.0, 1] {
                f.form(P("M0 0 C10 -14 28 -22 44 -16 C40 -10 42 -6 36 -3 C34 2 28 3 24 4 C18 10 8 10 0 8 Z")
                    .placed(side * 14, 26, 1, turn: side * up * 0.55, flip: side), coat.mixed(Ink(0x24305a), 0.2), 2.4)
            }
            f.form(P("M-20 -12 C-24 -34 -20 -48 0 -48 C20 -48 24 -34 20 -12 C14 0 -14 0 -20 -12 Z"), coat, 3.4)
            f.form(P("M-11 -8 C-14 -22 -8 -26 0 -26 C8 -26 14 -22 11 -8 C6 -3 -6 -3 -11 -8 Z"), cream, 1.8)
            f.form(P("M-20 -40 L-22 -56 L-8 -47 Z").joined(P("M20 -40 L22 -56 L8 -47 Z")), coat, 1.6)
            for x in [-8.5, 9.5] {
                f.flat(ellipse(x, 36, 9, 9), Ink(0xfffaec))
                f.flat(ellipse(x + 1, 36, 6, 6), Ink(0xf6a93b))
                f.flat(ellipse(x + 1.6, 36, 3.2, 3.6), ink)
            }
            f.form(P("M-3 -33 L4 -33 L.6 -25 Z"), Tone(0xc9591f, 0xffa630), 1)

        case .goose: goose(&f, i)

        case .armadillo:
            let shell = Tone(0x5a2b2c, 0xd98a4a)
            if i == 8 {
                f.form(P("M-36 -2 C-38 -22 -20 -27 0 -27 C20 -27 38 -22 36 -2 Z"), shell, 3)
                for x in stride(from: -26.0, through: 26, by: 10.4) { f.line(P("M0 -2 C\(x * 0.1) -12 0 -20 \(-x * 0.3) -25").placed(x, 0), shell.dark, 2.4) }
                eye(&f, 26, 11, 5, look: 0)
                eye(&f, 15, 12, 5, look: 0)
            } else {
                let turn = -Double(i) / 8 * 2 * .pi
                f.form(ellipse(0, 28, 28, 27.4), shell, 5)
                for k in 0..<7 {
                    let a = turn + Double(k) / 7 * 2 * .pi
                    f.line(stroke((0...6).map { q in
                        let r = 7 + 20 * Double(q) / 6, b = a + 0.5 * sin(Double(q) / 6 * .pi)
                        return (cos(b) * r, 28 + sin(b) * r)
                    }), shell.dark, 2.6)
                }
                f.form(ellipse(0, 28, 8.4, 8.2), Tone(0x8f4a30, 0xf6c98a), 2)
            }

        case .toad:
            let skin = Tone(0x1f5548, 0x8fc25a)
            if i == 0 {
                f.form(P("M-34 -2 C-38 -16 -24 -26 -14 -20 C-8 -12 -14 0 -20 0 Z"), skin, 2)
                f.form(P("M-26 -4 C-30 -26 -14 -36 4 -36 C24 -36 34 -24 32 -10 C28 0 -18 0 -26 -4 Z"), skin, 3.6)
                f.form(P("M4 -3 C2 -14 12 -20 24 -18 C32 -16 32 -8 28 -4 C22 0 10 0 4 -3 Z"), cream, 1.8)
                f.form(ellipse(22, 3, 9, 3.6).joined(ellipse(-18, 3, 11, 3.6)), skin, 1.2)
            } else {
                f.form(limb([(-16, 14), (-32, 6), (-46, -8)], [7, 5, 3]), skin, 2)
                f.form(limb([(16, 12), (28, 3), (40, 2)], [5, 4, 3]), skin, 1.6)
                f.form(P("M-26 -12 C-28 -30 -10 -38 8 -38 C26 -38 36 -26 33 -14 C26 -4 -16 -4 -26 -12 Z"), skin, 3.6)
                f.form(P("M6 -7 C4 -16 12 -22 24 -21 C33 -19 33 -12 29 -8 C22 -4 12 -4 6 -7 Z"), cream, 1.8)
            }
            for x in [8.0, 22] { f.form(ellipse(x, 38, 8, 7.4), skin, 1.6); eye(&f, x + 1, 39, 5) }
            f.line(P("M8 -20 Q22 -14 33 -21"), ink, 2)
            for (x, y) in [(-14.0, 24.0), (-6, 30), (-18, 14)] { f.flat(ellipse(x, y, 3, 2.6), skin.dark) }

        case .hare:
            let coat = Tone(0x8aa6c8, 0xffffff), leap = i == 1
            f.form(ellipse(-26, leap ? 24 : 14, 7, 6.6), coat, 1.6)
            if leap {
                f.form(limb([(-14, 18), (-30, 10), (-44, -2)], [8, 5.6, 3.6]), coat, 2)
                f.form(limb([(14, 16), (28, 12), (40, 2)], [5, 4, 3]), coat, 1.6)
                f.form(P("M-26 -20 C-24 -34 -6 -36 10 -32 C20 -28 22 -18 16 -12 C4 -6 -20 -8 -26 -20 Z"), coat, 3)
            } else {
                f.form(P("M-26 -10 C-26 -30 -10 -34 4 -30 C16 -26 18 -8 12 -2 L-18 -2 C-24 -3 -26 -6 -26 -10 Z"), coat, 3)
                f.form(ellipse(-10, 4, 14, 4.4).joined(ellipse(14, 3.4, 7, 3.6)), coat, 1.6)
            }
            let y = leap ? 34.0 : 36, lay = leap ? 0.9 : 0.15
            for (x, k) in [(12.0, 0.92), (18, 1.0)] {
                f.form(P("M-5 0 C-9 -16 -6 -32 0 -36 C6 -32 8 -16 5 0 Z").placed(x, y + 8, k, turn: lay), coat, 1.8)
                f.flat(P("M-2 -4 C-4 -16 -3 -26 0 -30 C3 -26 4 -16 2 -4 Z").placed(x, y + 8, k, turn: lay), Ink(0xf3a9a0))
            }
            f.form(P("M0 0 C-2 -16 12 -20 22 -16 C32 -12 34 -2 28 4 C20 10 2 10 0 0 Z").placed(4, y - 2), coat, 2.6)
            eye(&f, 24, y + 4, 4.6)
            f.flat(ellipse(36, y - 1, 2.8, 2.4), Ink(0xe0736a))

        case .jelly:
            let pulse = sin(beat), bell = Tone(0x7a2a78, 0xff9fb0)
            for k in 0..<5 {
                let x = -16 + Double(k) * 8
                f.form(limb((0...4).map { q in (x + sin(beat + Double(q) * 1.1 + Double(k)) * 4, 26 - Double(q) * 9 - pulse * 2) }, [3.4, 3, 2.6, 2, 1.2]),
                       Tone(0x9c3a86, 0xffc0c4), 1)
            }
            f.form(P("M-28 -22 C-30 -46 -14 -58 0 -58 C14 -58 30 -46 28 -22 C22 -17 18 -26 12 -20 C6 -15 2 -26 -4 -20 C-10 -15 -14 -26 -19 -20 C-23 -16 -26 -18 -28 -22 Z")
                .copyScaled(x: 1 + pulse * 0.06, y: 1 - pulse * 0.05), bell, 4)
            for (x, r) in [(-10.0, 4.0), (4, 5), (15, 3)] { f.flat(ellipse(x, 43, r, r * 0.8), Ink(0xffe0d8)) }
            f.flat(ellipse(-7, 30, 2.6, 3.4).joined(ellipse(9, 30, 2.6, 3.4)), ink)

        case .puffer:
            let t = Double(i) / 3, rx = 22 + 25 * t, ry = 17 + 25 * t, cy = 21 + 22 * t
            let skin = Tone(0xb9651f, 0xffcf52)
            for k in 0..<18 {
                let a = Double(k) / 18 * 2 * .pi, l = 3 + 9 * t
                f.flat(polygon([(cos(a - 0.09) * rx, cy + sin(a - 0.09) * ry), (cos(a) * (rx + l), cy + sin(a) * (ry + l)), (cos(a + 0.09) * rx, cy + sin(a + 0.09) * ry)]), Ink(0x8f4418))
            }
            f.form(P("M0 0 L-16 -12 L-12 0 L-16 12 Z").placed(-rx + 3, cy), Tone(0x8f4418, 0xf0903a), 2)
            f.form(ellipse(0, cy, rx, ry), skin, 4 + 2 * t)
            f.form(P("M-\(rx * 0.7) \(-cy + ry * 0.3) C-\(rx * 0.3) \(-cy + ry * 0.5) \(rx * 0.5) \(-cy + ry * 0.4) \(rx * 0.9) \(-cy + ry * 0.2) C\(rx * 0.7) \(-cy + ry * 0.95) -\(rx * 0.4) \(-cy + ry * 1.05) -\(rx * 0.7) \(-cy + ry * 0.3) Z"), cream, 2)
            f.form(P("M0 0 C-6 -8 -14 -8 -16 -2 C-12 4 -4 4 0 0 Z").placed(-2, cy - 1, 0.9 + 0.3 * t, turn: 0.3), Tone(0x8f4418, 0xf0903a), 1.6)
            eye(&f, rx * 0.52, cy + ry * 0.3, 6 + 2.4 * t)
            f.form(ellipse(rx * 0.94, cy - 1, 4.4, 5), Tone(0x8f4418, 0xf0903a), 1.2)
            f.line(stroke([(rx * 0.3, cy + ry * 0.3 + 9 + 2 * t), (rx * 0.75, cy + ry * 0.3 + 6 + 2 * t)]), ink, 2.6)

        case .porcupine:
            let step = sin(beat), coat = Tone(0x4a2a36, 0xa8735a)
            for (x, k) in [(-12.0, step), (14, -step)] { f.form(ellipse(x + k * 4, 3.6 + max(0, k) * 3, 7, 4), Tone(0x3a1f2c, 0x7a4a42), 1.2) }
            for (n, r, dark) in [(15, 37.0, true), (13, 31.0, false)] {
                for k in 0..<n {
                    let a = 0.35 + Double(k) / Double(n - 1) * 2.7, b = 0.075
                    let tip = (cos(a) * r - 6, 13 + sin(a) * r)
                    f.form(polygon([(cos(a - b) * 15 - 6, 13 + sin(a - b) * 15), tip, (cos(a + b) * 15 - 6, 13 + sin(a + b) * 15)]),
                           dark ? Tone(0x2f1a2c, 0x6a4250) : Tone(0x8f7a70, 0xfff0d0), 1)
                }
            }
            f.form(P("M-28 -6 C-30 -22 -18 -28 -4 -28 C10 -28 18 -20 18 -8 C12 -2 -22 -2 -28 -6 Z"), Tone(0x3a2030, 0x7a4a4e), 2.6)
            f.form(P("M10 -4 C6 -16 14 -24 24 -20 C32 -17 38 -12 40 -8 C34 -2 18 0 10 -4 Z"), coat, 2.2)
            eye(&f, 23, 15, 4)
            f.flat(ellipse(39, 9, 3, 2.6), ink)
            f.line(P("M18 -23 L28 -19"), ink, 2)

        case .cobra:
            let sway = i == 2 ? 6.0 : (i == 0 ? -1.5 : 1.5), skin = Tone(0x5a2a2c, 0xe09a3c), belly = Tone(0xc9803a, 0xffe6a8)
            f.form(ellipse(-2, 7, 28, 8), skin, 2.4)
            f.form(ellipse(2, 15, 20, 7), skin, 2.4)
            f.form(limb([(2, 16), (-3, 28), (sway, 42), (sway + 2, 56)], [8, 7.4, 7, 6]), skin, 2.4)
            f.form(P("M-17 6 C-22 -8 -14 -22 0 -24 C14 -22 22 -8 17 6 C10 18 -10 18 -17 6 Z").placed(sway, 50), skin, 3)
            f.form(P("M-7 12 C-10 -4 -6 -14 1 -16 C9 -14 12 -4 9 12 C4 18 -3 18 -7 12 Z").placed(sway + 2, 49), belly, 1.8)
            for y in [38.0, 44, 50] { f.line(stroke([(sway - 4, y), (sway + 9, y)]), Ink(0xc9803a), 1.8) }
            f.form(P("M-9 2 C-12 -10 0 -15 12 -11 C22 -8 24 0 18 4 C8 8 -6 8 -9 2 Z").placed(sway + 3, 68), skin, 2.4)
            eye(&f, sway + 9, 73, 4)
            f.line(P("M-1 -10 L9 -7").placed(sway + 4, 69), ink, 2.2)
            if i == 2 {
                f.flat(ellipse(sway + 20, 65, 6, 6.6), ink)
                f.flat(P("M-3 0 L0 8 L2 0 Z").placed(sway + 19, 70), Ink(0xfffaec))
            } else {
                f.line(P("M0 0 L10 1 L15 -3 M10 1 L15 5").placed(sway + 21, 66), Ink(0xd8412f), 1.6)
            }

        case .wisp:
            let lick = i == 0 ? 1.0 : -1.0
            f.form(P("M0 2 C-20 0 -24 -18 -16 -30 C-12 -36 -12 -42 -14 -50 C-4 -46 0 -40 2 -34 C6 -40 6 -46 \(4 + lick * 3) -58 C16 -48 24 -34 21 -18 C19 -4 10 2 0 2 Z"), Tone(0xd8361f, 0xff8a2a), 4)
            f.form(P("M0 -2 C-12 -3 -14 -14 -9 -22 C-5 -27 -4 -30 -4 -34 C4 -30 8 -26 9 -32 C16 -24 15 -8 8 -3 C6 -2 3 -2 0 -2 Z"), Tone(0xffa52e, 0xffe27a), 2.4)
            f.flat(ellipse(-4, 15, 2.6, 4).joined(ellipse(6, 15, 2.6, 4)), Ink(0x5a1430))
            f.line(P("M-10 -23 L-1 -20 M12 -23 L4 -20"), Ink(0x5a1430), 2)

        case .icicle:
            f.form(P("M-15 -62 L15 -62 C13 -48 8 -40 7 -28 C5 -16 3 -8 0 0 C-3 -10 -4 -18 -7 -28 C-10 -40 -13 -48 -15 -62 Z"), Tone(0x5a8fc0, 0xe6f8fb), 3)
            f.line(P("M-6 -56 C-5 -44 -3 -34 -1 -22"), Ink(0xffffff), 2.4)

        case .boulder, .snowball:
            // The light stays where it is; only the marks go round.
            let stone = s == .boulder ? Tone(0x5a2f42, 0xd08c5e) : Tone(0x86a6d2, 0xffffff), turn = -Double(i) / 8 * 2 * .pi
            f.form(ellipse(0, 38, 37.4, 37), stone, 8)
            for (a, r, k) in [(0.3, 20.0, 8.6), (1.9, 25, 6), (3.3, 14, 7.4), (4.7, 26, 7), (5.6, 8, 4.4)] {
                f.flat(ellipse(cos(a + turn) * r, 38 + sin(a + turn) * r, k, k * 0.74, turn: a + turn), stone.dark.faded(s == .boulder ? 0.6 : 0.42))
            }
            f.line(stroke([0.0, 0.2, 0.1, 0.34].enumerated().map { q, b in (cos(2.6 + turn + b) * (34 - Double(q) * 8), 38 + sin(2.6 + turn + b) * (34 - Double(q) * 8)) }), stone.dark, 2.6)
        }
        return f
    }

    private static func goose(_ f: inout Figure, _ i: Int) {
        let coat = Tone(0x93a8bb, 0xfffdf2), beak = Tone(0xc9591f, 0xffa630), hat = Tone(0x0c4a60, 0x25a59a), sash = Tone(0x8f1f33, 0xe2452b)
        let walking = i < 4, beat = Double(i) / 4 * 2 * .pi, step = walking ? sin(beat) : i == 5 ? 1.0 : i == 6 ? -1.0 : 0
        for (x, k) in [(-6.0, step), (8, -step)] {
            let reach = i == 5 || i == 6 ? 15.0 : 8
            f.form(limb([(x, 24), (x + k * reach * 0.5, 14), (x + k * reach, 4 + max(0, k) * 4)], [3.4, 2.8, 2.6]), beak, 1)
            f.form(P("M-5 0 L10 0 L8 -5 L-4 -5 Z").placed(x + k * reach, max(0, k) * 4), beak, 1)
        }
        let low = i == 5 || i == 6, bob = walking ? abs(step) * 1.6 : 0
        f.form(P("M-26 -34 L-46 -46 L-38 -34 L-47 -28 L-26 -24 Z").placed(0, bob), coat, 2)
        f.form(P("M-34 -34 C-30 -50 -8 -54 8 -50 C22 -46 27 -34 22 -25 C14 -13 -20 -13 -34 -34 Z").placed(0, bob), coat, 4)
        let neck: [(Double, Double)] = low ? [(12, 40), (28, 44), (44, 44)] : i == 4 ? [(12, 40), (18, 60), (20, 82)] : i >= 7 ? [(12, 40), (22 + Double(i - 7) * 5, 56), (18 - Double(i - 7) * 8, 70)]
            : [(12, 40), (20, 54), (19, 72)]
        let head = (neck[2].0, neck[2].1 + bob)
        f.form(limb(neck.map { ($0.0, $0.1 + bob) }, [11, 7.6, 7]), coat, 2.6)
        f.form(P("M4 -47 C12 -50 22 -46 25 -40 L23 -33 C16 -40 8 -42 1 -41 Z").placed(0, bob), sash, 1.8)
        f.form(P("M8 -42 L-14 -16 L-22 -19 L-2 -46 Z").placed(0, bob), sash, 1.8)
        // Wings fold back in a charge and spread for the honk.
        let spread = i == 4 ? 0.9 : low ? -0.35 : i >= 7 ? -0.2 : 0
        f.form(P("M10 -6 C-2 -16 -24 -14 -42 2 C-32 4 -30 6 -32 10 C-24 9 -20 11 -20 14 C-8 14 8 8 10 -6 Z").placed(4, 34 + bob, 1, turn: -spread), coat, 2.8)
        let tip = low ? -0.12 : i >= 7 ? 0.3 : 0
        func top(_ d: String) -> CGPath { P(d).placed(head.0, head.1, 1, turn: tip) }
        if i == 4 || low {
            f.form(top("M8 -4 L30 -12 L10 -1 Z"), beak, 1.4)
            f.form(top("M8 1 L25 7 L8 6 Z"), beak, 1.2)
        } else { f.form(top("M9 -5 L27 1 L9 5 Z"), beak, 1.4) }
        f.form(top("M-12 0 C-13 -12 -2 -15 6 -12 C14 -9 15 1 9 7 C0 11 -11 9 -12 0 Z"), coat, 2.6)
        f.form(top("M-13 -7 C-6 -12 4 -12 12 -8 L15 -11 C6 -17 -6 -17 -14 -12 Z"), hat, 1.4)
        f.form(top("M-11 -12 C-10 -25 6 -26 10 -12 C4 -16 -5 -16 -11 -12 Z"), hat, 2)
        f.form(top("M-2 -23 C-8 -33 -4 -43 4 -46 C9 -40 6 -30 2 -23 Z"), Tone(0x1c5f8f, 0x4fc0b0), 1.8)
        f.flat(ellipse(0, 0, 3, 3.6).placed(head.0 + 1, head.1 + 37), Ink(0xffd25e))
        if i >= 7 {
            f.line(P("M-1 -5 L6 1 M6 -5 L-1 1").placed(head.0 + 1, head.1, 1, turn: tip), ink, 2)
            for k in 0..<3 {
                let a = Double(k) / 3 * 2 * .pi + Double(i - 7) * 1.05
                f.flat(Motif.star.placed(head.0 + cos(a) * 24, head.1 + 30 + sin(a) * 6, 0.3), Ink(0xffd25e))
            }
        } else {
            eye(&f, head.0 + 4, head.1 + 2, 3.8)
            f.line(top("M-1 -8 L9 -4"), ink, 2.2)
        }
    }
}

extension CGPath {
    /// Stretched about 0, 0.
    func copyScaled(x: Double = 1, y: Double = 1) -> CGPath {
        var t = CGAffineTransform(scaleX: x, y: y)
        return copy(using: &t) ?? self
    }
}
