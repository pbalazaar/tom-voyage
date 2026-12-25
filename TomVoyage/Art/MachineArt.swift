import CoreGraphics
import Foundation

/// What takes Tom along, stands in his way or comes after him.
extension PropArt {
    static func key(_ scale: Double) -> CGImage {
        var f = Figure()
        let paper = Ink(0xfff6dc)
        f.line(ellipse(0, 17, 12), paper, 15)
        f.line(stroke([(0, 5), (0, -25)]), paper, 15)
        f.line(stroke([(0, -23), (11, -23)]), paper, 13)
        f.line(ellipse(0, 17, 12), gold.dark, 9)
        f.line(ellipse(0.8, 17.8, 12), gold.light, 5)
        f.form(rounded(-4, -28, 8, 34, 3), gold, 2.4)
        f.form(rounded(2, -28, 13, 7, 2), gold, 1.6)
        f.form(rounded(2, -17, 9, 6, 2), gold, 1.4)
        f.form(ellipse(0, 5, 6.4, 3.6), red, 1.4)
        return f.image(64, 76, feet: CGPoint(x: 32, y: 38), scale: scale, turn: 0.42)
    }

    /// An iron gate, one tile wide and some tiles high, standing on 0, 0.
    static func gate(_ high: Int, _ scale: Double) -> CGImage {
        var f = Figure()
        let iron = Tone(0x141c40, 0x5c6c9c), top = Double(high) * 64
        for x in [-26.0, -9, 8, 25] {
            f.form(rounded(x - 4, 0, 8, top - 8, 2), iron, 2.4)
            f.form(polygon([(x - 7, top - 12), (x + 7, top - 12), (x, top + 2)]), gold, 1.8)
        }
        for y in stride(from: 18.0, to: top - 16, by: 74) { f.form(rounded(-32, y, 64, 9, 3), iron, 2) }
        let y = min(top - 40, 92.0)
        f.form(rounded(-21, y - 20, 42, 38, 8), gold, 4)
        f.line(P("M-12 0 C-12 -20 12 -20 12 0").placed(0, y + 17), iron.light, 6)
        f.flat(ellipse(0, y + 3, 6), Ink(0x141c40))
        f.flat(polygon([(-3.4, y + 1), (3.4, y + 1), (5, y - 12), (-5, y - 12)]), Ink(0x141c40))
        return f.image(84, top + 14, feet: CGPoint(x: 42, y: 5), scale: scale)
    }

    /// Blocks that take turns: the sun's and the moon's. The one that is away leaves its outline. Left corner on 0, 0.
    static func block(sun: Bool, there: Bool, _ scale: Double) -> CGImage {
        let c = Canvas(72, 72, scale: scale, origin: CGPoint(x: 4, y: 4)), paper = Ink(0xfff6dc)
        let moon = CGPath(ellipseIn: CGRect(x: 17, y: 17, width: 30, height: 30), transform: nil).subtracting(ellipse(39, 36, 12.6))
        if there {
            c.form(rounded(0.5, 0.5, 63, 63, 9), sun ? Tone(0xa8242a, 0xf4683a) : Tone(0x14205a, 0x4468b4), 5, 5)
            c.line(rounded(6, 6, 52, 52, 6), paper.faded(0.75), 2)
            if sun {
                c.fill(Motif.rays(10, 32, 32, from: 13, to: 22, width: 0.42), Ink(0xffd95e))
                c.fill(ellipse(32, 32, 10.5), Ink(0xffd95e))
            } else {
                c.fill(moon, paper)
                for (x, y, k) in [(44.0, 42.0, 0.2), (47, 24, 0.13)] { c.fill(Motif.star.placed(x, y, k), paper) }
            }
        } else {
            let ink = sun ? Ink(0xf4683a) : Ink(0x5c84d8)
            c.fill(rounded(3, 3, 58, 58, 8), ink.faded(0.12))
            c.line(rounded(3, 3, 58, 58, 8).copy(dashingWithPhase: 3, lengths: [9, 9]), paper.faded(0.75), 4.6)
            c.line(rounded(3, 3, 58, 58, 8).copy(dashingWithPhase: 3, lengths: [9, 9]), ink, 2.6)
            if sun { c.line(ellipse(32, 32, 9), ink.faded(0.8), 2.4) } else { c.line(moon.placed(0, 0), ink.faded(0.8), 2.4) }
        }
        return c.image
    }

    static let carriageSize = CGSize(width: 250, height: 390), carriageFoot = CGPoint(x: 125, y: 60)

    /// A carriage that sets off when Tom steps on. 0, 0 is the middle of its upper side. Its pennant says where it goes.
    static func carriage(_ realm: Realm, _ i: Int, _ scale: Double) -> CGImage {
        var f = Figure()
        switch realm {
        case .coral, .mist, .palace:        // a raft
            for (k, x) in [-72.0, -36, 0, 36, 72].enumerated() { f.form(ellipse(x, -15, 21, 15), Tone(0x6e3b28, k % 2 == 0 ? 0xd99a52 : 0xc4824a), 4); f.line(ellipse(x + 1, -15, 10, 7), Ink(0x8f5230), 2) }
            f.form(rounded(-97, -9, 194, 11, 4), Tone(0x7a4638, 0xe2b074), 2.4)
            for x in [-60.0, 48] { f.form(rounded(x, -28, 9, 30, 3), cream, 2) }
        case .ember, .hush:                 // a platform on a cable
            let iron = Tone(0x20183c, 0x6a6a94)
            for x in [-84.0, 84] { f.form(rounded(x - 3, 0, 6, 232, 3), iron, 1.8) }
            f.line(stroke([(-84, 230), (0, 292), (84, 230)]), iron.dark, 7)
            f.line(stroke([(-84, 231), (0, 293), (84, 231)]), iron.light, 3)
            for x in [-17.0, 17] { f.form(ellipse(x, 301, 13), red, 3); f.flat(ellipse(x, 301, 4), Ink(0xfff6dc)) }
            for k in 0..<6 { f.form(rounded(-97 + Double(k) * 32.4, -15, 31, 15, 3), Tone(0x5c3340, k % 2 == 0 ? 0xc98552 : 0xb9754a), 2.4) }
            f.form(rounded(-100, -24, 200, 11, 4), realm == .hush ? Tone(0x17264a, 0x4a6696) : Tone(0x6a2438, 0xc0503c), 2.6)
        case .sol:                          // a carpet of the better sort
            let t = Double(i) / 4 * 2 * .pi
            func y(_ x: Double) -> Double { sin(t + x * 0.045) * 3.4 }
            let xs = Array(stride(from: -100.0, through: 100, by: 8))
            f.form(polygon(xs.map { ($0, y($0)) } + xs.reversed().map { ($0, y($0) - 16) }), Tone(0x0c3a5c, 0x2a8fa0), 3)
            f.line(stroke(xs.map { ($0, y($0) - 4) }), Ink(0xffd25e), 3.4)
            for x in stride(from: -80.0, through: 80, by: 32) { f.flat(polygon([(x, y(x) - 5), (x + 8, y(x) - 10), (x, y(x) - 15), (x - 8, y(x) - 10)]), Ink(0xfff0b8)) }
            for x in [-98.0, 98] { for q in [-4.0, 0, 4] { f.line(stroke([(x + q, y(x) - 12), (x + q * 1.8, y(x) - 30)]), Ink(0xffd25e), 2.8) } }
        }
        let wave = sin(Double(i) / 4 * 2 * .pi) * 3
        f.form(rounded(-90, 0, 5, 66, 2), wood, 1.6)
        f.form(polygon([(-86, 64), (-44, 54 + wave), (-86, 38)]), red, 3)
        f.flat(polygon([(-80, 56), (-66, 52 + wave * 0.6), (-80, 46)]), Ink(0xfff6dc))
        return f.image(carriageSize.width, carriageSize.height, feet: carriageFoot, scale: scale)
    }

    /// The colours of a big wheel: a funfair, a mill, a sundial.
    private static func paintwork(_ realm: Realm) -> (rim: Tone, spoke: Tone, lamp: Ink) {
        switch realm {
        case .coral: (red, cream, Ink(0xffe9a0))
        case .sol, .palace: (gold, Tone(0x8f4a2c, 0xe0a050), Ink(0xfff6dc))
        default: (Tone(0x4a2c38, 0xa8704a), wood, Ink(0xd3e08a))
        }
    }

    /// The turning part of a big wheel, without its seats. The hub is in the middle.
    static func wheel(_ realm: Realm, _ scale: Double) -> CGImage {
        var f = Figure()
        let r = Lift.radius * 64, p = paintwork(realm)
        for k in 0..<8 {
            let a = Double(k) / 8 * 2 * .pi, x = cos(a), y = sin(a)
            f.form(limb([(x * 16, y * 16), (x * r * 0.5, y * r * 0.5), (x * (r - 4), y * (r - 4))], k % 2 == 0 ? [7, 6, 5.4] : [4.6, 4, 3.6]), p.spoke, 2)
        }
        for (q, w) in [(r - 4, 13.0), (r * 0.56, 8.0)] {
            f.line(ellipse(0, 0, q), p.rim.dark, w)
            f.line(ellipse(1.4, 1.4, q), p.rim.light, w * 0.55)
        }
        for k in 0..<24 where k % 6 != 0 {
            let a = Double(k) / 24 * 2 * .pi
            f.form(ellipse(cos(a) * (r - 4), sin(a) * (r - 4), 7.4), Tone(dark: p.rim.dark, light: p.lamp), 1.6)
        }
        f.form(ellipse(0, 0, 30), p.rim, 6)
        f.flat(Motif.star.placed(0, 0, 0.86), Ink(0xfff6dc))
        let side = r * 2 + 40
        return f.image(side, side, feet: CGPoint(x: side / 2, y: side / 2), scale: scale)
    }

    /// Its two legs. The hub is at 0, 0.
    static func stand(_ realm: Realm, _ scale: Double) -> CGImage {
        var f = Figure()
        let t = paintwork(realm).spoke
        for side in [-1.0, 1] { f.form(limb([(0, 0), (side * 74, -230), (side * 142, -440)], [11, 12, 14]), Tone(dark: t.dark, light: t.dark.mixed(t.light, 0.62)), 4) }
        f.form(rounded(-66, -214, 132, 12, 4), Tone(dark: t.dark, light: t.dark.mixed(t.light, 0.62)), 3)
        return f.image(330, 470, feet: CGPoint(x: 165, y: 452), scale: scale)
    }

    /// One seat of it, three tiles wide, hanging from the rim. 0, 0 is the middle of its upper side.
    static func seat(_ realm: Realm, _ scale: Double) -> CGImage {
        var f = Figure()
        let p = paintwork(realm)
        f.form(P("M-96 0 L96 0 L88 20 C60 30 -60 30 -88 20 Z"), Tone(dark: p.rim.dark, light: p.rim.light), 5)
        f.form(rounded(-98, -11, 196, 13, 5), p.spoke, 3)
        for x in stride(from: -66.0, through: 66, by: 33) { f.flat(ellipse(x, -17, 4), p.lamp) }
        f.form(ellipse(0, -4, 11), Tone(0x20183c, 0x6a6a94), 2.6)
        return f.image(216, 60, feet: CGPoint(x: 108, y: 42), scale: scale)
    }

    static let bankSize = CGSize(width: 620, height: 980)

    /// The front of an avalanche or a sandstorm. It ends on the right, where Tom is.
    static func bank(_ tone: Tone, _ layer: Int, _ scale: Double) -> CGImage {
        let c = Canvas(bankSize.width, bankSize.height, scale: scale)
        var dice = Dice(layer * 7 + 3)
        let p = CGMutablePath(), edge = 330.0 + Double(layer) * 70
        p.addRect(CGRect(x: -60, y: -60, width: edge + 40, height: 1100))
        var y = -30.0
        while y < 1000 {
            let r = 54 + dice.roll() * 58, out = sin(y / 980 * .pi) * 60 + (y < 200 ? 70 : 0)
            p.addPath(ellipse(edge - 40 + out + dice.roll(-26, 26), y, r * 1.15, r))
            y += r * 0.72
        }
        let shape = p.normalized()
        c.form(shape, tone, 20, 22)
        c.inside(shape) {
            for _ in 0..<15 {
                let x = dice.roll(20, edge), y = dice.roll(0, 960), r = 34 + dice.roll() * 60
                c.speckle(P("M-1 .2 C-1 -.7 -.3 -1 .1 -.9 C.8 -.8 1 -.2 1 .2 C.6 -.3 -.4 -.4 -1 .2 Z").placed(x, y, r), tone.dark, 0.5)
            }
            c.shade(shape, tone.dark, from: CGPoint(x: 270, y: 0), to: CGPoint(x: 30, y: 0), peak: 1)
        }
        return c.image
    }
}
