import CoreGraphics
import Foundation

/// Emperor Pavo, who took the sun's rays because they suited him.
enum PavoArt {
    enum Look: Int, CaseIterable { case strut1, strut2, call, fly1, fly2, dive, stuck1, stuck2, dizzy, plucked }

    /// Wide enough for the train of his tail on either side.
    static let size = CGSize(width: 340, height: 250), feet = CGPoint(x: 170, y: 24)
    private static let blue = Tone(0x123a78, 0x2f8fd6), teal = Tone(0x0f5a5c, 0x46b87a), gold = Tone(0xc9731f, 0xffd25e)
    private static let red = Tone(0x8f1f33, 0xe2452b), ink = Ink(0x10152e), white = Tone(0xb9c3cf, 0xfffaec)

    static func paint(_ look: Look, facing: Double, scale: Double) -> CGImage {
        let f = figure(look)
        guard look == .stuck1 || look == .stuck2 else { return f.image(size.width, size.height, feet: feet, scale: scale, facing: facing) }
        // Upside down, beak in the floor.
        let c = Canvas(size.width, size.height, scale: scale, origin: feet)
        f.paint(on: c, at: -46 * facing, 142, facing: facing, turn: .pi - 0.12 * facing)
        return c.image
    }

    /// The great fan, opened behind him. `golden` plumes are what he has left.
    static func fan(golden: Int, scale: Double) -> CGImage {
        var f = Figure()
        for ring in 0..<2 {
            let n = ring == 0 ? 15 : 12, long = ring == 0 ? 1.95 : 1.5
            for k in 0..<n {
                let a = .pi / 2 - (Double(k) / Double(n - 1) - 0.5) * 3.35
                PropArt.feather(&f, golden: false, at: cos(a) * 22, sin(a) * 22, size: long, turn: a - .pi / 2)
            }
        }
        for k in 0..<golden {
            let a = .pi / 2 - (Double(k) - Double(golden - 1) / 2) * 0.44
            PropArt.feather(&f, golden: true, at: cos(a) * 14, sin(a) * 14, size: 1.22, turn: a - .pi / 2)
        }
        return f.image(480, 300, feet: CGPoint(x: 240, y: 72), scale: scale)
    }

    private static func figure(_ look: Look) -> Figure {
        var f = Figure()
        let flying = look == .fly1 || look == .fly2 || look == .dive, stuck = look == .stuck1 || look == .stuck2, bare = look == .plucked
        // Long folded train.
        if !bare {
            let rise = flying ? 0.35 : stuck ? 0.6 : 0
            for (k, a) in [(1.2, 0.18), (1.3, 0.04), (1.22, -0.1)] {
                PropArt.feather(&f, golden: false, at: -34, 62, size: k, turn: .pi / 2 + a - rise)
            }
            f.form(P("M-18 -84 C-50 -92 -84 -78 -112 -56 C-88 -52 -52 -44 -22 -48 Z").placed(0, 0, 1, turn: -rise * 0.4), teal, 5)
        } else {
            f.form(P("M-30 -66 L-52 -76 L-44 -64 L-54 -56 L-30 -54 Z"), blue, 2.4)
        }
        // Legs
        let step = look == .strut1 ? 1.0 : look == .strut2 ? -1.0 : 0
        for (x, k) in [(-10.0, step), (12, -step)] {
            let kick = stuck ? (look == .stuck1 ? 14.0 : -14) * (x < 0 ? 1 : -1) : 0
            let end = flying ? (x - 22, 34.0) : (x + k * 14 + kick, max(0, k) * 9)
            f.form(limb([(x, 48), (x + (end.0 - x) * 0.5 + 5, (48 + end.1) / 2), (end.0, end.1 + 3)], [4.6, 3.4, 3]), gold, 1.4)
            f.line(P("M-7 0 L0 -4 L12 0 M0 -4 L4 1").placed(end.0, end.1 + 1), gold.light, 4)
        }
        // Body, cape and medal
        f.form(P("M-38 -66 C-40 -92 -14 -108 12 -104 C36 -100 44 -80 38 -62 C30 -42 -26 -38 -38 -66 Z"), blue, 7)
        let wing = P("M22 -4 C6 -22 -26 -24 -58 -4 C-48 2 -46 6 -50 12 C-40 11 -36 14 -37 19 C-14 24 16 16 22 -4 Z")
        let neck: [(Double, Double)] = look == .dive || stuck ? [(20, 84), (38, 108), (44, 138)] : look == .call ? [(18, 86), (26, 118), (34, 150)]
            : look == .dizzy || bare ? [(18, 86), (42, 104), (38, 134)] : [(18, 86), (38, 108), (30, 142)]
        f.form(limb(neck, [19, 12, 10]), blue, 4.4)
        f.form(P("M4 -104 C14 -112 32 -110 40 -100 L36 -88 C26 -98 12 -98 2 -92 Z"), red, 2.6)
        f.form(P("M32 -92 L26 -74 L38 -74 Z"), red, 1.4)
        f.form(ellipse(32, 70, 7, 7), gold, 2)
        let up = look == .fly1 ? 1.0 : look == .fly2 ? -0.9 : look == .call ? 0.55 : look == .dive ? 0.2 : bare ? -0.2 : 0
        if flying || look == .call {
            f.form(wing.copyScaled(y: 1.35).placed(-2, 88, 1.25, turn: -up * 0.85), blue.mixed(Ink(0x0c2350), 0.25), 5)
        } else { f.form(wing.placed(0, 74, 1), blue.mixed(Ink(0x0c2350), 0.2), 5) }

        let h = neck[2]
        func head(_ d: String) -> CGPath { P(d).placed(h.0, h.1, 1, turn: look == .call ? 0.25 : bare || look == .dizzy ? -0.2 : 0) }
        if look == .call {
            f.form(head("M12 -6 L38 -16 L14 0 Z"), gold, 1.8)
            f.form(head("M12 2 L31 10 L10 9 Z"), gold, 1.4)
        } else { f.form(head("M13 -7 L38 3 L13 8 Z"), gold, 2) }
        f.form(head("M-15 2 C-17 -14 -4 -20 8 -17 C19 -14 20 2 12 11 C0 16 -13 13 -15 2 Z"), blue, 3.4)
        f.form(head("M-2 -9 C4 -14 14 -12 17 -5 C15 5 6 8 -1 4 C-5 0 -5 -5 -2 -9 Z"), white, 1.8)
        if look == .dizzy || stuck || bare {
            f.line(head("M2 -7 L10 1 M10 -7 L2 1"), ink, 2.6)
        } else {
            f.flat(ellipse(0, 0, 4.6, 5.2).placed(h.0 + 7, h.1 + 3), ink)
            f.flat(ellipse(0, 0, 1.5, 1.8).placed(h.0 + 8, h.1 + 5), Ink(0xffffff))
            f.line(head("M-3 -13 L15 -7"), ink, 3)
            f.line(ellipse(0, 0, 8.6, 8.6).placed(h.0 + 7, h.1 + 2.4), gold.light, 2)      // his monocle
        }
        // Crest and crown
        if !bare {
            for a in [-0.45, -0.1, 0.25] {
                f.line(stroke([(h.0 - 1, h.1 + 15), (h.0 - 1 - sin(a) * 34, h.1 + 15 + cos(a) * 34)]), teal.light, 2)
                f.form(ellipse(h.0 - 1 - sin(a) * 36, h.1 + 15 + cos(a) * 36, 4.6, 5.4), Tone(0x14306e, 0x4fc0e0), 1.4)
            }
            f.form(head("M-14 -14 L-17 -31 L-7 -22 L0 -35 L7 -23 L16 -30 L13 -13 C5 -9 -6 -9 -14 -14 Z"), gold, 2.6)
            f.flat(ellipse(0, 0, 2.6, 2.6).placed(h.0 - 0.5, h.1 + 18), Ink(0xd8412f))
        }
        return f
    }
}
