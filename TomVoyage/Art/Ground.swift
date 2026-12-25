import CoreGraphics
import Foundation

/// Paints the land of a level: cut from paper by hand, lit from the upper right, darker the deeper it goes.
final class Ground: @unchecked Sendable {
    static let tile = 64.0

    let map: LevelMap, realm: Realm, mood: Mood, scheme: Scheme
    private let mass: CGPath
    private let sheer: [Double]         // how deep inside the rock a tile lies
    let shelves: [Shelf]

    /// A stretch of floor.
    struct Shelf {
        var x: Int, y: Int, count: Int
        var ice: Bool, wet: Bool, timber: Bool
        var left: Bool, right: Bool     // open on that side
        var up: Double { Double(y + 1) * Ground.tile }
    }

    init(_ map: LevelMap, _ realm: Realm, _ mood: Mood) {
        self.map = map
        self.realm = realm
        self.mood = mood
        scheme = Scheme.of(realm, mood)
        let solid = Ground.solid(map, veiled: false)
        mass = Ground.outline(map, solid, rough: Ground.rough(realm, mood))

        // Distance to the nearest open tile, spreading outwards.
        var deep = [Double](repeating: 9, count: map.width * map.height), edge: [Int] = []
        for y in 0..<map.height { for x in 0..<map.width where !solid(x, y) { deep[y * map.width + x] = 0; edge.append(y * map.width + x) } }
        var next = 0
        while next < edge.count {
            let i = edge[next], x = i % map.width, y = i / map.width
            next += 1
            guard deep[i] < 6 else { continue }
            for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                let nx = x + dx, ny = y + dy
                guard nx >= 0, nx < map.width, ny >= 0, ny < map.height, deep[ny * map.width + nx] > deep[i] + 1 else { continue }
                deep[ny * map.width + nx] = deep[i] + 1
                edge.append(ny * map.width + nx)
            }
        }
        sheer = deep

        var shelves: [Shelf] = []
        for y in 0..<map.height {
            var x = 0
            while x < map.width {
                guard solid(x, y), !solid(x, y + 1), y + 1 < map.height || !solid(x, y), map.tile(x, y + 1) != .lava else { x += 1; continue }
                let ice = map.tile(x, y) == .ice, wet = map.tile(x, y + 1) == .water, timber = map.tile(x, y) == .timber, start = x
                while x < map.width, solid(x, y), !solid(x, y + 1), (map.tile(x, y) == .ice) == ice, (map.tile(x, y) == .timber) == timber,
                      (map.tile(x, y + 1) == .water) == wet, map.tile(x, y + 1) != .lava { x += 1 }
                shelves.append(Shelf(x: start, y: y, count: x - start, ice: ice, wet: wet, timber: timber,
                                     left: start > 0 && !solid(start - 1, y), right: x < map.width && !solid(x, y)))
            }
        }
        self.shelves = shelves
    }

    /// Ground as the painter sees it. Beyond the edges of the level it simply goes on.
    static func solid(_ map: LevelMap, veiled: Bool) -> (Int, Int) -> Bool {
        { x, y in
            switch map.tile(min(max(x, 0), map.width - 1), min(max(y, 0), map.height - 1)) {
            case .ground, .ice, .timber: true
            case .veil: veiled
            default: false
            }
        }
    }

    private static func rough(_ realm: Realm, _ mood: Mood) -> Double {
        realm == .palace || (mood == .cave && [.ember, .sol].contains(realm)) ? 0.25 : 1
    }

    // MARK: Outline

    private struct Corner: Hashable { var x: Int, y: Int }

    /// Walks round everything solid and cuts it out a little unevenly.
    private static func outline(_ map: LevelMap, _ solid: (Int, Int) -> Bool, rough: Double) -> CGPath {
        var edges: [Corner: [Corner]] = [:]
        func out(_ a: Int, _ b: Int) -> Bool { a < -4 || a >= map.width + 4 || b < -4 || b >= map.height + 4 || !solid(a, b) }
        for y in -4..<(map.height + 4) {
            for x in -4..<(map.width + 4) where solid(x, y) {
                if out(x, y - 1) { edges[Corner(x: x, y: y), default: []].append(Corner(x: x + 1, y: y)) }
                if out(x + 1, y) { edges[Corner(x: x + 1, y: y), default: []].append(Corner(x: x + 1, y: y + 1)) }
                if out(x, y + 1) { edges[Corner(x: x + 1, y: y + 1), default: []].append(Corner(x: x, y: y + 1)) }
                if out(x - 1, y) { edges[Corner(x: x, y: y + 1), default: []].append(Corner(x: x, y: y)) }
            }
        }
        let path = CGMutablePath()
        for start in edges.keys.sorted(by: { ($0.x, $0.y) < ($1.x, $1.y) }) {
            while let first = edges[start]?.first {
                var loop = [start], at = first, way = (at.x - start.x, at.y - start.y)
                edges[start]!.removeFirst()
                while at != start {
                    loop.append(at)
                    guard var ways = edges[at], !ways.isEmpty else { break }
                    // Two tiles that touch only at a corner stay two pieces: always keep to the left.
                    let turn = (-way.1, way.0)
                    let n = ways.firstIndex { ($0.x - at.x, $0.y - at.y) == turn } ?? 0, next = ways.remove(at: n)
                    edges[at] = ways
                    way = (next.x - at.x, next.y - at.y)
                    at = next
                }
                cut(loop, into: path, rough)
            }
        }
        return path
    }

    private static func cut(_ loop: [Corner], into path: CGMutablePath, _ rough: Double) {
        // Only the real corners.
        let n = loop.count
        let corners = loop.indices.filter { i in
            let a = loop[(i + n - 1) % n], b = loop[i], c = loop[(i + 1) % n]
            return (b.x - a.x, b.y - a.y) != (c.x - b.x, c.y - b.y)
        }.map { loop[$0] }
        var points: [CGPoint] = []
        for i in corners.indices {
            let a = corners[i], b = corners[(i + 1) % corners.count]
            let ax = Double(a.x) * tile, ay = Double(a.y) * tile, long = Double(abs(b.x - a.x) + abs(b.y - a.y)) * tile
            let dx = Double((b.x - a.x).signum()), dy = Double((b.y - a.y).signum())
            var dice = Dice(a.x * 7919 + a.y * 104729 + (dx == 0 ? 1 : 2))
            let top = dx < 0, side = dx == 0
            var t = (top ? 5 : 9 + dice.roll() * 7) * max(rough, 0.4)
            while t < long - 8 {
                let bulge = top ? 0 : side ? dice.roll(-3.5, 5) : dice.roll(2, 17)
                points.append(CGPoint(x: ax + dx * t + dy * bulge * rough, y: ay + dy * t - dx * bulge * rough))
                t += top ? 64 : side ? dice.roll(20, 44) : dice.roll(16, 34)
            }
            points.append(CGPoint(x: ax + dx * (long - 6 * max(rough, 0.4)), y: ay + dy * (long - 6 * max(rough, 0.4))))
        }
        path.addLines(between: points)
        path.closeSubpath()
    }

    // MARK: Painting

    /// The picture of a block of tiles, and where it goes. Nothing when the block is empty.
    func block(_ columns: Range<Int>, _ rows: Range<Int>, scale: Double) -> (image: CGImage, frame: CGRect)? {
        let columns = columns.clamped(to: 0..<map.width), rows = rows.clamped(to: 0..<map.height)
        let filled = rows.filter { y in
            columns.contains { x in
                switch map.tile(x, y) { case .air, .water, .lava, .wind, .crumble, .spring, .gate, .beatA, .beatB: false; default: true }
            }
        }
        guard let low = filled.first, let high = filled.last else { return nil }
        let t = Ground.tile
        let frame = CGRect(x: Double(columns.lowerBound) * t, y: Double(low) * t - 22, width: Double(columns.count) * t + 2, height: Double(high - low + 1) * t + 62)     // blocks overlap a little
        let c = Canvas(frame.width, frame.height, scale: scale, origin: CGPoint(x: -frame.minX, y: -frame.minY), world: frame.origin)
        hollows(c, columns)
        land(c, mass, frame)
        c.inside(mass) { for x in max(0, columns.lowerBound - 1)..<min(map.width, columns.upperBound + 1) { for y in max(0, low - 1)...min(map.height - 1, high + 1) where map.tile(x, y) == .timber { boards(c, x, y) } } }
        for s in shelves where s.x < columns.upperBound && s.x + s.count > columns.lowerBound && s.up > frame.minY - 64 && s.up < frame.maxY + 64 { cover(c, s) }
        for x in max(0, columns.lowerBound - 1)..<min(map.width, columns.upperBound + 1) {
            for y in max(0, low - 1)...min(map.height - 1, high + 1) { fixture(c, x, y) }
        }
        return (c.image, frame)
    }

    /// What shipwrights and carpenters have left: tarred boards, nailed to a frame.
    private func boards(_ c: Canvas, _ x: Int, _ y: Int, hiding: Set<Int> = []) {
        let t = Ground.tile, left = Double(x) * t, low = Double(y) * t, dim = mood == .day ? 0.0 : mood == .dusk ? 0.22 : 0.4
        let wood = Tone(0x4a2436, 0xa8643e).mixed(scheme.rock, dim), pale = wood.light.mixed(scheme.rockLight, 0.3)
        func timber(_ a: Int, _ b: Int) -> Bool { map.tile(min(max(a, 0), map.width - 1), b) == .timber || hiding.contains(b * map.width + a) }
        c.fill(CGRect(x: left - 12, y: low - 12, width: t + 24, height: t + 24), wood.dark)
        // A post or a trunk has its boards upright.
        func run(_ dx: Int, _ dy: Int, _ most: Int) -> Int { var n = 0; while n < most, timber(x + dx * (n + 1), y + dy * (n + 1)) { n += 1 }; return n }
        if run(-1, 0, 4) + run(1, 0, 4) < 3, run(0, 1, 5) + run(0, -1, 5) > 3 {
            for k in 0..<3 {
                var dice = Dice((y + k + x * 2) / 4 * 71 + x * 113 + k * 19)
                let w = t / 3, at = left + Double(k) * w, joint = (y + k + x * 2) % 4 == 0, tone = dice.roll()
                let board = CGRect(x: at + 1, y: low - (timber(x, y - 1) ? 0 : 12) + (joint ? 1.6 : 0), width: w - 2, height: t + (timber(x, y - 1) ? 0 : 12) + 12 - (joint ? 1.6 : 0))
                c.fill(board, wood.dark.mixed(wood.light, 0.5 + tone * 0.4))
                c.speckle(CGPath(rect: CGRect(x: at + w * 0.5, y: board.minY, width: w * 0.4, height: board.height), transform: nil), pale, 0.3 + tone * 0.35)
                if dice.roll() < 0.3 { c.line(ellipse(at + w * 0.45, low + 14 + dice.roll() * 36, 4, 7), wood.dark, 2) }
            }
            return
        }
        for k in 0..<3 {
            // Boards three tiles long, each row begun somewhere else.
            var dice = Dice((x + k + y * 2) / 3 * 57 + y * 131 + k * 17)
            let h = t / 3, at = low + Double(k) * h, start = (x + k + y * 2) % 3 == 0, tone = dice.roll()
            let board = CGRect(x: left - (timber(x - 1, y) ? 0 : 12) + (start ? 1.6 : 0), y: at + 1.4, width: t + (timber(x + 1, y) ? 0 : 12) + (timber(x - 1, y) ? 0 : 12) - (start ? 1.6 : 0), height: h - 2)
            c.fill(board, wood.dark.mixed(wood.light, 0.55 + tone * 0.35))
            c.speckle(CGPath(rect: CGRect(x: board.minX, y: at + h * 0.52, width: board.width, height: h * 0.4), transform: nil), pale, 0.3 + tone * 0.35)
            if start { c.fill(ellipse(left + 9, at + h / 2, 2), wood.dark) }
            if (x + k + y * 2) % 3 == 2 { c.fill(ellipse(left + t - 8, at + h / 2, 2), wood.dark) }
        }
        // A post wherever the wall ends.
        for (side, edge) in [(-1, left + 4), (1, left + t - 14)] where !timber(x + side, y) && !Ground.solid(map, veiled: true)(x + side, y) {
            c.form(CGPath(rect: CGRect(x: edge, y: low - 2, width: 10, height: t + 4), transform: nil), Tone(dark: wood.dark, light: pale), 3, 0)
        }
    }

    /// Inside of a secret hollow.
    private func hollows(_ c: Canvas, _ columns: Range<Int>) {
        let dark = scheme.rock.dark.mixed(Ink(0x0a0c20), 0.35)
        for x in columns { for y in 0..<map.height where map.tile(x, y) == .veil {
            c.fill(CGRect(x: Double(x) * 64 - 8, y: Double(y) * 64 - 8, width: 80, height: 80), dark)
        } }
    }

    private func land(_ c: Canvas, _ mass: CGPath, _ frame: CGRect) {
        let s = scheme
        c.form(mass, s.rock, 10, 8)
        c.inside(mass) {
            grainOfTheRock(c, frame)
            let ink = s.rock.dark.mixed(Ink(0x0b0f26), 0.3)
            c.speckle(CGPath(rect: frame, transform: nil), ink) { [self] x, y in
                let d = deepness(x / 64 - 0.5, y / 64 - 0.5)
                return d < 0.9 ? 0 : min(1, pow((d - 0.9) / 3.4, 1.1))
            }
        }
    }

    private func deepness(_ x: Double, _ y: Double) -> Double {
        let i = Int(x.rounded(.down)), j = Int(y.rounded(.down)), u = x - Double(i), v = y - Double(j)
        func at(_ a: Int, _ b: Int) -> Double { sheer[min(max(b, 0), map.height - 1) * map.width + min(max(a, 0), map.width - 1)] }
        return (at(i, j) * (1 - u) + at(i + 1, j) * u) * (1 - v) + (at(i, j + 1) * (1 - u) + at(i + 1, j + 1) * u) * v
    }

    /// Every land has its own stone.
    private func grainOfTheRock(_ c: Canvas, _ f: CGRect) {
        let s = scheme
        switch (realm, mood) {
        case (.ember, .day), (.ember, .dusk), (.ember, .night):
            // Bands of sediment.
            for k in Int(f.minY / 38) - 1...Int(f.maxY / 38) + 1 {
                var dice = Dice(k * 31 + 5)
                let y = Double(k) * 38 + dice.roll() * 12, h = 6 + dice.roll() * 12, up = dice.roll() * 6
                let xs = Array(stride(from: f.minX - 32, through: f.maxX + 32, by: 32))
                let band = polygon(xs.map { ($0, y + sin($0 * 0.012 + Double(k)) * up) } + xs.reversed().map { ($0, y + h + sin($0 * 0.014 + Double(k)) * up) })
                c.speckle(band, k % 2 == 0 ? s.rockLight : s.rock.dark, 0.62)
            }
        case (.sol, _), (.ember, .cave), (.palace, _):
            // Cut blocks.
            let w = realm == .palace ? 96.0 : 128, h = realm == .palace ? 48.0 : 64
            for j in Int(f.minY / h) - 1...Int(f.maxY / h) + 1 { for i in Int(f.minX / w) - 1...Int(f.maxX / w) + 1 {
                var dice = Dice(i * 971 + j * 131 + 9)
                let x = (Double(i) + (j & 1 == 0 ? 0 : 0.5)) * w, y = Double(j) * h, k = dice.roll()
                let stone = CGPath(rect: CGRect(x: x + 2, y: y + 2, width: w - 4, height: h - 4), transform: nil)
                if k > 0.62 { c.speckle(stone, s.rockLight, 0.2 + 0.3 * dice.roll()) } else if k < 0.25 { c.speckle(stone, s.rock.dark, 0.4) }
                c.line(stroke([(x, y), (x + w, y)]), s.rock.dark, 3)
                c.line(stroke([(x, y), (x, y + h)]), s.rock.dark, 3)
                c.speckle(CGPath(rect: CGRect(x: x + 3, y: y + h - 7, width: w - 6, height: 5), transform: nil), s.rockLight, 0.6)
                if k > 0.93, realm != .palace { carving(c, x + w / 2, y + h / 2 - 2, dice.pick(4)) }
            } }
        case (.mist, _):
            // Boulders packed in earth.
            for j in Int(f.minY / 52) - 1...Int(f.maxY / 52) + 1 { for i in Int(f.minX / 74) - 1...Int(f.maxX / 74) + 1 {
                var dice = Dice(i * 613 + j * 389 + 2)
                guard dice.roll() < 0.62 else { continue }
                let x = Double(i) * 74 + dice.roll() * 40, y = Double(j) * 52 + dice.roll() * 26, r = 13 + dice.roll() * 17
                let stone = P("M-1 .1 C-1 -.6 -.5 -.86 0 -.84 C.6 -.84 1 -.4 1 .16 C.9 .7 .4 .8 -.1 .78 C-.7 .78 -1 .6 -1 .1 Z").copyScaled(x: r * 1.3, y: r).placed(x, y, 1, turn: dice.roll(-0.4, 0.4))
                c.form(stone, Tone(dark: s.rock.dark, light: s.rock.light.mixed(s.rockLight, dice.roll() * 0.8)), r * 0.24, r * 0.2)
            } }
        case (.hush, _):
            // Slanted sheets of slate.
            let lean = 0.42
            for i in Int((f.minX - f.maxY * lean) / 58) - 2...Int((f.maxX - f.minY * lean) / 58) + 2 {
                var dice = Dice(i * 53 + 8)
                let x = Double(i) * 58 + dice.roll() * 24, w = 12 + dice.roll() * 24
                let p = { (o: Double, w: Double) in polygon([(x + o + f.minY * lean, f.minY), (x + o + w + f.minY * lean, f.minY), (x + o + w + f.maxY * lean, f.maxY), (x + o + f.maxY * lean, f.maxY)]) }
                c.speckle(p(0, w), s.rock.dark, 0.66)
                c.speckle(p(w, w * 0.6), s.rockLight, 0.5)
            }
        default:
            // Tall facets, as on a sandstone cliff.
            for i in Int(f.minX / 62) - 2...Int(f.maxX / 62) + 2 {
                var dice = Dice(i * 17 + 4)
                let x = Double(i) * 62 + dice.roll() * 26, w = 16 + dice.roll() * 24, a = dice.roll(-8, 8), b = dice.roll(-8, 8)
                c.fill(polygon([(x, f.maxY), (x + w, f.maxY), (x + w + a, f.minY), (x + b, f.minY)]), s.rock.dark.mixed(s.rock.light, 0.18))
                c.speckle(polygon([(x + w, f.maxY), (x + w * 1.7, f.maxY), (x + w * 1.7 + a, f.minY), (x + w + a, f.minY)]), s.rockLight, 0.52)
            }
        }
    }

    /// Small signs in the stone: an eye, the sun, a cat, waves.
    private func carving(_ c: Canvas, _ x: Double, _ y: Double, _ kind: Int) {
        let ink = scheme.rockLight.mixed(scheme.top.light, 0.4)
        switch kind {
        case 0: c.line(P("M-20 0 Q0 -18 20 0 Q0 14 -20 0 M-20 0 L-28 8").placed(x, y), ink, 3); c.fill(ellipse(x, y + 1, 5), ink)
        case 1: c.fill(ellipse(x, y, 7), ink); c.line(Motif.rays(8, x, y, from: 11, to: 18, width: 0.05), ink, 2.6)
        case 2: c.fill(P("M-14 14 C-16 0 -10 -6 -8 -8 L-10 -20 L-4 -14 L4 -14 L10 -20 L8 -8 C12 -4 14 4 13 14 Z").placed(x, y), ink)
        default: for k in 0..<3 { c.line(P("M-26 0 Q-19 -8 -13 0 Q-6 8 0 0 Q6 -8 13 0 Q19 8 26 0").placed(x, y + Double(k - 1) * 11), ink, 2.6) }
        }
    }

    /// Sand, grass or snow on a stretch of floor.
    private func cover(_ c: Canvas, _ shelf: Shelf) {
        let s = scheme, t = Ground.tile, up = shelf.up
        let a = Double(shelf.x) * t - (shelf.left ? 7 : 0), b = Double(shelf.x + shelf.count) * t + (shelf.right ? 7 : 0)
        var tone = shelf.ice ? Tone(dark: s.crumble.dark, light: s.crumble.light) : s.top
        if shelf.wet { tone = tone.mixed(s.water[2], 0.5) }
        if shelf.timber {
            // A rail along the deck.
            let wood = Tone(0x5c3340, 0xd09a62).mixed(s.rock, mood == .day ? 0 : 0.2)
            c.form(CGPath(rect: CGRect(x: a, y: up - 13, width: b - a, height: 13.6), transform: nil), shelf.wet ? wood.mixed(s.water[2], 0.5) : wood, 2, 5)
            return
        }
        func edge(_ thick: Double, _ drip: Double, _ seed: Int, inset: Double) -> CGPath {
            var dice = Dice(shelf.x * 41 + shelf.y * 17 + seed), points: [(Double, Double)] = []
            let round = shelf.left ? 6.0 : 0, end = shelf.right ? 6.0 : 0
            points.append((a + inset, up - round))
            if round > 0 { points.append((a + inset + 2, up - 2)) }
            points.append((a + inset + round + (round > 0 ? 3 : 0), up + 0.6))
            points.append((b - inset - end - (end > 0 ? 3 : 0), up + 0.6))
            if end > 0 { points.append((b - inset - 2, up - 2)) }
            points.append((b - inset, up - end))
            var x = b - inset - (end > 0 ? 3 : 0)
            points.append((x, up - thick * 0.7))
            while x > a + inset + 14 {
                x -= 9 + dice.roll() * 13
                points.append((max(x, a + inset + 2), up - thick - dice.roll() * drip))
            }
            points.append((a + inset + (round > 0 ? 3 : 0), up - thick * 0.7))
            return polygon(points)
        }
        let deep = shelf.ice ? 24.0 : realm == .hush ? 22 : 17, drip = Ground.rough(realm, mood) < 1 ? 1.0 : realm == .hush ? 17 : 12
        c.fill(edge(deep, drip, 1, inset: 0), tone.dark)
        let lit = edge(deep * 0.56, drip * 0.8, 2, inset: 0)
        c.fill(lit, tone.light)
        if shelf.ice {
            c.inside(lit) {
                for x in stride(from: a, to: b, by: 46) {
                    var dice = Dice(Int(x))
                    let w = 6 + dice.roll() * 12, o = dice.roll() * 24
                    c.fill(polygon([(x + o, up + 2), (x + o + w, up + 2), (x + o + w - 18, up - 34), (x + o - 18, up - 34)]), Ink(0xffffff, 0.75))
                }
            }
            c.line(stroke([(a + 6, up - 1.4), (b - 6, up - 1.4)]), Ink(0xffffff), 2.6)
        } else if !shelf.wet {
            c.shade(lit, tone.dark, from: CGPoint(x: 0, y: up - 3), to: CGPoint(x: 0, y: up - deep), peak: 0.5)
            trimmings(c, shelf)
        }
    }

    /// Tufts, shells and pebbles.
    private func trimmings(_ c: Canvas, _ shelf: Shelf) {
        let s = scheme
        for i in 0..<shelf.count {
            var dice = Dice((shelf.x + i) * 271 + shelf.y * 67 + 3)
            guard dice.roll() < 0.42, map.tile(shelf.x + i, shelf.y + 1) == .air || map.tile(shelf.x + i, shelf.y + 1) == .veil else { continue }
            let x = (Double(shelf.x + i) + 0.2 + 0.6 * dice.roll()) * 64, k = 0.6 + dice.roll() * 0.5, kind = dice.roll()
            switch realm {
            case .palace: continue
            case .hush:
                c.form(P("M-22 2 C-16 -10 -4 -14 6 -11 C16 -8 22 -2 24 2 Z").placed(x, shelf.up, k), s.top, 3, 3)
            case .coral where kind < 0.24:
                c.form(P("M0 1 C-12 0 -14 -10 -10 -14 C-6 -18 6 -18 10 -14 C14 -10 12 0 0 1 Z").placed(x, shelf.up, k), Tone(dark: s.accent.dark, light: s.accent.light.mixed(s.top.light, 0.4)), 3, 2)
                for a in [-6.0, 0, 6] { c.line(stroke([(x, shelf.up), (x + a * k, shelf.up + 13 * k)]), s.top.light, 1.4) }
            case .sol where kind < 0.5, .ember where kind < 0.5:
                c.form(P("M-16 2 C-16 -8 -8 -13 2 -12 C12 -11 17 -5 16 2 Z").placed(x, shelf.up, k), Tone(dark: s.rock.dark, light: s.rockLight), 4, 3)
            default:
                let tone = realm == .mist ? Tone(dark: s.top.dark, light: s.top.light) : s.leaf
                for q in -3...3 {
                    let v = Double(q)
                    c.form(P("M\(v * 3 - 2.4) 2 Q\(v * 5.6) -11 \(v * 10) \(-20 + abs(v) * 3.4) Q\(v * 7 + 1.6) -9 \(v * 3 + 2.4) 2 Z").placed(x, shelf.up, k), tone, 1.6, 2.2)
                }
                if realm == .mist, kind > 0.7 {
                    for (dx, h) in [(-7.0, 21.0), (6, 27)] { c.fill(ellipse(x + dx * k, shelf.up + h * k, 3.6 * k), kind > 0.85 ? s.accent.light : Ink(0xfff6dc)) }
                }
            }
        }
    }

    /// Whatever people have built: planks, ladders and spikes.
    private func fixture(_ c: Canvas, _ x: Int, _ y: Int) {
        let t = Ground.tile, left = Double(x) * t, low = Double(y) * t
        let wood = Tone(dark: PropArt.wood.dark.mixed(scheme.rock.dark, 0.25), light: PropArt.wood.light.mixed(scheme.rockLight, 0.25))
        switch map.tile(x, y) {
        case .plank:
            var dice = Dice(x * 7 + y)
            let first = map.tile(x - 1, y) != .plank, last = map.tile(x + 1, y) != .plank
            // Piles, if there is water to stand in.
            var down = y - 1
            while down > 0, map.tile(x, down) == .air { down -= 1 }
            if map.tile(x, down) == .water, first || last || x % 4 == 0 {
                let px = first ? left + 14 : last ? left + 50 : left + 32
                while down > 0, map.tile(x, down) == .water { down -= 1 }
                let bed = map.tile(x, down) == .water ? -20 : Double(down + 1) * t - 12
                c.form(CGPath(rect: CGRect(x: px - 7, y: bed, width: 14, height: low + 50 - bed), transform: nil), wood.mixed(scheme.water[2], 0.25), 4, 0)
            } else if first || last {
                let q = first ? left + 12 : left + 52, side = first ? 1.0 : -1.0
                c.form(polygon([(q - 7 * side, low + 46), (q + 9 * side, low + 46), (q + 24 * side, low + 24), (q + 14 * side, low + 22)]), wood, 2.4, 1.6)
            }
            c.form(CGPath(rect: CGRect(x: left - (first ? 5 : 0), y: low + 44 - dice.roll() * 2, width: t + (first ? 5 : 0) + (last ? 5 : 0), height: 19 + dice.roll()), transform: nil), wood, 2, 3)
            for q in [0.0, 32] {
                c.form(rounded(left + q + 0.8 - (first && q == 0 ? 5 : 0), low + 51, 30.4 + (first && q == 0 ? 5 : 0) + (last && q == 32 ? 5 : 0), 13, 2.4),
                       Tone(dark: wood.dark.mixed(wood.light, 0.3), light: wood.light.mixed(Ink(0xfff0d0), 0.12 + dice.roll() * 0.25)), 2, 2)
            }
            for q in [6.0, 38] { c.fill(ellipse(left + q, low + 57.5, 1.7), wood.dark) }
        case .ladder:
            let top = map.tile(x, y + 1) != .ladder
            for dx in [15.0, 49] { c.form(rounded(left + dx - 4, low - 4, 8, t + (top ? 14 : 8), 3), wood, 2.4, 0) }
            for dy in [10.0, 32, 54] { c.form(rounded(left + 13, low + dy - 3.4, 38, 7, 3), Tone(dark: wood.dark, light: wood.light.mixed(Ink(0xfff0d0), 0.25)), 1.6, 1.8) }
        case .spikes, .fangs:
            let hanging = map.tile(x, y) == .fangs
            for k in 0..<3 {
                var dice = Dice(x * 13 + k)
                let mid = left + 11 + Double(k) * 21, h = (hanging ? 44 : 32) + dice.roll() * 9, lean = dice.roll(-3, 3)
                let p = hanging ? polygon([(mid - 11, low + 66), (mid + 11, low + 66), (mid + lean, low + 64 - h)]) : polygon([(mid - 11, low - 3), (mid + 11, low - 3), (mid + lean, low + h)])
                c.form(p, Tone(0x6a2438, 0xfff0d6), 5, hanging ? 0 : 2)
                c.inside(p) { c.fill(CGRect(x: mid - 14, y: hanging ? low + 64 - h - 1 : low + h - 12, width: 28, height: 13), Ink(0xe2452b)) }
            }
        default: break
        }
    }

    // MARK: False walls

    /// Every secret hollow, with the wall that hides it.
    func veils(scale: Double) -> [(image: CGImage, frame: CGRect, tiles: Set<Int>)] {
        var left = Set(map.tiles.indices.filter { map.tiles[$0] == .veil }), found: [(CGImage, CGRect, Set<Int>)] = []
        guard !left.isEmpty else { return [] }
        let whole = Ground.outline(map, Ground.solid(map, veiled: true), rough: Ground.rough(realm, mood))
        while let start = left.min() {
            var tiles: Set<Int> = [start], queue = [start]
            left.remove(start)
            while let i = queue.popLast() {
                for j in [i - 1, i + 1, i - map.width, i + map.width] where left.contains(j) { left.remove(j); tiles.insert(j); queue.append(j) }
            }
            let xs = tiles.map { $0 % map.width }, ys = tiles.map { $0 / map.width }
            // It reaches down a little further than the hollow, over the grass on the floor inside.
            let under = 36.0, wide = Double(xs.max()! - xs.min()! + 1) * 64
            let frame = CGRect(x: Double(xs.min()!) * 64 - 12, y: Double(ys.min()!) * 64 - under, width: wide + 24, height: Double(ys.max()! - ys.min()! + 1) * 64 + 12 + under)
            let c = Canvas(frame.width, frame.height, scale: scale, origin: CGPoint(x: -frame.minX, y: -frame.minY), world: frame.origin)
            let reach = CGPath(rect: CGRect(x: frame.minX, y: frame.minY + under - 12, width: frame.width, height: frame.height), transform: nil).joined(CGPath(rect: CGRect(x: frame.minX + 12, y: frame.minY, width: wide, height: under), transform: nil))
            c.inside(reach) { land(c, whole, frame) }
            // In a wooden wall it is made of boards as well.
            if tiles.contains(where: { i in [i - 1, i + 1, i - map.width, i + map.width].contains { map.tiles.indices.contains($0) && map.tiles[$0] == .timber } }) {
                let floor = tiles.map { $0 - map.width }.filter { $0 >= 0 && map.tiles[$0] == .timber }
                c.inside(reach) { c.inside(whole) { for i in tiles.sorted() + floor.sorted() { boards(c, i % map.width, i / map.width, hiding: tiles) } } }
            }
            // A crack, for those who look closely.
            let x = frame.minX + 40, y = frame.midY + 24
            c.line(stroke([(x, y + 22), (x + 9, y + 4), (x - 2, y - 10), (x + 8, y - 30)]), scheme.rock.dark, 3)
            c.line(stroke([(x + 9, y + 4), (x + 24, y - 2)]), scheme.rock.dark, 2.4)
            found.append((c.image, frame, tiles))
        }
        return found
    }
}
