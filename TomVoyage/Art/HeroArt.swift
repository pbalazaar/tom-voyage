import CoreGraphics
import Foundation

/// Tom Voyage: a black tuxedo cat in a straw boater. Every pose is drawn from the same handful of joints.
enum HeroArt {
    /// The picture is this large, with Tom's feet at `feet`.
    static let size = CGSize(width: 150, height: 150), feet = CGPoint(x: 75, y: 26)
    /// Where the loose end of the scarf is tied, from his feet.
    static let knot = CGPoint(x: -8, y: 47)

    enum Look { case open, shut, wide, happy }

    struct Pose {
        var hip = CGPoint(x: 0, y: 24)
        var lean = 0.0                                  // of the body, forwards
        var nod = 0.0                                   // of the head, forwards
        var head = CGPoint(x: 3, y: 41)                 // from the hip, before leaning
        var feet = [CGPoint(x: -6, y: 0), CGPoint(x: 6, y: 0)]      // back, front
        var toes = [0.0, 0.0]
        var hands = [CGPoint(x: -13, y: 27), CGPoint(x: 13, y: 28)]
        var tail = [(-10.0, 25.0), (-24, 20), (-34, 30), (-33, 46), (-26, 54)]
        var look = Look.open
        var squash = 1.0
        var ears = 0.0                                  // laid back
        var arm = 12.5                                  // half its length
    }

    static let fur = Tone(0x141a36, 0x3d4878), white = Tone(0xb9c3cf, 0xfffaec), red = Tone(0x9f2029, 0xec4a2f)
    static let straw = Tone(0xc98a3c, 0xffe19a), pink = Ink(0xe0736a), ink = Ink(0x10152e), eye = Ink(0xffdc5e)

    // MARK: Poses

    static func pose(_ name: String, _ i: Int) -> Pose {
        var p = Pose()
        func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
        switch name {
        case "idle":
            let t = Double(i) / 6 * 2 * .pi, breath = sin(t)
            p.hip.y += breath * 0.6
            p.head.y += breath * 0.9
            p.hands[0].y += breath * 0.8; p.hands[1].y += breath * 0.8
            p.tail = [(-10, 25), (-23, 19), (-33, 28 + breath * 2), (-32 + breath * 3, 44), (-24 + breath * 6, 53)]
            if i == 3 { p.look = .shut }
        case "run":
            let t = Double(i) / 8
            for leg in 0...1 {
                var u = (t + Double(leg) * 0.5).truncatingRemainder(dividingBy: 1)
                if u < 0.45 {
                    u /= 0.45
                    p.feet[leg] = at(20 - 42 * u, 0.5)
                    p.toes[leg] = u < 0.2 ? 0.35 : u > 0.75 ? -0.7 : 0
                } else {
                    u = (u - 0.45) / 0.55
                    p.feet[leg] = at(-22 + 42 * u, 17 * sin(.pi * pow(u, 0.75)) + 1)
                    p.toes[leg] = -1.1 + 1.45 * u
                }
                let swing = cos((t + Double(leg) * 0.5) * 2 * .pi)
                p.hands[leg] = at(4 - 19 * swing, 36 + 7 * abs(swing) - (swing > 0 ? 6 : 0))
            }
            p.lean = 0.24
            p.nod = -0.1
            p.hip.y += 2.6 * abs(sin(t * 2 * .pi + 0.6)) - 1
            let s = sin(t * 2 * .pi)
            p.tail = [(-12, 26), (-28, 28 + 3 * s), (-42, 25 - 5 * s), (-53, 31 - 6 * s), (-60, 40 + 5 * s)]
        case "skid":
            p.lean = -0.3; p.nod = 0.2
            p.hip = at(-5, 20)
            p.feet = [at(10, 0), at(21, 1)]; p.toes = [0.2, 0.45]
            p.hands = [at(-20, 42), at(18, 40)]
            p.tail = [(-14, 20), (-28, 14), (-40, 18), (-47, 30), (-42, 42)]
            p.look = .wide
        case "jump":
            p.lean = 0.12; p.nod = -0.18
            p.hip.y = 26
            p.feet = [at(-15, 8 - Double(i) * 3), at(9, 14 + Double(i) * 2)]; p.toes = [-0.9, -0.25]
            p.hands = [at(-17, 34), at(17, 57)]
            p.tail = [(-10, 24), (-20, 14), (-27, 2), (-37, -5), (-47, -3)]
        case "fall":
            p.lean = 0.05; p.nod = 0.18
            p.hip.y = 27
            p.feet = [at(-12, 11 + Double(i) * 2), at(12, 6 - Double(i) * 2)]; p.toes = [-0.5, -0.15]
            p.hands = [at(-21, 53 + Double(i) * 3), at(22, 50 + Double(i) * 3)]
            p.tail = [(-10, 28), (-19, 40), (-26, 54 + Double(i) * 2), (-36, 63), (-46, 62)]
            p.look = .wide
        case "tuck":
            p.hip = at(-2, 28); p.lean = 0.75; p.nod = 0.35
            p.feet = [at(7, 15), at(13, 19)]; p.toes = [0.5, 0.6]
            p.hands = [at(12, 26), at(17, 30)]
            p.tail = [(-9, 25), (-15, 12), (-5, 3), (10, 5), (18, 11)]
        case "land":
            p.squash = 0.86
            p.hip.y = 17
            p.feet = [at(-11, 0), at(11, 0)]
            p.hands = [at(-18, 24), at(19, 24)]
            p.tail = [(-10, 18), (-25, 17), (-38, 24), (-41, 38), (-34, 47)]
        case "climb":
            let s = i == 0 ? 1.0 : -1.0
            p.hip = at(0, 25)
            p.feet = [at(-6, 6 + 6 * s), at(6, 6 - 6 * s)]
            p.hands = [at(-9, 62 - 9 * s), at(13, 62 + 9 * s)]; p.arm = 17
            p.nod = -0.22
            p.tail = [(-8, 24), (-14, 12), (-15 - 3 * s, -2), (-21, -13), (-30, -14)]
        case "rope":
            let s = Double(i) - 1
            p.hip = at(-11 - 3 * s, 23); p.lean = 0.05 + 0.1 * s; p.head.x = 0; p.arm = 20
            p.feet = [at(-20 - 8 * s, 3 + 3 * abs(s)), at(-1 - 9 * s, 1 + 4 * abs(s))]; p.toes = [-0.5, -0.4]
            p.hands = [at(1, 81), at(1.5, 71)]
            p.nod = -0.1
            p.tail = [(-19, 22), (-27 - 3 * s, 10), (-28 - 8 * s, -4), (-35 - 10 * s, -13), (-45 - 10 * s, -13)]
        case "swim":
            let t = Double(i) / 4 * 2 * .pi
            p.hip = at(-9, 27); p.lean = 1.12; p.nod = -0.85
            p.feet = [at(-33, 27 + 7 * sin(t)), at(-32, 22 - 7 * sin(t))]; p.toes = [-1.2, -1.2]
            p.hands = [at(12 + 14 * cos(t), 26 - 13 * sin(t)), at(16 + 14 * cos(t + 0.5), 28 - 13 * sin(t + 0.5))]
            p.tail = [(-18, 32), (-30, 38 + 3 * cos(t)), (-43, 36 - 4 * cos(t)), (-54, 42 + 4 * cos(t)), (-62, 50)]
        case "hurt":
            p.lean = -0.35; p.nod = -0.2
            p.hip = at(-2, 26)
            p.feet = [at(3, 9), at(19, 14)]; p.toes = [0.3, 0.7]
            p.hands = [at(-20, 52), at(20, 55)]
            p.tail = [(-10, 26), (-17, 38), (-29, 38), (-31, 52), (-43, 54)]
            p.look = .shut; p.ears = 0.5
        case "cheer":
            let up = Double(i)
            p.hip.y = 24 + up * 3
            p.feet = [at(-8, up * 2), at(8, up * 2)]
            p.hands = [at(-24, 68 + up * 4), at(29, 70 + up * 4)]; p.arm = 15
            p.nod = -0.1
            p.tail = [(-10, 25), (-24, 24), (-33, 36), (-28, 50), (-36, 60)]
            p.look = .happy
        default: break
        }
        return p
    }

    static let frames: [(String, Int)] = [("idle", 6), ("run", 8), ("skid", 1), ("jump", 2), ("fall", 2), ("tuck", 1), ("land", 1),
                                          ("climb", 2), ("rope", 3), ("swim", 4), ("hurt", 1), ("cheer", 2)]

    // MARK: Drawing

    /// Two joints between a and b, bending to one side.
    private static func bend(_ a: CGPoint, _ b: CGPoint, _ l: Double, _ side: Double) -> [(Double, Double)] {
        var dx = b.x - a.x, dy = b.y - a.y
        let d = max(hypot(dx, dy), 0.01), reach = min(d, l * 1.98)
        dx *= reach / d; dy *= reach / d
        let h = (max(0, l * l - reach * reach / 4)).squareRoot() * side
        let k = (a.x + dx / 2 - dy / reach * h, a.y + dy / 2 + dx / reach * h)
        return [(a.x, a.y), (Double(k.0), Double(k.1)), (a.x + dx, a.y + dy)]
    }

    private static func figure(_ p: Pose, loose: Bool) -> Figure {
        var out = Figure()
        let c = cos(-p.lean), s = sin(-p.lean)
        func body(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: p.hip.x + x * c - y * s, y: p.hip.y + x * s + y * c) }
        func leg(_ i: Int) {
            let hip = body(i == 0 ? -4 : 4, -1), j = bend(hip, CGPoint(x: p.feet[i].x, y: p.feet[i].y + 4), 12.5, 1)
            out.form(limb(j, [6.6, 5.4, 4.2]), fur, 2.2)
            let foot = P("M-5 -4.6 C-1 -6 5 -5 9 -2.6 C12.4 -1 12.6 3.4 9.6 4.2 L-4 4.4 C-7.4 3.6 -7.6 -3 -5 -4.6 Z")
            out.form(foot.placed(j[2].0, j[2].1, 1, turn: p.toes[i]), white, 1.6)
        }
        func arm(_ i: Int) {
            let j = bend(body(i == 0 ? -6 : 5, 22), p.hands[i], p.arm, -1)
            out.form(limb(j, [5, 4.3, 3.8]), fur, 1.8)
            out.form(ellipse(j[2].0, j[2].1, 5, 4.7), white, 1.6)
        }

        out.form(limb(p.tail, [3.8, 4.6, 5, 4.8, 3.2]), fur, 2.2)
        let n = p.tail.count - 1
        let half = ((p.tail[n - 1].0 + p.tail[n].0) / 2, (p.tail[n - 1].1 + p.tail[n].1) / 2)
        out.form(limb([half, p.tail[n]], [4.6, 3.3]), white, 1.6)
        arm(0)
        leg(0)
        if loose { out.form(limb([(-8, 48), (-20, 50), (-31, 45), (-42, 48)], [4.4, 5.4, 5, 3.6]).moved(p.hip.x, p.hip.y - 24), red, 2.4) }

        let torso = P("M-11 2 C-14.4 -8 -12 -21 -8 -27 C-3 -31 6 -31 10 -27 C14 -18 14.4 -6 10.4 3 C4 7.4 -6 7.4 -11 2 Z")
        let bib = P("M2.6 -30 L10 -27 C13.6 -18 14 -7 11 1.4 C6 1 1.6 -15 2.6 -30 Z")
        out.form(torso.placed(p.hip.x, p.hip.y, 1, turn: -p.lean), fur, 3)
        out.form(bib.placed(p.hip.x, p.hip.y, 1, turn: -p.lean), white, 1.6)
        leg(1)

        // The head turns on its own.
        let at = body(p.head.x, p.head.y), tilt = -p.lean * 0.5 - p.nod
        func head(_ d: CGPath) -> CGPath { d.placed(at.x, at.y, 1, turn: tilt) }
        let back = p.ears
        out.form(head(P("M5 -12 L15 -31 L21 -8 Z").placed(0, 0, 1, turn: back)), fur, 1.8)
        out.form(head(P("M-14 5 L-25 10 L-17 12 L-22 18.6 L-7 16 Z")), fur, 1.6)
        out.form(head(P("M-20 -1 C-22 11 -14 18 1 18 C12 18 20 12.6 21 3.6 C22 -6 15 -16 1 -16 C-11 -16 -19 -11 -20 -1 Z")), fur, 3.4)
        out.form(head(P("M4 5 C9 .4 17 .2 21 3.4 C23 8 20 13.4 13.6 15.6 C6 18.4 -3 17 -4 12 C-4 8 0 7 4 5 Z")), white, 1.8)
        switch p.look {
        case .open, .wide:
            let big = p.look == .wide ? 1.14 : 1.0
            out.flat(head(ellipse(5.6, 3.4, 5.4 * big, 6.8 * big, turn: -0.08)), ink)
            out.flat(head(ellipse(5.8, 3.4, 4.6 * big, 6 * big, turn: -0.08)), eye)
            out.flat(head(ellipse(7.2, 3.2, p.look == .wide ? 1.4 : 2, 4.6 * big)), ink)
            out.flat(head(ellipse(6.2, 5.4, 0.9, 1.3)), Ink(0xffffff))
            out.flat(head(ellipse(16.4, 3.6, 3.2 * big, 5.8 * big, turn: -0.06)), ink)
            out.flat(head(ellipse(16.6, 3.6, 2.6 * big, 5 * big, turn: -0.06)), eye)
            out.flat(head(ellipse(17.6, 3.4, p.look == .wide ? 0.9 : 1.3, 3.8 * big)), ink)
        case .shut:
            out.line(head(P("M0 -2 Q5.6 -6 11 -2")), eye, 2)
            out.line(head(P("M14 -2.4 Q17 -5.4 20 -2.4")), eye, 1.8)
        case .happy:
            out.line(head(P("M0 -1.4 Q5.6 -9 11 -1.4")), eye, 2.2)
            out.line(head(P("M14 -1.8 Q17 -8.4 20 -1.8")), eye, 2)
        }
        out.flat(head(P("M18.6 3.2 C20.4 1.8 23.6 2 24.2 4 C23.4 6.4 20.4 6.8 18.6 3.2 Z")), pink)
        out.line(head(P(p.look == .happy ? "M20.6 7 C19 13 12 13 10 9" : "M20.8 6.6 C19.4 10.4 14 11 11.4 9")), ink, 1.3)
        for (a, b) in [("M15 9.4 L30 7.4", 1.0), ("M14.6 11.4 L29.4 12.4", 1)] { out.line(head(P(a)), Ink(0xfffaec), b) }

        // Boater, a little too jaunty.
        func hat(_ d: String) -> CGPath { head(P(d).placed(2.4, 14.4, 1, turn: -0.1)) }
        out.form(hat("M-27 1 C-22 -5.4 21 -5.8 27 .4 C22 6.6 -21 6.8 -27 1 Z"), straw, 1.8)
        out.form(hat("M-14.6 0 L-14 -13.4 C-7 -16.4 8 -16.4 14.6 -13.4 L15.2 0 C7 3 -7 3 -14.6 0 Z"), straw, 2.6)
        out.form(hat("M-14.9 0 L-14.5 -7 C-6 -4.4 7 -4.4 14.9 -7 L15.2 0 C7 3 -7 3 -14.9 0 Z"), red, 2.2)
        out.form(head(P("M-17 -8 L-18 -31 L-3.4 -14.6 Z").placed(0, 0, 1, turn: back)), fur, 2)
        out.flat(head(P("M-14.6 -13 L-15.4 -24.6 L-7.6 -15.8 Z").placed(0, 0, 1, turn: back)), pink)

        let wrap = P("M-10.4 -29 C-3 -25 8 -25 13.4 -29 C16 -26 15 -21.4 11.6 -19.6 C4 -16.8 -5 -17.4 -11 -21 C-13.4 -24 -12.6 -27.6 -10.4 -29 Z")
        out.form(wrap.placed(p.hip.x, p.hip.y, 1, turn: -p.lean), red, 2.2)
        arm(1)
        return out
    }

    static func paint(_ name: String, _ i: Int, on c: Canvas, at x: Double, _ y: Double, size: Double) {
        figure(pose(name, i), loose: true).paint(on: c, at: x, y, size: size)
    }

    /// `loose` draws the end of the scarf too. In the game it is a ribbon that follows him instead.
    static func paint(_ name: String, _ i: Int, facing: Double, scale: Double, loose: Bool = false) -> CGImage {
        let p = pose(name, i)
        return figure(p, loose: loose).image(size.width, size.height, feet: feet, scale: scale, facing: facing, squash: p.squash)
    }
}
