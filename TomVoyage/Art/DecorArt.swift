import CoreGraphics
import Foundation

/// Larger things that stand about in the landscape. They stand on 0, 0.
enum DecorArt {
    static let size = CGSize(width: 330, height: 320), foot = CGPoint(x: 165, y: 14)

    static func kinds(_ realm: Realm, _ mood: Mood) -> Int {
        switch (realm, mood) {
        case (.coral, _): 6
        case (.palace, _): 3
        default: 5
        }
    }

    /// How much floor it needs, in tiles, and how much height.
    static func room(_ realm: Realm, _ mood: Mood, _ kind: Int) -> (wide: Int, high: Int) {
        kind < 2 ? (mood == .cave ? (2, 4) : (3, 5)) : (2, 2)
    }

    /// Whether it moves with the wind.
    static func sways(_ realm: Realm, _ mood: Mood, _ kind: Int) -> Bool { kind < 2 && mood != .cave && realm != .palace && realm != .ember }

    static func paint(_ realm: Realm, _ mood: Mood, _ kind: Int, scale: Double) -> CGImage {
        let s = Scheme.of(realm, mood), c = Canvas(size.width, size.height, scale: scale, origin: foot)
        var f = Figure()
        let wood = PropArt.wood, cream = PropArt.cream
        switch (realm, mood, kind) {
        case (.coral, .cave, 1):    // what the smugglers left behind
            for (x, y) in [(-26.0, 0.0), (27, 0), (0, 54)] {
                f.form(P("M-22 0 C-28 -16 -28 -36 -22 -52 L22 -52 C28 -36 28 -16 22 0 Z").placed(x, y), Tone(0x5c3340, 0xb9754a), 5)
                for q in [11.0, 38] { f.line(P("M-25 0 Q0 6 25 0").placed(x, y + q), s.leaf.dark, 5) }
            }
        case (.coral, .cave, 2):    // a chest
            f.form(rounded(-36, 0, 72, 34, 4), Tone(0x5c3340, 0xb9754a), 4)
            f.form(P("M-38 -32 C-38 -62 38 -62 38 -32 Z"), Tone(0x6e2f42, 0xc0704a), 4)
            for x in [-25.0, 17] { f.form(CGPath(rect: CGRect(x: x, y: 0, width: 8, height: 52), transform: nil), PropArt.gold, 1.6) }
            f.form(rounded(-7, 22, 14, 16, 3), PropArt.gold, 2)
        case (.ember, .cave, 0), (.sol, .cave, 0), (.coral, .cave, 0):      // brazier
            f.form(P("M-8 0 L-14 -8 L-6 -14 L-6 -64 L6 -64 L6 -14 L14 -8 L8 0 Z"), Tone(dark: s.rock.dark, light: s.top.dark), 2.4)
            f.form(P("M-30 -84 L30 -84 C26 -68 12 -60 0 -60 C-12 -60 -26 -68 -30 -84 Z"), Tone(dark: s.top.dark, light: s.top.light), 4)
        case (.coral, _, 0): Backdrop.palm(c, -18, -4, 1.06, s, seed: 3)
        case (.coral, _, 1):
            Backdrop.palm(c, -30, -4, 0.92, s, seed: 11)
            Backdrop.palm(c, 22, -4, 0.7, s, seed: 8)
        case (.coral, _, 2):        // parasol
            f.form(rounded(-3, 0, 6, 118, 3), wood, 1.6)
            f.form(P("M-72 -92 C-58 -140 -20 -150 0 -150 C20 -150 58 -140 72 -92 C50 -100 40 -100 24 -92 C10 -100 -10 -100 -24 -92 C-40 -100 -50 -100 -72 -92 Z"), s.accent, 6)
            f.form(P("M-24 -92 C-22 -124 -8 -146 0 -150 C8 -146 22 -124 24 -92 C10 -100 -10 -100 -24 -92 Z"), cream, 3)
            f.form(ellipse(0, 152, 5, 5), PropArt.gold, 1.4)
        case (.coral, _, 3):        // luggage
            f.form(rounded(-34, 0, 68, 42, 6), Tone(0x6e2f42, 0xc0704a), 4)
            for x in [-20.0, 14] { f.form(CGPath(rect: CGRect(x: x, y: 0, width: 7, height: 42), transform: nil), PropArt.gold, 1.4) }
            f.form(rounded(-24, 42, 46, 28, 5), Tone(0x0c4a60, 0x2a9d96), 3)
            f.line(P("M-9 -70 C-9 -80 7 -80 7 -70"), Ink(0x5c3340), 3.4)
            f.flat(ellipse(-12, 55, 7).joined(CGPath(rect: CGRect(x: 4, y: 48, width: 12, height: 9), transform: nil)), Ink(0xfff6dc))
        case (.coral, _, 4):        // barrel
            f.form(P("M-22 0 C-29 -18 -29 -38 -22 -56 L22 -56 C29 -38 29 -18 22 0 Z"), Tone(0x5c3340, 0xb9754a), 5)
            for y in [11.0, 41] { f.line(P("M-26 \(-y) Q0 \(-y + 6) 26 \(-y)"), s.leaf.dark, 5) }
        case (.coral, _, _):        // a boat pulled ashore
            f.form(P("M-78 -34 C-58 -4 40 0 66 -6 C80 -14 88 -34 92 -46 C60 -34 -40 -30 -78 -34 Z"), Tone(0x0c4a60, 0x2a9d96), 6)
            f.line(P("M-76 -34 C-40 -30 60 -34 91 -46"), Ink(0xfff6dc), 5)
        case (.ember, .cave, 1), (.sol, .cave, 1):      // a column that has seen better days
            f.form(P("M-34 0 L34 0 L34 -16 L-34 -16 Z"), Tone(dark: s.rock.dark, light: s.rockLight), 4)
            f.form(P("M-25 -16 L25 -16 L23 -170 L10 -182 L4 -170 L-9 -188 L-23 -176 Z"), Tone(dark: s.rock.dark, light: s.rockLight), 8)
            for x in [-9.0, 6] { f.line(stroke([(x, 20), (x, 160)]), s.rock.dark, 2.6) }
        case (.ember, .cave, _), (.sol, .cave, _), (.sol, _, 3):        // urns
            let tone = kind == 2 ? s.accent : Tone(dark: s.top.dark, light: s.top.light)
            f.form(P("M-10 0 C-34 -14 -34 -46 -13 -58 L-17 -70 L17 -70 L13 -58 C34 -46 34 -14 10 0 Z"), tone, 5)
            f.line(P("M-28 -32 L-18 -24 L-9 -32 L0 -24 L9 -32 L18 -24 L28 -32"), kind == 2 ? s.top.light : s.rock.dark, 3)
        case (.ember, _, 0): Backdrop.cactus(c, 0, -4, 0.96, s.leaf)
        case (.ember, _, 1):
            Backdrop.cactus(c, -20, -4, 0.7, s.leaf)
            Backdrop.cactus(c, 38, -4, 0.45, s.leaf)
        case (.ember, _, 2), (.mist, .day, 2), (.mist, .dusk, 2), (.mist, .night, 2):      // boulders
            let tone = Tone(dark: s.rock.dark, light: s.rockLight)
            f.form(P("M-46 0 C-52 -22 -38 -42 -14 -44 C10 -46 26 -30 24 0 Z"), tone, 7)
            f.form(P("M8 0 C6 -16 18 -26 32 -24 C46 -22 52 -12 50 0 Z"), tone, 4)
        case (.ember, _, 3):        // dry bush
            for a in stride(from: -1.2, through: 1.2, by: 0.3) {
                f.line(limb([(0, 0), (sin(a) * 22, 20 * cos(a) + 4), (sin(a * 1.3) * 44, 46 * cos(a))], [1.2, 1, 0.6]), s.rock.dark, 2)
            }
        case (.ember, _, _):        // milestone
            f.form(P("M-20 0 L-20 -40 C-20 -62 20 -62 20 -40 L20 0 Z"), Tone(dark: s.rock.dark, light: s.top.light), 4)
            f.line(P("M-9 -22 L9 -22 M-9 -32 L9 -32"), s.rock.dark, 3)
        case (.mist, .cave, _), (.hush, .cave, 0), (.hush, .cave, 1):     // crystals, or weed
            let tone = realm == .hush ? Tone(0x4a8ac4, kind == 0 ? 0xd6f4ff : 0xa8d8f4) : kind == 0 ? Tone(0x2f7f9c, 0x9ff0dc) : kind == 1 ? s.accent : s.leaf
            if kind < 2 {
                for (x, h, a) in [(-22.0, 56.0, 0.36), (24, 64, -0.34), (0, 104, 0.02), (12, 44, -0.6)] {
                    f.form(polygon([(-11, -6), (-13, h * 0.76), (0, h), (13, h * 0.7), (11, -6)]).placed(x, 0, 1, turn: a), tone, 5)
                }
            } else {
                for k in 0..<5 {
                    let x = -28 + Double(k) * 14, h = 40 + Double(k * 23 % 40)
                    f.form(limb((0...4).map { q in (x + sin(Double(q) * 1.3 + Double(k)) * 7, Double(q) / 4 * h) }, [5, 6, 5.4, 4, 2]), tone, 2)
                }
            }
        case (.mist, _, 0): Backdrop.pine(c, 0, 0, 1.12, s.leaf)
        case (.mist, _, 1):
            Backdrop.pine(c, -26, 0, 0.86, s.leaf)
            Backdrop.pine(c, 38, 0, 0.62, s.leaf)
        case (.mist, _, 3):         // stump with a lantern
            f.form(P("M-30 0 C-24 -8 -22 -22 -23 -32 L23 -32 C22 -22 24 -8 32 0 Z"), wood, 5)
            f.form(ellipse(0, 32, 23, 6), cream, 2)
            f.form(P("M-10 -36 L10 -36 L8 -62 L-8 -62 Z"), Tone(0xc9731f, 0xffe9a0), 2)
            f.form(P("M-13 -60 L13 -60 L6 -70 L-6 -70 Z"), Tone(dark: s.leaf.dark, light: s.rock.light), 2)
        case (.mist, _, _):         // fern
            for a in stride(from: 0.3, through: 2.84, by: 0.36) { f.form(Motif.frond(a, 62, droop: 16, leaf: 13).placed(0, 0), Tone(dark: s.leaf.dark, light: s.top.dark), 1.8) }
        case (.hush, _, 0): Backdrop.pine(c, 0, 0, 1.1, s.leaf, snow: s.top.light)
        case (.hush, _, 1):
            Backdrop.pine(c, -26, 0, 0.8, s.leaf, snow: s.top.light)
            Backdrop.pine(c, 40, 0, 0.6, s.leaf, snow: s.top.light)
        case (.hush, _, 2):         // snowman, travelling
            f.form(ellipse(0, 24, 32, 28), s.top, 7)
            f.form(ellipse(1, 64, 22, 20), s.top, 5)
            f.form(P("M-26 -80 L28 -80 L26 -86 L16 -87 L15 -108 L-12 -108 L-13 -87 L-24 -86 Z"), Tone(0x17264a, 0x46568a), 3)
            f.form(P("M4 -62 L30 -58 L5 -55 Z"), Tone(0xc9591f, 0xffa630), 1.4)
            f.flat(ellipse(0, 70, 2.8).joined(ellipse(13, 70, 2.8), ellipse(4, 32, 3), ellipse(5, 20, 3)), Ink(0x17264a))
            f.form(P("M-22 -50 C-8 -42 12 -42 24 -50 L24 -43 C12 -35 -8 -35 -22 -43 Z"), s.accent, 2)
        case (.hush, _, 3):         // lamp
            f.form(rounded(-3.4, 0, 6.8, 116, 3), Tone(0x17264a, 0x46568a), 2)
            f.form(P("M-13 -112 L13 -112 L10 -140 L-10 -140 Z"), Tone(0xf6a93b, 0xffeeb0), 2.4)
            f.form(P("M-17 -138 L17 -138 L5 -154 L-5 -154 Z"), Tone(dark: s.top.dark, light: s.top.light), 2.4)
        case (.hush, _, _):         // sledge
            f.line(P("M-46 -4 L38 -4 C50 -4 54 -14 48 -22"), Ink(0x9f2029), 5)
            f.form(rounded(-44, 18, 82, 8, 3), wood, 2)
            for x in [-32.0, 24] { f.line(stroke([(x, 5), (x, 18)]), Ink(0x9f2029), 4) }
            f.form(rounded(-36, 26, 40, 24, 5), Tone(0x6e2f42, 0xc0704a), 3)
        case (.sol, _, 0): Backdrop.palm(c, -14, -4, 1, s, seed: 5)
        case (.sol, _, 1):          // tent
            f.form(polygon([(-84, 0), (84, 0), (12, 112), (-8, 112)]), Tone(0x9f2029, 0xec4a2f), 8)
            for (a, b) in [(-54.0, -26.0), (4, 32)] { f.form(polygon([(a, 0), (b, 0), (2 + (b - 4) * 0.12, 112), (2 + (a - 4) * 0.12, 112)]), cream, 3) }
            f.flat(polygon([(-14, 0), (18, 0), (2, 66)]), s.frame)
            f.form(ellipse(2, 116, 6, 6), PropArt.gold, 1.6)
        case (.sol, _, 2):          // broken column
            f.form(P("M-30 0 L30 0 L30 -13 L-30 -13 Z"), Tone(dark: s.rock.dark, light: s.top.light), 4)
            f.form(P("M-22 -13 L22 -13 L21 -84 L8 -94 L2 -82 L-10 -98 L-21 -86 Z"), Tone(dark: s.rock.dark, light: s.top.light), 7)
            for x in [-8.0, 6] { f.line(stroke([(x, 17), (x, 76)]), s.rock.light, 2.6) }
        case (.sol, _, _):          // small idol
            Backdrop.idol(c, 0, 0, 0.28, Tone(dark: s.rock.dark, light: s.rockLight), Tone(dark: s.accent.dark, light: s.accent.light))
        case (.palace, _, 0), (.palace, _, 1):          // clipped tree
            f.form(P("M-22 0 L22 0 L28 -36 L-28 -36 Z"), s.accent, 4)
            f.form(rounded(-4, 34, 8, 40, 2), wood, 1.6)
            for (y, r) in [(86.0, 32.0), (134, 24), (172, 16)] { f.form(ellipse(0, y, r, r * 0.94), s.leaf, r * 0.24) }
        default:                    // lamp with the emperor's eye
            f.form(rounded(-4, 0, 8, 96, 3), PropArt.gold, 2)
            f.form(ellipse(0, 112, 20, 22), Tone(0xf0a040, 0xfff0b0), 4)
            f.flat(ellipse(0, 112, 8, 11), Ink(0x2aa8b0))
        }
        f.paint(on: c)
        return c.image
    }

    struct Item { var kind: Int; var x: Double, y: Double; var flip: Bool }

    /// Furnishes a level, always the same way.
    static func furnish(_ ground: Ground) -> [Item] {
        let map = ground.map, realm = ground.realm, mood = ground.mood, n = kinds(realm, mood)
        var items: [Item] = [], dice = Dice(map.width * 31 + map.height)
        let taken = map.spawns.filter { "SEZF?12356PK".contains($0.kind) }
        for shelf in ground.shelves where !shelf.wet && !shelf.ice || shelf.ice && dice.roll() < 0.3 {
            var x = shelf.x + dice.pick(3)
            while x < shelf.x + shelf.count {
                let kind = dice.roll() < 0.5 ? dice.pick(2) : 2 + dice.pick(n - 2), need = room(realm, mood, kind), from = x - need.wide / 2
                let fits = from >= shelf.x && from + need.wide <= shelf.x + shelf.count
                    && (from..<(from + need.wide)).allSatisfy { i in (1...need.high).allSatisfy { map.tile(i, shelf.y + $0) == .air } }
                    && !taken.contains { abs($0.x - x) < 3 && abs($0.y - shelf.y - 1) < 3 }
                    && !(realm == .palace)
                if fits {
                    items.append(Item(kind: kind, x: (Double(x) + 0.5) * 64 + dice.roll(-10, 10), y: shelf.up, flip: dice.roll() < 0.5))
                    x += need.wide + 3 + dice.pick(5)
                } else { x += 1 }
            }
        }
        if realm == .palace { for x in stride(from: 2, to: map.width, by: 5) { items.append(Item(kind: x % 2 == 0 ? 0 : 2, x: (Double(x) + 0.5) * 64, y: ground.shelves[0].up, flip: false)) } }
        return items
    }
}
