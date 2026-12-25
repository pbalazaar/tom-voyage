import CoreGraphics
import Foundation

/// Things to collect, to ride and to avoid.
enum PropArt {
    static let ink = Ink(0x17264a), gold = Tone(0xc9731f, 0xffd25e), cream = Tone(0xd9c79f, 0xfff6dc)
    static let wood = Tone(0x5c3340, 0xb9754a), red = Tone(0x9f2029, 0xec4a2f)

    static func coin(_ i: Int, _ scale: Double) -> CGImage {
        var f = Figure()
        let turn = cos(Double(i) / 6 * .pi), wide = max(0.16, abs(turn))
        f.form(ellipse(0, 0, 15 * wide + 1.6, 16.6), Tone(0x8f3f1f, 0xc9731f), 1)
        f.form(ellipse(0.6, 0.6, 13.4 * wide + 0.4, 14.4), gold, 2.4)
        if wide > 0.3 {
            // A compass rose.
            f.flat(polygon((0..<8).map { k in
                let a = Double(k) / 8 * 2 * .pi + .pi / 2, r = k % 2 == 0 ? 10.0 : 3.2
                return (cos(a) * r * wide + 0.6, sin(a) * r + 0.6)
            }), Ink(0xc9731f))
        }
        return f.image(38, 38, feet: CGPoint(x: 19, y: 19), scale: scale)
    }

    static func star(_ scale: Double, found: Bool = true) -> CGImage {
        var f = Figure()
        if found {
            f.flat(Motif.star.placed(0, 0, 1.24), Ink(0xfff6dc))
            f.form(Motif.star.placed(0, 0, 1.06), Tone(0xe0761c, 0xffd95e), 5)
            f.flat(Motif.star.placed(1, 1, 0.42), Ink(0xfff3c0))
        } else { f.form(Motif.star.placed(0, 0, 1.06), Tone(0x22315c, 0x4a5a88), 3) }
        return f.image(64, 64, feet: CGPoint(x: 32, y: 31), scale: scale)
    }

    static func heart(_ scale: Double, full: Bool = true) -> CGImage {
        var f = Figure()
        f.form(Motif.heart.placed(0, 0, 1.5), full ? Tone(0xa8242a, 0xff5a38) : Tone(0x2b3963, 0x46568a), 3)
        if full { f.flat(ellipse(-6.6, 9, 2.6, 3.6, turn: 0.6), Ink(0xffd2b8)) }
        return f.image(44, 44, feet: CGPoint(x: 22, y: 20), scale: scale)
    }

    /// The flag where Tom comes back: a luggage label on a pole.
    static func flag(_ i: Int, raised: Bool, _ scale: Double) -> CGImage {
        var f = Figure()
        f.form(ellipse(0, 3, 16, 5), Tone(0x3a2438, 0x7a5a58), 1.6)
        f.form(rounded(-3, 0, 6, 112, 3), wood, 1.8)
        f.form(ellipse(0, 114, 6, 6), gold, 1.8)
        let t = Double(i) / 4 * 2 * .pi
        func wavy(_ x: Double) -> Double { sin(t + x * 0.07) * x * 0.06 }
        var top: [(Double, Double)] = [], bottom: [(Double, Double)] = []
        for k in 0...10 {
            let x = Double(k) * 6
            top.append((x + 3, 106 + wavy(x) - (k > 7 ? Double(k - 7) * 5 : 0)))
            bottom.append((x + 3, 70 + wavy(x) + (k > 7 ? Double(k - 7) * 5 : 0)))
        }
        f.form(polygon(top + bottom.reversed()), raised ? red : Tone(0x5a6a88, 0xa9b8c4), 3)
        f.form(ellipse(49, 88 + wavy(46), 4.4, 4.4), cream, 1)
        f.flat(Motif.star.placed(25, 87 + wavy(22), 0.52), raised ? Ink(0xfff6dc) : Ink(0xe6ebe8))
        return f.image(96, 136, feet: CGPoint(x: 18, y: 6), scale: scale)
    }

    /// A postcard from Aunt Olive on a post.
    static func sign(_ scale: Double) -> CGImage {
        var f = Figure()
        f.form(rounded(-4, 0, 8, 50, 2), wood, 2)
        let card = polygon([(-31, 38), (29, 33), (33, 74), (-28, 79)])
        f.form(card, cream, 3)
        f.flat(polygon([(11, 56), (25, 55), (26.6, 72), (12.6, 73)]), Ink(0xd8412f))
        f.flat(ellipse(19, 64, 4.6, 4.8), Ink(0xffd25e))
        for y in [66.0, 58, 50] { f.line(stroke([(-22, y), (3, y - 2)]), Ink(0x4a6a88), 2.6) }
        f.line(stroke([(-22, 43), (18, 40)]), Ink(0x4a6a88), 2.6)
        return f.image(84, 92, feet: CGPoint(x: 42, y: 6), scale: scale)
    }

    static func balloon(_ scale: Double) -> CGImage {
        var f = Figure()
        for x in [-30.0, -11, 11, 30] { f.line(stroke([(x * 0.86, 56), (x * 1.5, 150)]), Ink(0x5c3340), 2) }
        let bag = P("M-34 -146 C-60 -178 -98 -206 -98 -262 C-98 -318 -54 -352 0 -352 C54 -352 98 -318 98 -262 C98 -206 60 -178 34 -146 Z")
        f.form(bag, red, 14)
        for (a, b) in [(-0.62, -0.24), (0.14, 0.5)] {
            // Cream gores, following the curve of the bag.
            let gore = CGMutablePath()
            let ys = stride(from: 146.0, through: 352, by: 6)
            func half(_ y: Double) -> Double { y < 262 ? 34 + 64 * sin((y - 146) / 116 * .pi / 2) : 98 * (max(0, 1 - pow((y - 262) / 90, 2))).squareRoot() }
            for y in ys { let q = CGPoint(x: half(y) * a, y: y); y == 146 ? gore.move(to: q) : gore.addLine(to: q) }
            for y in ys.reversed() { gore.addLine(to: CGPoint(x: half(y) * b, y: y)) }
            gore.closeSubpath()
            f.form(gore, Tone(0xe0b98a, 0xfff6dc), 5)
        }
        f.form(P("M-36 -140 L36 -140 L32 -154 L-32 -154 Z"), gold, 2)
        f.form(P("M-29 -58 L29 -58 L23 -4 C10 1 -10 1 -23 -4 Z"), Tone(0x6e3b28, 0xd99a52), 5)
        for y in [16.0, 30, 44] { f.line(P("M-25 -\(y) C-10 -\(y - 4) 10 -\(y - 4) 26 -\(y)"), Ink(0x8f5230), 2) }
        f.form(rounded(-33, 52, 66, 10, 5), Tone(0x4a2430, 0x94502f), 2)
        for x in [-31.0, 31] { f.form(ellipse(x, 38, 7, 11), cream, 2) }
        return f.image(216, 366, feet: CGPoint(x: 108, y: 6), scale: scale)
    }

    /// One of the sun's five golden rays.
    static func ray(_ scale: Double) -> CGImage {
        var f = Figure()
        f.flat(Motif.rays(16, 0, 70, from: 26, to: 74, width: 0.4), Ink(0xfff0b0, 0.55))
        f.form(P("M0 -140 C5 -96 12 -80 24 -70 C12 -60 5 -44 0 0 C-5 -44 -12 -60 -24 -70 C-12 -80 -5 -96 0 -140 Z"), Tone(0xf08a2a, 0xffe06a), 7)
        f.flat(P("M2 -112 C4 -88 8 -78 14 -71 C8 -64 4 -54 2 -30 C-1 -54 -4 -64 -8 -71 C-4 -78 -1 -88 2 -112 Z"), Ink(0xfff8dc))
        return f.image(160, 160, feet: CGPoint(x: 80, y: 8), scale: scale)
    }

    /// Whatever is bouncy is red, everywhere.
    static func spring(_ realm: Realm, pressed: Bool, _ scale: Double) -> CGImage {
        var f = Figure()
        let k = pressed ? 0.62 : 1.0
        if realm == .mist {
            f.form(P("M-14 0 C-11 -14 -12 -26 -10 -34 L10 -34 C12 -26 11 -14 14 0 Z").copyScaled(y: k), cream, 3)
            f.form(P("M-44 -26 C-44 -52 -22 -64 0 -64 C22 -64 44 -52 44 -26 C30 -18 -30 -18 -44 -26 Z").copyScaled(x: pressed ? 1.08 : 1, y: k), red, 6)
            for (x, y, r) in [(-20.0, 42.0, 6.4), (2, 54, 5.4), (20, 39, 7), (-3, 33, 4.4)] { f.flat(ellipse(x, y * k, r, r * 0.8 * k), Ink(0xfff6dc)) }
        } else {
            f.form(P("M-30 0 L30 0 L34 -50 L-34 -50 Z").copyScaled(y: k), cream, 4)
            for x in stride(from: -27.0, to: 20, by: 13.5) { f.line(stroke([(x, 7 * k), (x + 6.7, 46 * k), (x + 13.5, 7 * k)]), Ink(0x5c3340), 2.4) }
            f.form(rounded(-32, 0, 64, 8, 4), wood, 1.6)
            f.form(P("M-38 -50 C-34 -66 34 -66 38 -50 C34 -44 -34 -44 -38 -50 Z").copyScaled(x: pressed ? 1.06 : 1, y: k), red, 4)
            f.line(P("M-37 -50 C-30 -43 30 -43 37 -50").copyScaled(y: k), Ink(0xffd25e), 3)
        }
        return f.image(104, 76, feet: CGPoint(x: 52, y: 4), scale: scale)
    }

    /// A lift, three tiles wide, standing under 0, 0.
    static func lift(_ realm: Realm, _ i: Int, _ scale: Double) -> CGImage {
        var f = Figure()
        switch realm {
        case .coral, .palace:
            for x in [-68.0, 68] { f.form(rounded(x - 12, -32, 24, 22, 10), Tone(0x8f3b2c, 0xe9934e), 2.6) }
            for k in 0..<6 { f.form(rounded(-96 + Double(k) * 32, -14, 30.6, 14, 3), Tone(0x7a4638, k % 2 == 0 ? 0xd9a066 : 0xc98b54), 2.2) }
        case .ember:
            f.form(P("M-96 0 L96 0 L92 20 L74 34 L-74 34 L-92 20 Z"), Tone(0x4a2036, 0xa8505a), 4)
            f.form(P("M-96 0 L96 0 L94 9 L-94 9 Z"), Tone(0x8a3a48, 0xe08a5a), 2)
            for x in [-52.0, 0, 52] { f.flat(P("M-9 16 L9 16 L6 26 L-6 26 Z").placed(x, 0), Ink(0x3a1830)) }
        case .mist:
            f.form(P("M-98 2 C-70 -8 60 -8 100 -4 C74 22 40 34 -8 32 C-52 30 -84 18 -98 2 Z"), Tone(0x1f5548, 0x7dbb58), 5)
            f.line(P("M-92 4 C-40 8 40 6 92 -1"), Ink(0xd3e08a), 3)
            for x in stride(from: -66.0, through: 60, by: 21) { f.line(P("M0 6 C4 14 10 20 18 24").placed(x, 0), Ink(0x1f5548), 2) }
        case .hush:
            f.form(P("M-96 0 L96 0 L88 16 L60 22 L44 38 L20 26 L-14 34 L-40 22 L-80 18 Z"), Tone(0x4a86ba, 0xc9eef5), 5)
            f.form(P("M-97 -3 C-60 -7 60 -7 97 -3 L94 7 C40 12 -40 12 -94 7 Z"), Tone(0xa9c8e0, 0xffffff), 2)
        case .sol:
            let t = Double(i) / 4 * 2 * .pi
            func y(_ x: Double) -> Double { sin(t + x * 0.045) * 3.4 }
            let xs = Array(stride(from: -96.0, through: 96, by: 8))
            f.form(polygon(xs.map { ($0, y($0)) } + xs.reversed().map { ($0, y($0) - 13) }), Tone(0x7a1f3a, 0xd8412f), 3)
            f.line(stroke(xs.map { ($0, y($0) - 4) }), Ink(0xffd25e), 3)
            for x in stride(from: -80.0, through: 80, by: 32) { f.flat(polygon([(x, y(x) - 3), (x + 7, y(x) - 7), (x, y(x) - 11), (x - 7, y(x) - 7)]), Ink(0xfff0b8)) }
            for x in [-94.0, 94] { for q in [-4.0, 0, 4] { f.line(stroke([(x + q, y(x) - 11), (x + q * 1.6, y(x) - 25)]), Ink(0xffd25e), 2.6) } }
        }
        return f.image(224, 64, feet: CGPoint(x: 112, y: 48), scale: scale)
    }

    static func rope(_ length: Double, _ realm: Realm, _ scale: Double) -> CGImage {
        // Hangs down from 0, 0.
        var f = Figure()
        let vine = realm == .mist, tone = vine ? Tone(0x1f5548, 0x8fc25a) : Tone(0x7a4a34, 0xe8bf7a)
        f.form(rounded(-4.4, -length, 8.8, length, 4), tone, 2.4)
        for y in stride(from: 8.0, to: length - 8, by: 13) {
            if vine, Int(y / 13) % 3 == 0 {
                let side = Int(y / 13) % 2 == 0 ? 1.0 : -1.0
                f.form(P("M0 0 C6 -10 18 -10 22 -2 C16 6 6 6 0 0 Z").placed(side * 3, -y, 0.9, turn: -0.3 * side, flip: side), tone, 1.8)
            } else { f.line(stroke([(-3.4, -y), (3.4, -y - 5)]), tone.dark, 1.8) }
        }
        f.form(ellipse(0, -length + 3, 8.4, 9), tone, 2.4)
        f.form(rounded(-13, -6, 26, 12, 5), wood, 2.4)
        return f.image(56, length + 24, feet: CGPoint(x: 28, y: length + 10), scale: scale)
    }

    /// One tile of a ledge that will not hold for long, standing on 0, 0 with its left corner.
    static func ledge(_ realm: Realm, _ seed: Int, _ scale: Double) -> CGImage {
        var f = Figure(), dice = Dice(seed + 77)
        let tone = Scheme.of(realm, .day).crumble, low = 26 + dice.roll() * 12
        f.form(polygon([(0.5, 64), (63.5, 64), (63.5, low + 8), (52, low), (40, low + 7), (30, low - 5), (16, low + 5), (0.5, low + 2)]), tone, 4)
        f.form(polygon([(0, 64), (64, 64), (64, 54), (46, 50), (30, 54), (14, 50), (0, 54)]), Tone(dark: tone.light, light: tone.light.mixed(Ink(0xffffff), 0.45)), 2)
        let x = 14 + dice.roll() * 30
        f.line(stroke([(x, 56), (x + 7, 47), (x + 1, 40), (x + 10, 31)]), tone.dark, 2.6)
        f.line(stroke([(x + 1, 40), (x - 9, 35)]), tone.dark, 2)
        return f.image(72, 72, feet: CGPoint(x: 4, y: 4), scale: scale)
    }

    static func bubble(_ r: Double, _ scale: Double) -> CGImage {
        let c = Canvas(r * 2 + 6, r * 2 + 6, scale: scale, origin: CGPoint(x: r + 3, y: r + 3))
        c.fill(ellipse(0, 0, r), Ink(0xdff6f4, 0.28))
        c.line(ellipse(0, 0, r), Ink(0xf0fffb, 0.9), 1.8)
        c.fill(ellipse(-r * 0.35, r * 0.4, r * 0.24, r * 0.16, turn: 0.6), Ink(0xffffff))
        return c.image
    }

    static func spit(_ scale: Double) -> CGImage {
        var f = Figure()
        f.form(ellipse(0, 0, 11, 10), Tone(0x4a7a2c, 0xc3e05a), 3)
        f.flat(ellipse(-3, 4, 2.6, 2), Ink(0xf6ffd0))
        return f.image(28, 28, feet: CGPoint(x: 14, y: 14), scale: scale)
    }

    /// A peacock feather pointing up, or a golden one.
    static func feather(_ scale: Double, golden: Bool = false) -> CGImage {
        var f = Figure()
        feather(&f, golden: golden)
        return f.image(48, 112, feet: CGPoint(x: 24, y: 6), scale: scale)
    }

    static func feather(_ f: inout Figure, golden: Bool, at x: Double = 0, _ y: Double = 0, size k: Double = 1, turn: Double = 0) {
        func put(_ d: CGPath) -> CGPath { d.placed(x, y, k, turn: turn) }
        f.line(put(stroke([(0, 0), (0, 70)])), golden ? Ink(0xf6a93b) : Ink(0xe0c25a), 2.6 * k)
        f.form(put(P("M0 -34 C-18 -48 -22 -76 -10 -92 C-4 -101 4 -101 10 -92 C22 -76 18 -48 0 -34 Z")), golden ? Tone(0xe07a1c, 0xffd95e) : Tone(0x0f5a5c, 0x46b87a), 3 * k)
        f.flat(put(ellipse(0, 78, 10, 12)), golden ? Ink(0xfff3b8) : Ink(0xf6b84a))
        f.flat(put(ellipse(0, 77, 7, 8.6)), golden ? Ink(0xffb42e) : Ink(0x2aa8b0))
        f.flat(put(ellipse(0, 75.6, 4, 5)), golden ? Ink(0xfff8dc) : Ink(0x14306e))
    }

    /// Dust, snow or splash: a small torn cloud.
    static func puff(_ i: Int, _ tone: Tone, _ scale: Double) -> CGImage {
        var f = Figure(), dice = Dice(i + 5)
        let p = CGMutablePath()
        for k in 0..<4 { p.addPath(ellipse(cos(Double(k) * 1.6) * 7, sin(Double(k) * 1.6) * 5, 7 + dice.roll() * 4)) }
        f.form(p, tone, 3)
        return f.image(48, 44, feet: CGPoint(x: 24, y: 22), scale: scale)
    }

    static func glow(_ r: Double, _ c: Ink, _ scale: Double) -> CGImage {
        let k = Canvas(r * 2, r * 2, scale: scale, origin: CGPoint(x: r, y: r))
        k.speckle(ellipse(0, 0, r), c) { x, y in pow(max(0, 1 - hypot(x, y) / r), 1.6) * 0.8 }
        return k.image
    }
}
