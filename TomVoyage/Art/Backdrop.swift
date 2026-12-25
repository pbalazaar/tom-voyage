import CoreGraphics
import Foundation

/// The landscape behind a level: a still sky, and strips of land that slide past at their own speeds.
struct Backdrop {
    struct Strip {
        var image: CGImage
        var size: CGSize
        /// How much of the camera's movement it follows: 0 stands still, 1 moves with the level.
        var depth: Double
        /// Where its lower edge sits, from the horizon.
        var low: Double
        /// What lies below the picture.
        var under: Ink
    }

    static let wide = 1920.0

    // MARK: Sky

    static func sky(_ realm: Realm, _ mood: Mood, _ width: Double, _ height: Double, horizon: Double, scale: Double, rays: Bool = true) -> CGImage {
        let s = Scheme.of(realm, mood), c = Canvas(width, height, scale: scale)
        c.fill(c.bounds, s.sky[s.sky.count - 1])
        c.bands(s.sky, in: CGRect(x: 0, y: horizon, width: width, height: height - horizon))
        let x = width * 0.7, y = horizon + (height - horizon) * 0.55
        var dice = Dice(realm.rawValue * 7 + 3)

        if mood == .night {
            for _ in 0..<150 {
                let q = (dice.roll(0, width), horizon + (height - horizon) * (0.3 + 0.7 * dice.roll())), r = 0.8 + pow(dice.roll(), 5) * 2.4
                c.fill(ellipse(q.0, q.1, r), Ink(0xfffbe2, 0.9))
            }
            // Northern lights
            if realm == .hush { for (k, ink) in [Ink(0x3fb0a0), Ink(0x7fd6b0), Ink(0x4f8fd0)].enumerated() {
                let p = CGMutablePath(), base = horizon + 190 + Double(k) * 52
                p.move(to: CGPoint(x: 0, y: base))
                for i in 0...60 { let u = Double(i) / 60; p.addLine(to: CGPoint(x: u * width, y: base + sin(u * 7 + Double(k)) * 34 + sin(u * 17 + Double(k) * 2) * 9)) }
                for i in (0...60).reversed() { let u = Double(i) / 60; p.addLine(to: CGPoint(x: u * width, y: base + 150 + sin(u * 6 + Double(k) * 1.4) * 40)) }
                p.closeSubpath()
                c.speckle(p, ink) { _, y in 0.42 * pow(max(0, 1 - (y - base + 20) / 180), 1.5) }
            } }
            let moon = (width * 0.74, horizon + (height - horizon) * 0.66)
            c.speckle(ellipse(moon.0, moon.1, 150), s.halo) { x, y in 0.34 * max(0, 1 - hypot(x - moon.0, y - moon.1) / 150) }
            c.form(ellipse(moon.0, moon.1, 66), s.sun, 12, 9)
            for (dx, dy, r) in [(-14.0, 18.0, 13.0), (20, -14, 17), (10, 28, 8), (-24, -18, 8)] { c.speckle(ellipse(moon.0 + dx, moon.1 + dy, r), s.sun.dark, 0.5) }
        } else if mood != .cave {
            let r = realm == .sol ? 176.0 : realm == .hush || realm == .mist ? 104 : 150
            if rays {
                let sky = CGPath(rect: CGRect(x: 0, y: horizon - 40, width: width, height: height), transform: nil)
                c.inside(sky) { c.speckle(Motif.rays(30, x, y, from: r * 0.6, to: width * 1.3), Ink(0xfdf0cf), realm == .sol ? 0.34 : 0.22) }
            }
            c.speckle(ellipse(x, y, r * 1.3), s.halo, 0.34)
            c.speckle(ellipse(x, y, r * 1.14), s.halo, 0.6)
            c.fill(ellipse(x, y, r), s.sun.light)
            c.shade(ellipse(x, y, r), s.sun.dark, from: CGPoint(x: 0, y: y + r * 0.25), to: CGPoint(x: 0, y: y - r * 1.25))
            for _ in 0..<(realm == .mist ? 0 : 5) {
                let k = 0.45 + dice.roll() * 0.7
                c.form(cloud(&dice).placed(dice.roll(0, width), horizon + (height - horizon) * (0.45 + 0.5 * dice.roll()), k),
                       Tone(dark: s.sky[2].mixed(s.sky[4], 0.45), light: s.sky[5].mixed(Ink(0xffffff), 0.35)), 6 * k, 8 * k)
            }
        } else {
            // Under the ground light falls in from one side, or rises from below.
            let from = realm == .ember ? (width * 0.5, -120.0) : (width * 0.78, height + 60)
            for k in 0..<7 {
                let a = (realm == .ember ? .pi * 0.5 : -.pi * 0.62) + (Double(k) - 3) * 0.17
                let p = polygon([from, (from.0 + cos(a) * 1600, from.1 + sin(a) * 1600), (from.0 + cos(a + 0.085) * 1600, from.1 + sin(a + 0.085) * 1600)])
                c.speckle(p, s.halo) { x, y in 0.26 * max(0, 1 - hypot(x - from.0, y - from.1) / 1000) }
            }
        }
        return c.image
    }

    private static func cloud(_ dice: inout Dice) -> CGPath {
        let p = CGMutablePath()
        p.addPath(rounded(-120, -8, 240, 18, 9))
        var x = -90.0
        while x < 84 {
            let r = 16 + dice.roll() * 24 * (1 - abs(x) / 130)
            p.addPath(ellipse(x, r * 0.35, r * 1.15, r))
            x += 18 + dice.roll() * 14
        }
        let clip = CGPath(rect: CGRect(x: -140, y: -8, width: 280, height: 90), transform: nil)
        return p.normalized().intersection(clip)
    }

    // MARK: Strips

    /// Paints something at every place where it shows, so that the strip's ends meet.
    private struct Roll {
        let c: Canvas
        func each(_ x: Double, _ reach: Double, _ paint: (Double) -> Void) {
            for turn in [-wide, 0, wide] where x + turn + reach > 0 && x + turn - reach < wide { paint(x + turn) }
        }
    }

    /// A line of hills: whole waves only, so it closes on itself.
    private static func hills(_ base: Double, _ waves: [(Int, Double, Double)], floor: Double) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -64, y: floor))           // well past both ends, where the shaded edge must not show
        for x in stride(from: -64.0, through: wide + 64, by: 8) {
            let u = x / wide * 2 * .pi
            p.addLine(to: CGPoint(x: x, y: waves.reduce(base) { $0 + sin(u * Double($1.0) + $1.2) * $1.1 }))
        }
        p.addLine(to: CGPoint(x: wide + 64, y: floor))
        p.closeSubpath()
        return p
    }

    private static func height(_ x: Double, _ base: Double, _ waves: [(Int, Double, Double)]) -> Double {
        waves.reduce(base) { $0 + sin(x / wide * 2 * .pi * Double($1.0) + $1.2) * $1.1 }
    }

    private static func strip(_ height: Double, low: Double, depth: Double, under: Ink, scale: Double, _ paint: (Canvas, Roll) -> Void) -> Strip {
        let c = Canvas(wide, height, scale: scale, origin: CGPoint(x: 0, y: -low))
        paint(c, Roll(c: c))
        return Strip(image: c.image, size: CGSize(width: wide, height: height), depth: depth, low: low, under: under)
    }

    static func strips(_ realm: Realm, _ mood: Mood, scale: Double) -> [Strip] {
        let s = Scheme.of(realm, mood)
        if mood == .cave { return cave(realm, s, scale) }
        switch realm {
        case .coral: return coral(s, mood, scale)
        case .ember: return ember(s, scale)
        case .mist: return mist(s, scale)
        case .hush: return hush(s, mood, scale)
        case .sol: return sol(s, scale)
        case .palace: return palace(s, scale)
        }
    }

    private static func coral(_ s: Scheme, _ mood: Mood, _ scale: Double) -> [Strip] {
        var dice = Dice(21)
        let sea = strip(420, low: -330, depth: 0.04, under: s.water[3], scale: scale) { c, roll in
            for (x, w, h) in [(260.0, 210.0, 62.0), (1130, 250, 84), (1560, 130, 40), (690, 120, 34)] {
                roll.each(x, w) { x in
                    let p = P("M-1 0 C-.8 -.5 -.55 -.86 -.3 -.8 C-.1 -1.1 .2 -1 .34 -.74 C.6 -.8 .84 -.36 1 0 Z")
                    var t = CGAffineTransform(translationX: x, y: 0).scaledBy(x: w, y: h)
                    c.form(p.copy(using: &t)!, Tone(dark: s.far[2], light: s.far[0]), 10, 8)
                }
            }
            c.bands(s.water, in: CGRect(x: 0, y: -330, width: wide, height: 330))
            for _ in 0..<150 {
                let t = dice.roll(), y = -4 - t * t * 300, w = (16 + dice.roll() * 80) * (0.35 + t), x = dice.roll(0, wide)
                roll.each(x, w) { c.fill(ellipse($0, y, w / 2, 1 + t * 1.8), s.water[0].mixed(Ink(0xffffff), 0.12)) }
            }
        }
        let town = strip(330, low: -150, depth: 0.12, under: s.water[3], scale: scale) { c, roll in
            // A white village on a headland, then a lighthouse rock.
            func land(_ x: Double, _ w: Double, _ h: Double) {
                roll.each(x, w + 40) { x in
                    var t = CGAffineTransform(translationX: x, y: -74).scaledBy(x: w, y: h)
                    let p = P("M-1.06 0 L-1 -.24 C-.86 -.3 -.8 -.56 -.62 -.62 C-.4 -.72 -.36 -.96 -.08 -1 C.2 -1.02 .3 -.8 .46 -.74 C.66 -.68 .74 -.4 .9 -.34 L1.04 0 Z").copy(using: &t)!
                    c.form(p, Tone(dark: s.far[2].mixed(s.rock.dark, 0.25), light: s.far[1].mixed(s.leaf.light, 0.35)), 16, 12)
                }
            }
            land(420, 330, 150)
            land(1420, 210, 96)
            for (k, x) in stride(from: 210.0, through: 640, by: 46).enumerated() {
                let y = -30 + 62 * sin((x - 170) / 500 * .pi) + Double(k % 3) * 9, w = 34.0 + Double(k * 7 % 16), h = 26.0 + Double(k * 5 % 22)
                roll.each(x, 60) { x in
                    c.form(CGPath(rect: CGRect(x: x, y: y, width: w, height: h), transform: nil), Tone(dark: s.sky[3], light: s.sky[5].mixed(Ink(0xffffff), 0.5)), 5, 3)
                    if k % 3 == 1 { c.form(ellipse(x + w / 2, y + h, w * 0.42, w * 0.36), Tone(dark: s.far[2], light: s.far[1].mixed(Ink(0x2f8fd6), 0.35)), 4, 3) }
                    else { c.form(polygon([(x - 3, y + h), (x + w + 3, y + h), (x + w / 2, y + h + 13)]), Tone(0xa8442f, 0xe0764a), 3, 2) }
                    for q in 0..<2 { c.fill(CGRect(x: x + 7 + Double(q) * 13, y: y + 8, width: 5, height: 9), mood == .day ? s.far[2] : Ink(0xffd98a)) }
                }
            }
            roll.each(1440, 80) { x in
                c.form(polygon([(x - 17, 16), (x + 17, 16), (x + 11, 120), (x - 11, 120)]), Tone(dark: s.sky[3], light: Ink(0xfff8e6)), 6, 0)
                for y in [36.0, 74] { c.form(polygon([(x - 16 + (y - 16) * 0.058, y), (x + 16 - (y - 16) * 0.058, y), (x + 15 - (y - 16) * 0.058, y + 18), (x - 15 + (y - 16) * 0.058, y + 18)]), s.accent, 6, 0) }
                c.form(rounded(x - 14, 118, 28, 5, 2), s.accent, 2, 1)
                c.fill(CGRect(x: x - 7, y: 123, width: 14, height: 14), Ink(0xffe9a0))
                c.form(polygon([(x - 11, 137), (x + 11, 137), (x, 152)]), s.accent, 3, 2)
            }
            for x in [90.0, 760, 1240, 1650] { roll.each(x, 130) { palm(c, $0, -86, 0.72 + (x / 90).truncatingRemainder(dividingBy: 0.3), s, seed: Int(x)) } }
        }
        let shore = strip(540, low: -330, depth: 0.3, under: s.frame.mixed(s.water[3], 0.35), scale: scale) { c, roll in
            let tone = Tone(dark: s.frame, light: s.frame.mixed(s.leaf.light, 0.42))
            for (x, k) in [(150.0, 1.16), (1010, 1.3), (1690, 1.0)] {
                roll.each(x, 260) { x in
                    palm(c, x - 40, -190, k, s, seed: Int(k * 100), deep: true)
                    palm(c, x + 50, -196, k * 0.8, s, seed: Int(k * 170), deep: true)
                    c.form(P("M-190 0 C-150 -56 -90 -70 -40 -62 C0 -92 70 -84 110 -54 C150 -48 180 -26 200 0 Z").placed(x, -230), tone, 12, 10)
                }
            }
            c.form(hills(-222, [(3, 14, 0.4), (7, 6, 1.9)], floor: -340), tone, 10, 9)
        }
        return [sea, town, shore]
    }

    /// A whole palm, foot at x, y.
    static func palm(_ c: Canvas, _ x: Double, _ y: Double, _ k: Double, _ s: Scheme, seed: Int, deep: Bool = false) {
        var dice = Dice(seed)
        let h = 210 * k, lean = (dice.roll() - 0.4) * 70 * k
        let leaf = deep ? Tone(dark: s.frame, light: s.frame.mixed(s.leaf.light, 0.55)) : s.leaf
        let bark = deep ? Tone(dark: s.frame, light: s.frame.mixed(s.rock.light, 0.4)) : Tone(dark: s.leaf.dark, light: s.rock.light.mixed(s.rock.dark, 0.4))
        c.form(limb([(x, y), (x + lean * 0.25, y + h * 0.35), (x + lean * 0.62, y + h * 0.7), (x + lean, y + h)], [9 * k, 6.6 * k, 5.4 * k, 5 * k]), bark, 4 * k, 1)
        for a in [3.3, 2.98, 2.6, 2.16, 1.0, 0.52, 0.14, -0.16] {
            let l = h * (0.5 + 0.12 * dice.roll())
            c.form(Motif.frond(a, l, droop: l * (0.34 + 0.26 * abs(cos(a))), leaf: l * 0.2).placed(x + lean, y + h), leaf, 3.4 * k, 6 * k)
        }
    }

    private static func ember(_ s: Scheme, _ scale: Double) -> [Strip] {
        func mesa(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ t: Tone, _ seed: Int, line: Ink) {
            var dice = Dice(seed)
            var left: [(Double, Double)] = [], right: [(Double, Double)] = []
            for i in 0...6 {
                let u = Double(i) / 6, half = w * (1 - 0.34 * u) + (i == 0 ? w * 0.3 : 0)
                left.append((x - half + dice.roll(-6, 6), y + h * u))
                right.append((x + half + dice.roll(-6, 6), y + h * u))
            }
            let p = polygon(left + right.reversed())
            c.form(p, t, w * 0.16, 4)
            c.inside(p) { for u in [0.3, 0.52, 0.7, 0.86] { c.speckle(CGPath(rect: CGRect(x: x - w * 1.5, y: y + h * u, width: w * 3, height: 4 + dice.roll() * 9), transform: nil), line, 0.55) } }
        }
        let far = strip(360, low: -110, depth: 0.05, under: s.far[0], scale: scale) { c, roll in
            for (x, w, h) in [(180.0, 120.0, 150.0), (420, 60, 196), (900, 190, 120), (1330, 74, 176), (1600, 150, 136)] {
                roll.each(x, w * 1.5) { mesa(c, $0, -40, w, h, Tone(dark: s.far[1], light: s.far[0]), Int(x), line: s.far[1]) }
            }
            c.form(hills(-30, [(2, 12, 1), (5, 5, 2)], floor: -120), Tone(dark: s.far[1], light: s.far[0]), 8, 8)
        }
        let mid = strip(430, low: -190, depth: 0.13, under: s.far[1].mixed(s.far[2], 0.5), scale: scale) { c, roll in
            let t = Tone(dark: s.far[2], light: s.far[1])
            for (x, w, h) in [(640.0, 170.0, 190.0), (1500, 210, 160)] { roll.each(x, w * 1.5) { mesa(c, $0, -90, w, h, t, Int(x), line: s.far[2]) } }
            roll.each(1090, 200) { x in
                // A rock arch, with the sky showing through.
                let p = P("M-190 0 C-176 -90 -150 -150 -96 -186 C-40 -214 60 -214 112 -180 C156 -140 176 -80 190 0 L92 0 C96 -60 76 -112 14 -122 C-54 -118 -82 -66 -78 0 Z")
                c.form(p.placed(x, -92), t, 20, 12)
            }
            c.form(hills(-84, [(3, 16, 0.2), (4, 8, 1.3)], floor: -200), t, 10, 10)
        }
        let near = strip(430, low: -330, depth: 0.3, under: s.frame, scale: scale) { c, roll in
            let t = Tone(dark: s.frame, light: s.frame.mixed(s.rock.light, 0.5)), waves = [(2, 26.0, 0.9), (5, 9.0, 2.2)]
            for (x, k) in [(140.0, 1.0), (330, 0.66), (860, 1.15), (1220, 0.75), (1700, 0.95)] {
                roll.each(x, 120) { cactus(c, $0, height(x, -196, waves) - 8, k, Tone(dark: s.frame, light: s.frame.mixed(s.leaf.light, 0.6))) }
            }
            c.form(hills(-196, waves, floor: -340), t, 10, 11)
        }
        return [far, mid, near]
    }

    static func cactus(_ c: Canvas, _ x: Double, _ y: Double, _ k: Double, _ t: Tone) {
        c.form(limb([(x, y), (x, y + 70 * k), (x + 2 * k, y + 142 * k)], [15 * k, 16 * k, 13 * k]), t, 7 * k, 3 * k)
        c.form(limb([(x - 12 * k, y + 56 * k), (x - 46 * k, y + 60 * k), (x - 48 * k, y + 104 * k)], [8 * k, 10 * k, 9 * k]), t, 5 * k, 3 * k)
        c.form(limb([(x + 12 * k, y + 78 * k), (x + 44 * k, y + 82 * k), (x + 46 * k, y + 120 * k)], [8 * k, 9 * k, 8 * k]), t, 5 * k, 3 * k)
        for dx in [-6.0, 3] { c.line(stroke([(x + dx * k, y + 12 * k), (x + dx * k, y + 132 * k)]), t.dark, 1.6 * k) }
    }

    private static func mist(_ s: Scheme, _ scale: Double) -> [Strip] {
        func bank(_ c: Canvas, _ roll: Roll, _ y: Double, _ r: Double, _ t: Tone, _ seed: Int, floor: Double) {
            var dice = Dice(seed), x = 0.0
            let p = CGMutablePath()
            while x < wide {
                let k = r * (0.6 + 0.6 * dice.roll()), lift = dice.roll() * r * 0.5
                roll.each(x, k * 1.4) { p.addPath(ellipse($0, y + lift, k * 1.35, k)) }
                x += r * (0.5 + 0.5 * dice.roll())
            }
            p.addRect(CGRect(x: -64, y: floor, width: wide + 128, height: y - floor))
            c.form(p.normalized(), t, r * 0.16, r * 0.26)
        }
        let far = strip(430, low: -140, depth: 0.05, under: s.far[0].mixed(s.sky[5], 0.4), scale: scale) { c, roll in
            for (x, w, h) in [(230.0, 190.0, 250.0), (600, 130, 170), (1080, 230, 226), (1500, 150, 190), (1760, 110, 130)] {
                roll.each(x, w) { x in
                    let p = polygon([(x - w, -50), (x - w * 0.62, h * 0.34), (x - w * 0.36, h * 0.52), (x - w * 0.1, h * 0.94), (x + w * 0.06, h), (x + w * 0.24, h * 0.7), (x + w * 0.5, h * 0.44), (x + w * 0.7, h * 0.24), (x + w, -50)])
                    c.form(p, Tone(dark: s.far[1], light: s.far[0]), w * 0.2, 6)
                }
            }
            bank(c, roll, -30, 58, Tone(dark: s.far[0], light: s.sky[4]), 4, floor: -150)
        }
        let mid = strip(440, low: -210, depth: 0.14, under: s.far[0].mixed(s.sky[5], 0.6), scale: scale) { c, roll in
            for (x, k) in [(120.0, 1.0), (200, 0.7), (760, 1.1), (840, 0.8), (690, 0.66), (1340, 0.9), (1420, 1.15), (1500, 0.74)] {
                roll.each(x, 90) { pine(c, $0, -110, k, Tone(dark: s.far[2], light: s.far[1])) }
            }
            bank(c, roll, -112, 66, Tone(dark: s.far[0], light: s.sky[5]), 9, floor: -220)
        }
        let near = strip(330, low: -330, depth: 0.32, under: s.sky[5].mixed(Ink(0xffffff), 0.3), scale: scale) { c, roll in
            bank(c, roll, -230, 84, Tone(dark: s.sky[3], light: s.sky[5].mixed(Ink(0xffffff), 0.3)), 13, floor: -340)
        }
        return [far, mid, near]
    }

    static func pine(_ c: Canvas, _ x: Double, _ y: Double, _ k: Double, _ t: Tone, snow: Ink? = nil) {
        c.form(CGPath(rect: CGRect(x: x - 6 * k, y: y - 10, width: 12 * k, height: 40 * k + 10), transform: nil), Tone(dark: t.dark, light: t.dark.mixed(t.light, 0.35)), 3 * k, 0)
        for i in 0..<5 {
            let u = Double(i), w = (74 - u * 12.5) * k, low = y + (22 + u * 38) * k
            var p: [(Double, Double)] = [(x, low + 74 * k)]
            for q in 0...6 { let v = Double(q) / 6; p.append((x + w - 2 * w * v, low + (q % 2 == 0 ? 0 : 9 * k) - (q == 0 || q == 6 ? 4 * k : 0))) }
            let bough = polygon(p)
            c.form(bough, t, 9 * k, 7 * k)
            if let snow { c.inside(bough) { c.fill(polygon([(x - w, low + 74 * k), (x + w, low + 74 * k), (x + w * 0.62, low + 22 * k), (x + w * 0.2, low + 38 * k), (x - w * 0.2, low + 28 * k), (x - w * 0.6, low + 36 * k)]), snow) } }
        }
    }

    private static func hush(_ s: Scheme, _ mood: Mood, _ scale: Double) -> [Strip] {
        let snow = s.top.light
        func peak(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ t: Tone, _ seed: Int) {
            var dice = Dice(seed)
            let tip = x + w * (dice.roll() - 0.5) * 0.3
            var ridge: [(Double, Double)] = [(tip, y + h)]
            for i in 1...7 { let u = Double(i) / 7; ridge.append((tip + (x - w * 0.1 - tip) * u + (i % 2 == 0 ? 14 : -10) * (w / 200), y + h * (1 - u))) }
            let all = polygon([(x - w, y), (x - w * 0.6, y + h * 0.36), (x - w * 0.42, y + h * 0.5), (tip, y + h), (x + w * 0.34, y + h * 0.6), (x + w * 0.52, y + h * 0.36), (x + w, y)])
            c.fill(all, t.light)
            c.inside(all) {
                c.fill(polygon([(x - w, y)] + ridge.reversed().map { $0 } + [(x - w, y + h)]), t.dark)
                // Snow: bright where the light falls, blue in the shade.
                var cap: [(Double, Double)] = [(x - w, y + h * 1.1), (x + w, y + h * 1.1)]
                for i in 0...12 { let u = Double(i) / 12; cap.append((x + w - 2 * w * u, y + h * (0.56 + (i % 2 == 0 ? 0.13 : -0.05) + dice.roll() * 0.06))) }
                c.fill(polygon(cap), snow)
                c.inside(polygon([(x - w, y)] + ridge.reversed() + [(x - w, y + h)])) { c.fill(polygon(cap), t.light.mixed(snow, 0.42)) }
                c.speckle(polygon([(x + w * 0.1, y), (x + w, y), (x + w * 0.4, y + h * 0.5)]), t.dark, 0.4)
            }
        }
        let far = strip(480, low: -120, depth: 0.05, under: s.far[0], scale: scale) { c, roll in
            for (x, w, h) in [(1750.0, 190.0, 200.0), (260, 250, 320), (590, 170, 210), (1010, 280, 290), (1390, 200, 240)] {
                roll.each(x, w) { peak(c, $0, -50, w, h, Tone(dark: s.far[1], light: s.far[0]), Int(x)) }
            }
            c.form(hills(-28, [(2, 14, 1), (5, 6, 0.3)], floor: -130), Tone(dark: s.far[0], light: s.far[0].mixed(snow, 0.5)), 8, 9)
        }
        let mid = strip(430, low: -200, depth: 0.14, under: s.far[1].mixed(snow, 0.35), scale: scale) { c, roll in
            let waves = [(2, 26.0, 2.0), (3, 12.0, 0.7)]
            for x in stride(from: 30.0, to: wide, by: 74) {
                let k = 0.55 + 0.3 * abs(sin(x * 1.7))
                roll.each(x, 80) { pine(c, $0, height(x, -88, waves) - 14, k, Tone(dark: s.far[2].mixed(s.leaf.dark, 0.4), light: s.far[2]), snow: s.far[0].mixed(snow, 0.45)) }
            }
            c.form(hills(-88, waves, floor: -210), Tone(dark: s.far[1], light: s.far[0].mixed(snow, 0.6)), 10, 12)
        }
        let near = strip(460, low: -330, depth: 0.3, under: s.frame, scale: scale) { c, roll in
            let waves = [(2, 22.0, 0.4), (5, 8.0, 1.2)]
            for (x, k) in [(70.0, 1.1), (190, 0.8), (720, 1.2), (850, 0.9), (1330, 1.05), (1450, 0.74), (1800, 0.95)] {
                roll.each(x, 120) { pine(c, $0, height(x, -200, waves) - 16, k, Tone(dark: s.frame, light: s.leaf.light.mixed(s.frame, 0.4)), snow: s.top.dark.mixed(snow, 0.4)) }
            }
            roll.each(1080, 130) { x in
                // A chalet with somebody at home.
                let y = height(1080, -200, waves) - 10
                c.form(CGPath(rect: CGRect(x: x - 58, y: y, width: 116, height: 62), transform: nil), Tone(dark: s.frame, light: Ink(0x7a4a3c).mixed(s.frame, mood == .night ? 0.35 : 0)), 8, 4)
                c.form(polygon([(x - 80, y + 56), (x + 80, y + 56), (x, y + 122)]), Tone(dark: s.top.dark, light: snow), 8, 6)
                c.fill(polygon([(x - 46, y + 58), (x + 46, y + 58), (x, y + 96)]), Ink(0x5c3340).mixed(s.frame, 0.3))
                for dx in [-36.0, 14] { c.fill(CGRect(x: x + dx, y: y + 20, width: 22, height: 20), Ink(0xffd98a)); c.line(stroke([(x + dx + 11, y + 20), (x + dx + 11, y + 40)]), s.frame, 2) }
            }
            c.form(hills(-200, waves, floor: -340), Tone(dark: s.frame.mixed(s.top.dark, 0.25), light: s.top.dark.mixed(snow, 0.25)), 9, 14)
        }
        return [far, mid, near]
    }

    private static func sol(_ s: Scheme, _ scale: Double) -> [Strip] {
        func pyramid(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ t: Tone) {
            c.fill(polygon([(x - w, y), (x - w * 0.12, y + h), (x + w, y)]), t.light)
            let shade = polygon([(x - w, y), (x - w * 0.12, y + h), (x - w * 0.34, y)])
            c.fill(shade, t.dark)
            c.speckle(polygon([(x - w * 0.34, y), (x - w * 0.12, y + h), (x + w * 0.1, y)]), t.dark, 0.42)
        }
        func dune(_ c: Canvas, _ base: Double, _ waves: [(Int, Double, Double)], _ t: Tone, floor: Double) {
            let p = hills(base, waves, floor: floor)
            c.form(p, t, 14, 13)
            c.shade(p, t.dark, from: CGPoint(x: 0, y: base), to: CGPoint(x: 0, y: floor), peak: 0.7)
        }
        let far = strip(380, low: -130, depth: 0.05, under: s.far[0], scale: scale) { c, roll in
            for (x, w, h) in [(420.0, 230.0, 210.0), (660, 130, 120), (1360, 180, 170)] { roll.each(x, w) { pyramid(c, $0, -30, w, h, Tone(dark: s.far[1], light: s.far[0].mixed(s.sky[4], 0.35))) } }
            dune(c, -14, [(2, 16, 0.5), (3, 9, 2)], Tone(dark: s.far[1], light: s.far[0]), floor: -140)
        }
        let mid = strip(400, low: -210, depth: 0.13, under: s.far[1], scale: scale) { c, roll in
            let t = Tone(dark: s.far[2], light: s.far[1])
            roll.each(960, 200) { x in idol(c, x, -118, 0.86, Tone(dark: s.far[2], light: s.far[1].mixed(s.far[2], 0.25)), Tone(dark: s.far[1], light: s.far[0])) }
            for x in [240.0, 330, 420] {
                roll.each(x, 60) { x in
                    c.form(polygon([(x - 17, -120), (x + 17, -120), (x + 14, 24), (x - 14, 24)]), t, 8, 0)
                    c.form(CGPath(rect: CGRect(x: x - 23, y: 24, width: 46, height: 13), transform: nil), t, 6, 3)
                }
            }
            roll.each(330, 150) { c.form(CGPath(rect: CGRect(x: $0 - 122, y: 37, width: 206, height: 16), transform: nil), t, 6, 3) }
            // A small caravan on the crest.
            let waves = [(2, 24.0, 2.6), (3, 12.0, 1.0)]
            for (k, x) in [1430.0, 1516, 1596].enumerated() { roll.each(x, 60) { camel(c, $0, height(x, -86, waves) + 3, 0.8 - Double(k) * 0.06, t.dark) } }
            dune(c, -86, waves, t, floor: -220)
        }
        let near = strip(420, low: -330, depth: 0.3, under: s.frame, scale: scale) { c, roll in
            for (x, k) in [(160.0, 1.0), (260, 0.72), (1120, 1.1), (1720, 0.86)] { roll.each(x, 170) { palm(c, $0, -216, k, s, seed: Int(x), deep: true) } }
            dune(c, -200, [(2, 26, 0.2), (3, 12, 1.4)], Tone(dark: s.frame, light: s.frame.mixed(s.rock.light, 0.6)), floor: -340)
        }
        return [far, mid, near]
    }

    private static func camel(_ c: Canvas, _ x: Double, _ y: Double, _ k: Double, _ ink: Ink) {
        c.fill(P("M-34 0 L-31 -30 C-36 -40 -30 -48 -20 -48 C-14 -64 -4 -66 2 -50 C8 -46 14 -46 20 -46 C26 -52 28 -64 34 -70 C38 -74 48 -72 52 -66 L44 -62 C40 -52 36 -38 26 -32 L28 0 L22 0 L18 -28 C6 -24 -12 -24 -22 -28 L-26 0 Z").placed(x, y, k), ink)
    }

    /// The great stone cat.
    static func idol(_ c: Canvas, _ x: Double, _ y: Double, _ k: Double, _ body: Tone, _ trim: Tone) {
        func put(_ d: String) -> CGPath { P(d).placed(x, y, k) }
        c.form(put("M-54 -205 C-84 -160 -98 -90 -98 0 L98 0 C98 -90 84 -160 54 -205 Z"), body, 16 * k, 4 * k)
        c.form(put("M-44 0 C-50 -50 -48 -110 -36 -150 L-6 -150 L-6 0 Z"), body, 8 * k, 3 * k)
        c.form(put("M44 0 C50 -50 48 -110 36 -150 L6 -150 L6 0 Z"), body, 9 * k, 3 * k)
        c.form(put("M-70 -262 L-82 -352 L-40 -316 C-16 -324 16 -324 40 -316 L82 -352 L70 -262 C70 -216 40 -192 0 -190 C-40 -192 -70 -216 -70 -262 Z"), body, 18 * k, 7 * k)
        c.form(put("M-58 -200 C-30 -176 30 -176 58 -200 L66 -178 C34 -150 -34 -150 -66 -178 Z"), trim, 8 * k, 4 * k)
        for d in ["M-68 -290 L-73 -334 L-50 -312 Z", "M68 -290 L73 -334 L50 -312 Z", "M-50 -262 C-40 -276 -24 -274 -14 -258 C-26 -252 -40 -252 -50 -262 Z",
                  "M50 -262 C40 -276 24 -274 14 -258 C26 -252 40 -252 50 -262 Z", "M-10 -244 L10 -244 L0 -232 Z"] { c.fill(put(d), body.dark) }
        c.fill(put("M0 -306 L12 -292 L0 -276 L-12 -292 Z"), trim.light)
    }

    private static func palace(_ s: Scheme, _ scale: Double) -> [Strip] {
        func dome(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ t: Tone, gold: Tone) {
            c.form(CGPath(rect: CGRect(x: x - w * 0.8, y: y, width: w * 1.6, height: h), transform: nil), t, w * 0.24, 0)
            c.form(P("M-1 0 C-1.2 -.5 -.7 -.9 -.16 -1.16 C-.06 -1.24 0 -1.4 0 -1.5 C0 -1.4 .06 -1.24 .16 -1.16 C.7 -.9 1.2 -.5 1 0 Z").placed(x, y + h, w), gold, w * 0.2, w * 0.1)
            c.line(stroke([(x, y + h + w * 1.45), (x, y + h + w * 1.45 + 26)]), gold.light, 3)
            c.fill(ellipse(x, y + h + w * 1.45 + 28, 5), gold.light)
            for i in 0..<Int(w / 16) { let q = x - w * 0.62 + Double(i) * 22; c.fill(rounded(q, y + h * 0.42, 9, h * 0.3, 5), t.dark) }
        }
        let gold = Tone(dark: s.top.dark.mixed(s.far[1], 0.4), light: s.top.light.mixed(s.far[0], 0.3))
        let far = strip(520, low: -120, depth: 0.05, under: s.far[0], scale: scale) { c, roll in
            for (x, w, h) in [(160.0, 60.0, 130.0), (380, 100, 160), (560, 50, 210), (820, 74, 120), (1120, 130, 190), (1330, 56, 240), (1560, 84, 140), (1780, 46, 190)] {
                roll.each(x, w * 1.4) { dome(c, $0, -60, w, h, Tone(dark: s.far[1], light: s.far[0]), gold: gold) }
            }
            c.form(hills(-46, [(3, 8, 0), (5, 4, 1)], floor: -130), Tone(dark: s.far[2], light: s.far[1]), 6, 8)
        }
        let near = strip(700, low: -330, depth: 0.2, under: s.frame, scale: scale) { c, roll in
            let t = Tone(dark: s.frame, light: s.far[2])
            for x in stride(from: 120.0, to: wide, by: 384) {
                roll.each(x, 230) { x in
                    c.form(CGPath(rect: CGRect(x: x - 30, y: -330, width: 60, height: 560), transform: nil), t, 16, 0)
                    c.form(CGPath(rect: CGRect(x: x - 46, y: 206, width: 92, height: 26), transform: nil), gold, 12, 5)
                    c.form(P("M-192 0 C-150 -110 -60 -130 0 -132 C60 -130 150 -110 192 0 L160 0 C130 -80 60 -98 0 -100 C-60 -98 -130 -80 -160 0 Z").placed(x + 192, 232), t, 8, 8)
                    PropArt.banner(c, x + 192, 330, 1, s)
                }
            }
            c.form(CGPath(rect: CGRect(x: -64, y: -330, width: wide + 128, height: 120), transform: nil), t, 0, 14)
        }
        return [far, near]
    }

    private static func cave(_ realm: Realm, _ s: Scheme, _ scale: Double) -> [Strip] {
        var dice = Dice(realm.rawValue + 40)
        /// Teeth of rock from the floor or the ceiling.
        func teeth(_ c: Canvas, _ roll: Roll, _ y: Double, _ up: Double, _ t: Tone, _ n: Int, _ w: Double) {
            for i in 0..<n {
                let x = (Double(i) + dice.roll() * 0.7) * wide / Double(n), h = up * (0.35 + dice.roll() * 0.65), half = w * (0.6 + dice.roll() * 0.5)
                roll.each(x, half * 1.3) { x in
                    c.form(polygon([(x - half * 1.2, y - up.sign2 * 40), (x - half * 0.7, y + h * 0.2), (x - half * 0.3, y + h * 0.62), (x, y + h), (x + half * 0.34, y + h * 0.56), (x + half * 0.66, y + h * 0.24), (x + half * 1.2, y - up.sign2 * 40)]), t, half * 0.3, 4)
                }
            }
        }
        let farTone = Tone(dark: s.far[1], light: s.far[0]), midTone = Tone(dark: s.far[2], light: s.far[1])
        let far = strip(720, low: -260, depth: 0.06, under: s.far[1], scale: scale) { c, roll in
            switch realm {
            case .mist, .hush, .coral:
                teeth(c, roll, -120, 300, farTone, 9, 90)
                teeth(c, roll, 420, -240, farTone, 10, 70)
                for _ in 0..<(realm == .coral ? 0 : 16) {
                    let x = dice.roll(0, wide), y = dice.roll(-150, -104), k = 0.7 + dice.roll()
                    roll.each(x, 60) { x in for a in [-0.4, 0, 0.42] { c.form(polygon([(-7, 0), (-9, 46), (0, 66), (9, 46), (7, 0)]).placed(x, y, k, turn: a), realm == .hush ? Tone(0x4a8ac4, 0xd6f4ff) : Tone(0x2f7f9c, 0x9ff0dc), 4, 4) } }
                }
            default:
                for (x, k) in [(420.0, 1.12), (1380, 0.9)] { roll.each(x, 130) { idol(c, $0, -130, k, farTone, Tone(dark: s.far[0], light: s.sky[5])) } }
                for x in [120.0, 760, 960, 1700] {
                    roll.each(x, 60) { x in
                        c.form(polygon([(x - 34, -130), (x + 34, -130), (x + 27, 300), (x - 27, 300)]), farTone, 14, 0)
                        c.form(CGPath(rect: CGRect(x: x - 48, y: 300, width: 96, height: 24), transform: nil), farTone, 10, 5)
                        for y in stride(from: -80.0, to: 280, by: 62) { c.fill(CGRect(x: x - 34, y: y, width: 68, height: 5), s.far[1]) }
                    }
                }
                c.form(CGPath(rect: CGRect(x: -64, y: 324, width: wide + 128, height: 150), transform: nil), farTone, 0, 10)
            }
            c.form(hills(-110, [(2, 12, 0.4), (5, 6, 2)], floor: -270), farTone, 8, 10)
        }
        let near = strip(760, low: -330, depth: 0.22, under: s.frame, scale: scale) { c, roll in
            teeth(c, roll, -230, 210, midTone, 7, 84)
            teeth(c, roll, 430, -190, midTone, 9, 76)
            c.form(hills(-214, [(3, 16, 1), (4, 9, 0.2)], floor: -340), midTone, 8, 11)
        }
        return [far, near]
    }
}

private extension Double { var sign2: Double { self < 0 ? -1 : 1 } }

extension PropArt {
    /// A long banner with the emperor's eye on it, hanging from x, y.
    static func banner(_ c: Canvas, _ x: Double, _ y: Double, _ k: Double, _ s: Scheme) {
        c.form(P("M-34 0 L34 0 L34 150 L0 128 L-34 150 Z").placed(x, y, k), red, 7 * k, 5 * k)
        c.form(CGPath(rect: CGRect(x: x - 40 * k, y: y - 4 * k, width: 80 * k, height: 9 * k), transform: nil), gold, 3, 2)
        c.fill(ellipse(x, y - 62 * k, 20 * k, 25 * k), Ink(0xffd25e))
        c.fill(ellipse(x, y - 64 * k, 13 * k, 17 * k), Ink(0x2aa8b0))
        c.fill(ellipse(x, y - 67 * k, 7 * k, 9 * k), Ink(0x14306e))
    }
}
