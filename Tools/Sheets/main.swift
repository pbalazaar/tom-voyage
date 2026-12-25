// Paints parts of the game to a PNG, to judge the art without starting the app.
//
//     Tools/sheets.sh hero out.png
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func save(_ image: CGImage, _ path: String) {
    let to = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(to, image, nil)
    CGImageDestinationFinalize(to)
}

/// Lays pictures out in rows on one colour.
func contact(_ pictures: [CGImage], across: Int, back: Ink) -> CGImage {
    let w = pictures.map(\.width).max()!, h = pictures.map(\.height).max()!, down = (pictures.count + across - 1) / across
    let c = Canvas(Double(w * across), Double(h * down), scale: 1)
    c.fill(c.bounds, back)
    for (i, p) in pictures.enumerated() {
        c.g.draw(p, in: CGRect(x: i % across * w + (w - p.width) / 2, y: (down - 1 - i / across) * h + (h - p.height) / 2, width: p.width, height: p.height))
    }
    return c.image
}

/// A landscape as it looks behind a level, with the camera some way along.
func view(_ realm: Realm, _ mood: Mood, _ scale: Double, camera: Double = 700) -> Canvas {
    let w = 1560.0, h = 720.0, horizon = 300.0, c = Canvas(w, h, scale: scale)
    c.g.draw(Backdrop.sky(realm, mood, w, h, horizon: horizon, scale: scale), in: c.bounds)
    for s in Backdrop.strips(realm, mood, scale: scale) {
        var x = -(camera * s.depth).truncatingRemainder(dividingBy: Backdrop.wide)
        c.fill(CGRect(x: 0, y: 0, width: w, height: max(0, horizon + s.low + 1)), s.under)
        while x < w { c.g.draw(s.image, in: CGRect(x: x, y: horizon + s.low, width: s.size.width, height: s.size.height)); x += Backdrop.wide }
    }
    return c
}

/// Part of a level the way the game shows it, without anything moving.
func scene(_ level: Level, from left: Double, tiles: Double, scale: Double, low: Double = 0, high: Double? = nil) -> CGImage {
    let map = level.map, g = Ground(map, level.realm, level.mood), t = 64.0, s = g.scheme
    let w = tiles * t, h = (high ?? Double(map.height)) * t
    let c = Canvas(w, h, scale: scale, origin: CGPoint(x: -left * t, y: -low * t)), x0 = left * t, y0 = low * t, horizon = y0 + h * 0.42
    c.g.draw(Backdrop.sky(level.realm, level.mood, w, h, horizon: h * 0.42, scale: scale), in: c.bounds)
    for strip in Backdrop.strips(level.realm, level.mood, scale: scale) {
        c.fill(CGRect(x: x0, y: y0, width: w, height: max(0, horizon + strip.low + 1 - y0)), strip.under)
        var x = x0 - (x0 * strip.depth).truncatingRemainder(dividingBy: Backdrop.wide)
        while x < x0 + w { c.g.draw(strip.image, in: CGRect(x: x, y: horizon + strip.low, width: strip.size.width, height: strip.size.height)); x += Backdrop.wide }
    }
    func put(_ i: CGImage, _ x: Double, _ y: Double, _ size: CGSize, _ foot: CGPoint) { c.g.draw(i, in: CGRect(x: x - foot.x, y: y - foot.y, width: size.width, height: size.height)) }
    func put(_ i: CGImage, _ x: Double, _ y: Double) { let w = Double(i.width) / scale, h = Double(i.height) / scale; c.g.draw(i, in: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h)) }
    for d in DecorArt.furnish(g) where d.x > x0 - 200 && d.x < x0 + w + 200 { put(DecorArt.paint(level.realm, level.mood, d.kind, scale: scale), d.x, d.y, DecorArt.size, DecorArt.foot) }
    for x in stride(from: Int(left) / 12 * 12, to: Int(left + tiles) + 1, by: 12) { if let b = g.block(x..<(x + 12), 0..<map.height, scale: scale) { c.g.draw(b.image, in: b.frame) } }
    for (i, at) in map.ledgeCells.enumerated() { put(PropArt.ledge(level.realm, i, scale), Double(at.x) * t, Double(at.y) * t, CGSize(width: 72, height: 72), CGPoint(x: 4, y: 4)) }
    let stage = Stage(map)
    for r in stage.ropes { put(PropArt.rope(r.length * t, level.realm, scale), r.anchor.x * t, r.anchor.y * t, CGSize(width: 56, height: r.length * t + 24), CGPoint(x: 28, y: r.length * t + 10)) }
    for hub in stage.hubs {
        put(PropArt.stand(level.realm, scale), hub.x * t, hub.y * t, CGSize(width: 330, height: 470), CGPoint(x: 165, y: 452))
        put(PropArt.wheel(level.realm, scale), hub.x * t, hub.y * t)
    }
    for l in stage.lifts {
        let x = (l.p.x + 1.5) * t, y = l.p.y * t
        switch l.way {
        case .line: put(PropArt.lift(level.realm, 1, scale), x, y, CGSize(width: 224, height: 64), CGPoint(x: 112, y: 48))
        case .wheel: put(PropArt.seat(level.realm, scale), x, y, CGSize(width: 216, height: 60), CGPoint(x: 108, y: 42))
        case .ride(let until):
            if [.ember, .hush].contains(level.realm) { c.line(stroke([(l.home.x * t, y + 301), ((until + 3) * t, y + 301)]), Ink(0x20183c), 4) }
            put(PropArt.carriage(level.realm, 1, scale), x, y, PropArt.carriageSize, PropArt.carriageFoot)
        }
    }
    for g in map.gates { put(PropArt.gate(g.high, scale), (Double(g.x) + 0.5) * t, Double(g.y) * t, CGSize(width: 84, height: Double(g.high) * t + 14), CGPoint(x: 42, y: 5)) }
    for (x, y) in (0..<map.height).flatMap({ y in (0..<map.width).map { ($0, y) } }) where [.beatA, .beatB].contains(map.tile(x, y)) {
        put(PropArt.block(sun: map.tile(x, y) == .beatA, there: stage.whole(x, y), scale), Double(x) * t, Double(y) * t, CGSize(width: 72, height: 72), CGPoint(x: 4, y: 4))
    }
    for (x, y) in (0..<map.height).flatMap({ y in (0..<map.width).map { ($0, y) } }) where map.tile(x, y) == .spring {
        put(PropArt.spring(level.realm, pressed: false, scale), (Double(x) + 0.5) * t, Double(y) * t, CGSize(width: 104, height: 76), CGPoint(x: 52, y: 4))
    }
    for p in map.pickups { put(p.kind == .coin ? PropArt.coin(0, scale) : p.kind == .star ? PropArt.star(scale) : p.kind == .key ? PropArt.key(scale) : PropArt.heart(scale), p.p.x * t, p.p.y * t) }
    for p in stage.flags { put(PropArt.flag(1, raised: false, scale), p.x * t, p.y * t, CGSize(width: 96, height: 136), CGPoint(x: 18, y: 6)) }
    for p in stage.postcards { put(PropArt.sign(scale), p.x * t, p.y * t, CGSize(width: 84, height: 92), CGPoint(x: 42, y: 6)) }
    if let e = stage.exit { map.first("E") != nil ? put(PropArt.balloon(scale), e.x * t, e.y * t, CGSize(width: 216, height: 366), CGPoint(x: 108, y: 6)) : put(PropArt.ray(scale), e.x * t, e.y * t, CGSize(width: 160, height: 160), CGPoint(x: 80, y: 8)) }
    for f in stage.foes { put(FoeArt.paint(FoeArt.skin(f.kind, level.realm), 0, facing: f.facing, scale: scale), f.p.x * t, f.p.y * t, FoeArt.size, FoeArt.feet) }
    put(HeroArt.paint("idle", 0, facing: 1, scale: scale, loose: true), stage.hero.p.x * t, stage.hero.p.y * t, HeroArt.size, HeroArt.feet)
    for (tile, lava) in [(Tile.water, false), (.lava, true)] {
        for x in Int(left)..<min(map.width, Int(left + tiles) + 1) {
            guard let top = (0..<map.height).last(where: { map.tile(x, $0) == tile }) else { continue }
            let high = Double(top + 1) * t - 12
            c.inside(CGPath(rect: CGRect(x: Double(x) * t, y: 0, width: t, height: high + 12), transform: nil)) {
                for y in 0...top where map.tile(x, y) == tile {
                    c.inside(CGPath(rect: CGRect(x: Double(x) * t, y: Double(y) * t, width: t, height: t), transform: nil)) {
                        c.g.draw(WaterArt.body(high, s, lava: lava, scale: scale), in: CGRect(x: Double(x / 4 * 4) * t, y: 0, width: 256, height: high))
                        c.g.draw(WaterArt.surface(s, lava: lava, scale: scale, back: false), in: CGRect(x: Double(x / 4 * 4) * t, y: high - 20, width: 256, height: 40))
                    }
                }
            }
        }
    }
    c.paper()
    return c.image
}

/// The app icon: Tom in front of his sun. The Mac wants its own margins and corners.
func icon(_ side: Double, mac: Bool) -> CGImage {
    let s = Scheme.of(.coral, .day), c = Canvas(1024, 1024, scale: side / 1024, speck: max(1, Int((side / 340).rounded())))
    let frame = mac ? CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 186, cornerHeight: 186, transform: nil) : CGPath(rect: c.bounds, transform: nil)
    c.inside(frame) {
        c.bands([s.sky[0], s.sky[1], s.sky[2], s.sky[3]], in: c.bounds)
        c.speckle(Motif.rays(22, 512, 500, from: 200, to: 900), Ink(0xfdf0cf), 0.42)
        for (r, d) in [(440.0, 0.4), (404, 0.7)] { c.speckle(ellipse(512, 500, r), s.halo, d) }
        c.fill(ellipse(512, 500, 368), s.sun.light)
        c.shade(ellipse(512, 500, 368), s.sun.dark, from: CGPoint(x: 0, y: 560), to: CGPoint(x: 0, y: 60))
        HeroArt.paint("idle", 0, on: c, at: mac ? 470 : 450, mac ? -330 : -450, size: mac ? 12.4 : 14.6)
    }
    return c.image
}

let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count >= 2 else { print("usage: sheets <what> <file.png>"); exit(1) }
switch arguments[0] {
case "hero":
    let all = HeroArt.frames.flatMap { name, n in (0..<n).map { HeroArt.paint(name, $0, facing: 1, scale: 1.6, loose: true) } }
    save(contact(all, across: 9, back: Ink(0x7cc0b0)), arguments[1])
case "tom":
    save(contact([HeroArt.paint("idle", 0, facing: 1, scale: 5, loose: true), HeroArt.paint("run", 1, facing: 1, scale: 5, loose: true)], across: 2, back: Ink(0x7cc0b0)), arguments[1])
case "foes":
    let all = FoeArt.Skin.allCases.flatMap { s in (0..<FoeArt.frames(s)).map { FoeArt.paint(s, $0, facing: 1, scale: 1.5) } }
    save(contact(all, across: 10, back: Ink(0x9fc9b8)), arguments[1])
case "props":
    let k = 1.4
    var all = (0..<6).map { PropArt.coin($0, k) } + [PropArt.star(k), PropArt.star(k, found: false), PropArt.heart(k), PropArt.heart(k, full: false)]
    all += [PropArt.flag(0, raised: false, k), PropArt.flag(1, raised: true, k), PropArt.sign(k), PropArt.balloon(k * 0.6), PropArt.ray(k)]
    all += [Realm.coral, .mist].flatMap { [PropArt.spring($0, pressed: false, k), PropArt.spring($0, pressed: true, k)] }
    all += [.coral, .ember, .mist, .hush, .sol].map { PropArt.lift($0, 1, k) }
    all += [PropArt.rope(150, .coral, k), PropArt.rope(150, .mist, k)] + [.ember, .hush, .sol, .mist].map { PropArt.ledge($0, 3, k) }
    all += [PropArt.bubble(9, k), PropArt.spit(k), PropArt.feather(k), PropArt.feather(k, golden: true), PropArt.puff(1, Tone(0xd9b98a, 0xfff3d0), k)]
    save(contact(all, across: 8, back: Ink(0x9fc9b8)), arguments[1])
case "pavo":
    var all = PavoArt.Look.allCases.map { PavoArt.paint($0, facing: 1, scale: 1.4) }
    all += [PavoArt.paint(.stuck1, facing: -1, scale: 1.4), PavoArt.fan(golden: 5, scale: 0.9)]
    save(contact(all, across: 5, back: Ink(0x9fc9b8)), arguments[1])
case "views":
    let places = Realm.allCases.dropLast().flatMap { r in [Mood.day, .dusk, .cave, .night].map { (r, $0) } }
    save(contact(places.map { view($0.0, $0.1, 0.36).image }, across: 4, back: Ink(0x000000)), arguments[1])
case "scene":       // scene out.png <level> <left> <tiles> <scale> [low] [high]
    let n = arguments.dropFirst(2).compactMap(Double.init)
    save(scene(Atlas.levels[Int(n[0])], from: n[1], tiles: n[2], scale: n[3], low: n.count > 4 ? n[4] : 0, high: n.count > 5 ? n[5] : nil), arguments[1])
case "level":       // level out.png <level> <tiles in a row> <scale>: all of it, in rows
    let n = arguments.dropFirst(2).compactMap(Double.init), map = Atlas.levels[Int(n[0])].map
    let rows = map.tall ? [scene(Atlas.levels[Int(n[0])], from: 0, tiles: Double(map.width), scale: n[2])]
        : stride(from: 0, to: Double(map.width), by: n[1]).map { scene(Atlas.levels[Int(n[0])], from: $0, tiles: min(n[1], Double(map.width) - $0), scale: n[2]) }
    save(contact(rows, across: 1, back: Ink(0x000000)), arguments[1])
case "machines":
    let k = 0.9, realms: [Realm] = [.coral, .ember, .mist, .hush, .sol]
    var all = [PropArt.key(k * 2), PropArt.gate(5, k), PropArt.block(sun: true, there: true, k * 2), PropArt.block(sun: false, there: true, k * 2), PropArt.block(sun: true, there: false, k * 2), PropArt.block(sun: false, there: false, k * 2)]
    all += [Realm.coral, .ember, .hush, .sol].map { PropArt.carriage($0, 1, k) } + realms.map { PropArt.seat($0, k) } + [Realm.coral, .mist, .sol].map { PropArt.wheel($0, k * 0.6) } + [PropArt.stand(.coral, k * 0.7)]
    all += [FoeArt.Skin.boulder, .snowball].flatMap { s in [0, 3].map { FoeArt.paint(s, $0, facing: -1, scale: k * 1.6) } }
    all += [PropArt.bank(Scheme.of(.hush, .day).dust, 0, k * 0.36), PropArt.bank(Scheme.of(.sol, .dusk).dust, 1, k * 0.36)]
    save(contact(all, across: 7, back: Ink(0x7fa9a0)), arguments[1])
case "icons":       // icons <folder>
    save(icon(1024, mac: false).withoutAlpha, arguments[1] + "/ios.png")
    let mac = icon(1024, mac: true)
    for side in [16, 32, 64, 128, 256, 512, 1024] {     // small ones are scaled down, so the grain turns into tone
        let c = Canvas(Double(side), Double(side), scale: 1)
        c.g.interpolationQuality = .high
        c.g.draw(mac, in: c.bounds)
        save(c.image, arguments[1] + "/mac-\(side).png")
    }
default: print("unknown sheet \(arguments[0])"); exit(1)
}

extension CGImage {
    /// The App Store does not take icons with transparency.
    var withoutAlpha: CGImage {
        let g = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        g.draw(self, in: CGRect(x: 0, y: 0, width: width, height: height))
        return g.makeImage()!
    }
}
