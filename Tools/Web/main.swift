// Makes what the web version loads: pictures, words and scenery, all with the game's own code.
//
//     web <folder> [pictures] [levels <from> <to>]        see Tools/web.sh
//
// The scenes of the game are put together one after the other, out of sight. Whatever they ask for is kept, so nothing
// has to be listed by hand. The privacy of some of their parts is lifted by Tools/web.sh for that.
import AppKit
import CoreText
import Metal
import SpriteKit

setvbuf(stdout, nil, _IOLBF, 0)
let words = CommandLine.arguments, folder = words[1], paint = Paint.shared
let began = Date()
func say(_ s: String) { print(String(format: "%5.1f s  ", -began.timeIntervalSinceNow) + s) }
func spin(_ s: Double) { RunLoop.main.run(until: Date(timeIntervalSinceNow: s)) }

// MARK: Words

/// A label as a picture in white, and where that lies as seen from the label's position.
struct Word { var image: CGImage, left: Double, bottom: Double, frame: CGRect }

@MainActor
final class Scribe {
    private let device = MTLCreateSystemDefaultDevice()!
    private lazy var queue = device.makeCommandQueue()!
    private lazy var renderer = SKRenderer(device: device)

    func picture(of l: SKLabelNode) -> Word {
        // Twice as large, like all the pictures.
        let big = SKLabelNode(fontNamed: l.fontName)
        big.text = l.text
        big.fontSize = l.fontSize * 2
        big.fontColor = .white
        big.horizontalAlignmentMode = l.horizontalAlignmentMode
        big.verticalAlignmentMode = l.verticalAlignmentMode
        if l.numberOfLines == 0 { big.numberOfLines = 0; big.preferredMaxLayoutWidth = l.preferredMaxLayoutWidth * 2; big.lineBreakMode = .byWordWrapping }
        let f = big.frame, x = Int(f.minX.rounded(.down)) - 20, y = Int(f.minY.rounded(.down)) - 20, w = Int(f.width.rounded(.up)) + 40, h = Int(f.height.rounded(.up)) + 40
        big.position = CGPoint(x: -x, y: -y)
        let scene = SKScene(size: CGSize(width: w, height: h))
        scene.backgroundColor = .clear
        scene.addChild(big)
        renderer.scene = scene
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .shared
        let sheet = device.makeTexture(descriptor: d)!, pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = sheet
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        renderer.update(atTime: 1)
        let b = queue.makeCommandBuffer()!
        renderer.render(withViewport: CGRect(x: 0, y: 0, width: w, height: h), commandBuffer: b, renderPassDescriptor: pass)
        b.commit()
        b.waitUntilCompleted()
        let g = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                          bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        sheet.getBytes(g.data!, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        let cut = Cut(g.makeImage()!)
        return Word(image: cut.image, left: Double(cut.x + x) / 2, bottom: Double(h - cut.y - cut.image.height + y) / 2, frame: l.frame)
    }
}

let fonts = [Lettering.heavy: "heavy", Lettering.bold: "bold", Lettering.plain: "plain"]

/// The name under which the web version asks for a label.
@MainActor func name(_ l: SKLabelNode) -> String {
    let across = [SKLabelHorizontalAlignmentMode.left: "left", .center: "center", .right: "right"][l.horizontalAlignmentMode]!
    let up = [SKLabelVerticalAlignmentMode.baseline: "baseline", .center: "center", .top: "top"][l.verticalAlignmentMode]!
    // The label only remembers its size roughly.
    let size = (Double(l.fontSize) * 100).rounded() / 100
    return "\(fonts[l.fontName!]!) \(size) \(across) \(up) \(l.numberOfLines == 0 ? l.preferredMaxLayoutWidth : 0) \(l.text!)"
}

/// Texts that change all the time are put together from single characters.
let digits = "0123456789/: of"
func counts(_ t: String) -> Bool { t.contains(where: \.isNumber) && t.allSatisfy { digits.contains($0) } }

// MARK: Going through the game

@MainActor
final class Journey {
    let scribe = Scribe()
    var written: [String: (word: Word, users: Set<String>)] = [:]
    /// Fonts for numbers: name and size.
    var numbers: Set<String> = []

    /// Looks at the labels that were made since the last time.
    func harvest() {
        for l in paint.labels where !(l.text ?? "").isEmpty {
            if counts(l.text!) { numbers.insert("\(l.fontName!) \(l.fontSize)"); continue }
            let key = name(l)
            if written[key] == nil { written[key] = (scribe.picture(of: l), []) }
            written[key]!.users.insert(paint.user)
        }
        paint.labels = []
    }

    static let shapes = [(1150, 862), (1152, 720), (1280, 720), (1440, 720), (1560, 720), (1728, 720)].map { CGSize(width: $0.0, height: $0.1) }

    func menus() {
        let progress = Progress.shared
        func open(_ who: String, _ s: PosterScene, _ size: CGSize = CGSize(width: 1280, height: 720)) {
            paint.user = who
            s.size = size
            s.rebuild()
            paint.queue.sync(flags: .barrier) {}
            spin(0.05)
            harvest()
        }
        for key in ["levels", "coins", "everything"] { UserDefaults.standard.removeObject(forKey: key) }
        func wall() {
            let g = GalleryScene()
            open("wall", g)
            for _ in 0..<Atlas.levels.count { g.key(.left) }
            for _ in 0..<Atlas.levels.count { g.key(.right) }
            harvest()
        }
        open("title", TitleScene())
        extras()
        // The poster wall before the journey, with every ticket, on the way, and at the end.
        wall()
        progress.everything = true
        wall()
        progress.everything = false
        for l in Atlas.levels { if l.id == 4 || l.id == 23 { wall() }; progress.finish(l.id, stars: [true, l.id % 2 == 0, l.id % 3 == 0], coins: 1, time: 40) }
        wall()
        open("title", TitleScene())
        for size in Journey.shapes {
            open("title", TitleScene(), size)
            open("wall", GalleryScene(), size)
            if size.width == 1440 || size.width == 1728 { continue }
            for ending in [false, true] { for page in 0..<3 { open("story", StoryScene(ending: ending, page: page), size) } }
        }
    }

    /// What only the web needs: the paper that otherwise lies on the large pictures, as a tile, and two more signs for buttons.
    func extras() {
        _ = paint.texture("paper") {
            let side = (Double(Grain.side * Canvas.speck($0)) - 0.01) / $0, c = Canvas(side, side, scale: $0), all = CGPath(rect: c.bounds.insetBy(dx: -8, dy: -8), transform: nil)
            c.speckle(all, Ink(0x5a3c28, 0.10), 0.3)
            c.speckle(all.moved(3, 5), Ink(0xfff5d7, 0.10), 0.18)
            return c.image
        }
        _ = Icon.node("haptics")
        _ = paint.texture("icon full 30.0 1.0") {
            let c = Canvas(42, 42, scale: $0, origin: CGPoint(x: 21, y: 21))
            c.line(P("M-12 -5 L-12 -12 L-5 -12 M5 -12 L12 -12 L12 -5 M12 5 L12 12 L5 12 M-5 12 L-12 12 L-12 5"), Ink(0xfff6dc), 3.4)
            return c.image
        }
    }

    func level(_ l: Level) {
        paint.user = "\(l.realm) \(l.id)"
        let s = PlayScene(l)
        s.size = CGSize(width: 1280, height: 720)
        s.rebuild()
        while s.ground == nil { spin(0.004) }
        // Everything that can happen.
        let p = s.stage.hero.p
        if !s.flags.isEmpty { s.stage.flag = 0 }
        var all: [Event] = [.jump(p), .airJump(p), .land(p, 20), .stomp(p), .clang(p), .coin(p), .star(p), .heart(p), .flag(p), .breath(p), .hurt(p), .lost(p), .respawn(p), .splash(p, 9),
                            .stroke(p), .release(p), .crumble(p), .shatter(p), .splat(p), .key(p), .gates, .chase]
        if s.stage.boss != nil { all += [.bossFan(p), .bossRise(p), .bossLand(p), .bossHit(p, 1), .bossBeaten(p)] }
        if let k = s.springs.keys.first { all.append(.spring(Vec(x: Double(k.x) + 0.5, y: Double(k.y) + 0.6))) }
        for e in all { s.react(e) }
        if l.map.tiles.contains(where: { $0 == .beatA || $0 == .beatB }) { for sun in [true, false] { for there in [true, false] { _ = paint.texture("block \(sun) \(there)") { PropArt.block(sun: sun, there: there, $0) } } } }
        if !s.stage.bubbles.isEmpty { for r in [5.0, 8, 11] { _ = paint.texture("bubble \(r)") { PropArt.bubble(r, $0) } } }
        s.stage.shots = [Shot(kind: .spit, p: p, v: Vec()), Shot(kind: .feather, p: p, v: Vec())]
        s.show(Pad(), 0.01)
        var full = s.stage
        full.hero.hearts = 0
        full.taken = full.taken.map { _ in true }
        s.hud.update(full, 0, card: nil)
        for d in [Controls.Device.touch, .keys, .pad] {
            Controls.shared.use(d)
            for c in l.cards { s.hud.update(s.stage, 0, card: nil); s.hud.update(s.stage, 0, card: c) }
        }
        Controls.shared.use(.keys)
        s.pauseGame()
        s.results([true, false, true], 3, 61)
        s.react(.won(p))
        harvest()
        s.removeAllChildren()
    }
}

// MARK: What goes where

/// The file a picture belongs in, by who asked for it. Creatures have their own, so that a level only loads those that live there.
func home(_ users: Set<String>, _ key: String) -> String {
    let part = key.split(separator: " ")
    if part[0] == "foe" || part[0] == "pavo" || part[0] == "fan" { return "foe-\(part[0] == "foe" ? String(part[1]) : "pavo")" }
    if users.contains("title") { return "start" }
    if users == ["story"] { return "story" }
    let levels = users.filter { $0.contains(" ") }, realms = Set(levels.map { $0.split(separator: " ")[0] })
    if levels.isEmpty { return "wall" }
    if users.count > levels.count || realms.count > 1 { return "base" }
    return levels.count > 1 ? "land-\(realms.first!)" : "level-\(levels.first!.split(separator: " ")[1])"
}

/// Laid side by side without a seam.
func tiled(_ key: String) -> Bool { ["crest ", "draught ", "lava ", "grain", "paper"].contains { key.hasPrefix($0) } }
/// Files of their own: what is painted anew for every shape of window, and the tickets, which have to be there first.
func whole(_ key: String) -> Bool { ["title ", "wall ", "story ", "ticket "].contains { key.hasPrefix($0) } }
/// "title 1280.0 720.0" becomes title-1280x720.
func file(_ key: String) -> String {
    let part = key.split(separator: " ").map { $0.hasSuffix(".0") ? String($0.dropLast(2)) : String($0) }
    return key.hasPrefix("ticket ") ? part.joined(separator: "-") : "\(part.dropLast(2).joined(separator: "-"))-\(part[part.count - 2])x\(part[part.count - 1])"
}

extension Ink { var list: [Double] { [r, g, b, a] } }

@MainActor
func fill(_ pack: Pack, _ place: String, _ journey: Journey) {
    for (key, f) in paint.found.sorted(by: { $0.key < $1.key }) where !whole(key) && home(f.users, key) == place { pack.add(key, f.image, tiled: tiled(key), alone: key.hasPrefix("poster ")) }
    var list: [String: [Double]] = [:]
    for (key, w) in journey.written.sorted(by: { $0.key < $1.key }) where home(w.users, "words") == place {
        pack.add("words " + key, w.word.image)
        list[key] = [w.word.left, w.word.bottom, w.word.frame.width, w.word.frame.height]
    }
    pack.data["words"] = list
}

/// Single characters, how far each moves the pen, which pairs stand closer together, and where a label puts its first one.
@MainActor
func fill(_ pack: Pack, numbers: Set<String>, _ scribe: Scribe) {
    var list: [String: Any] = [:]
    for f in numbers.sorted() {
        let part = f.split(separator: " "), font = String(part[0]), size = Double(part[1])!, name = "\(fonts[font]!) \(size)"
        var signs: [String: [Double]] = [:]
        for c in digits.map(String.init) {
            var unit = c.utf16.first!, glyph = CGGlyph(0), advance = CGSize.zero
            let f = CTFontCreateWithName(font as CFString, size, nil)
            CTFontGetGlyphsForCharacters(f, &unit, &glyph, 1)
            CTFontGetAdvancesForGlyphs(f, .horizontal, &glyph, &advance, 1)
            guard c != " " else { signs[c] = [advance.width]; continue }
            let sheet = Canvas(size * 2, size * 2, scale: 2, origin: CGPoint(x: size / 2, y: size / 2))
            sheet.fill(Lettering.path(c, size, font: font), Ink(0xffffff))
            let cut = Cut(sheet.image)
            pack.add("sign \(name) \(c)", cut.image)
            signs[c] = [advance.width, Double(cut.x) / 2 - size / 2, Double(cut.height - cut.y - cut.image.height) / 2 - size / 2]
        }
        func drop(_ t: String) -> Double { let l = SKLabelNode(fontNamed: font); l.fontSize = size; l.text = t; return -l.frame.midY }
        func wide(_ t: String) -> Double { CTLineGetTypographicBounds(CTLineCreateWithAttributedString(NSAttributedString(string: t, attributes: [.font: NSFont(name: font, size: size)!])), nil, nil, nil) }
        var pairs: [String: Double] = [:]
        for a in digits { for b in digits { let k = wide("\(a)\(b)") - wide("\(a)") - wide("\(b)"); if abs(k) > 0.05 { pairs["\(a)\(b)"] = k } } }
        func shift(_ mode: SKLabelHorizontalAlignmentMode, _ share: Double) -> Double {
            let l = SKLabelNode(fontNamed: font); l.fontSize = size; l.text = "0"; l.horizontalAlignmentMode = mode
            return scribe.picture(of: l).left - signs["0"]![1] + signs["0"]![0] * share
        }
        list[name] = ["signs": signs, "pairs": pairs, "drop": drop("0"), "dropSlash": drop("0/0"), "shift": ["left": shift(.left, 0), "center": shift(.center, 0.5), "right": shift(.right, 1)]] as [String: Any]
    }
    pack.data["numbers"] = list
}

/// The sky, the strips of land and the colours of a place.
func scenery(_ realm: Realm, _ mood: Mood) -> Pack {
    let pack = Pack(), s = Scheme.of(realm, mood)
    // Wide enough for every window; a window that is nearly square needs a taller one.
    pack.add("sky wide", plainer(Backdrop.sky(realm, mood, 1728, 720, horizon: 300, scale: 2)), alone: true)
    pack.add("sky tall", plainer(Backdrop.sky(realm, mood, 1150, 920, horizon: 300, scale: 2)), alone: true)
    pack.data["strips"] = Backdrop.strips(realm, mood, scale: 2).enumerated().map { i, t -> [String: Any] in
        pack.add("strip \(i)", plainer(t.image), alone: true)
        return ["width": t.size.width, "height": t.size.height, "depth": t.depth, "low": t.low, "under": t.under.list]
    }
    pack.data["dust"] = [s.dust.dark.list, s.dust.light.list]
    pack.data["crumble"] = [s.crumble.dark.list, s.crumble.light.list]
    pack.data["water"] = s.water[0].list
    pack.data["frame"] = s.frame.list
    return pack
}

/// The ground of a level, the walls that hide its secrets, and where its plants and houses stand.
func ground(_ l: Level, into pack: Pack) {
    let g = Ground(l.map, l.realm, l.mood)
    var jobs: [(i: Int, j: Int)] = []
    for i in 0...((l.map.width - 1) / 8) { for j in 0...((l.map.height - 1) / 12) { jobs.append((i, j)) } }
    var made = [(CGImage, CGRect)?](repeating: nil, count: jobs.count)
    let lock = NSLock()
    DispatchQueue.concurrentPerform(iterations: jobs.count) { n in
        let k = jobs[n], b = g.block((k.i * 8)..<(k.i * 8 + 8), (k.j * 12)..<(k.j * 12 + 12), scale: 2)
        let done = b.map { (plainer($0.image), $0.frame) }
        lock.withLock { made[n] = done }
    }
    /// Sheet, and the place it has in the level.
    func place(_ image: CGImage, _ f: CGRect) -> [Double] {
        let c = Cut(image)
        return [Double(pack.add(c.image)), f.minX + Double(c.x) / 2, f.maxY - Double(c.y + c.image.height) / 2, Double(c.image.width) / 2, Double(c.image.height) / 2]
    }
    pack.data["blocks"] = zip(jobs, made).compactMap { k, b in b.map { [Double(k.i), Double(k.j)] + place($0.0, $0.1) } }
    pack.data["veils"] = g.veils(scale: 2).map { ["at": place($0.image, $0.frame), "tiles": $0.tiles.sorted()] as [String: Any] }
    pack.data["decor"] = DecorArt.furnish(g).map { [Double($0.kind), $0.x, $0.y] }
}

// MARK: Work

MainActor.assumeIsolated {
    try! FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
    let pictures = words.contains("pictures"), range = words.firstIndex(of: "levels").map { Int(words[$0 + 1])!..<Int(words[$0 + 2])! }
    guard pictures || range != nil else { exit(0) }

    let journey = Journey()
    journey.menus()
    say("menus: \(paint.found.count) pictures, \(journey.written.count) texts")
    for l in Atlas.levels { autoreleasepool { journey.level(l) } }
    say("levels: \(paint.found.count) pictures, \(journey.written.count) texts, numbers in \(journey.numbers.sorted())")

    if pictures {
        let start = Pack()
        fill(start, "start", journey)
        fill(start, numbers: journey.numbers, journey.scribe)
        say("start \(start.write("\(folder)/start.pack") / 1024) KB")
        let creatures = Set(paint.found.keys.map { home([], $0) }.filter { $0.hasPrefix("foe-") }).sorted()
        for name in ["wall", "story", "base"] + Realm.allCases.dropLast().map({ "land-\($0)" }) + creatures {
            let p = Pack()
            fill(p, name, journey)
            say("\(name) \(p.write("\(folder)/\(name).pack") / 1024) KB")
        }
        var places: [String: (Realm, Mood)] = [:]
        for l in Atlas.levels { places["\(l.realm)-\(l.mood)"] = (l.realm, l.mood) }
        var sum = 0
        for (name, (r, m)) in places.sorted(by: { $0.key < $1.key }) { autoreleasepool { sum += scenery(r, m).write("\(folder)/scene-\(name).pack") } }
        say("\(places.count) sceneries \(sum / 1024) KB")
        let large = paint.found.filter { whole($0.key) }.sorted { $0.key < $1.key }
        sum = 0
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: large.count) { i in
            let d = webp(plainer(large[i].value.image))
            try! d.write(to: URL(fileURLWithPath: "\(folder)/\(file(large[i].key)).webp"))
            lock.withLock { sum += d.count }
        }
        say("\(large.count) full pictures \(sum / 1024) KB")
    }
    if let range {
        var sum = 0
        for l in Atlas.levels where range.contains(l.id) {
            autoreleasepool {
                let p = Pack()
                ground(l, into: p)
                fill(p, "level-\(l.id)", journey)
                sum += p.write("\(folder)/level-\(l.id).pack")
            }
        }
        say("levels \(range) \(sum / 1024) KB")
    }
    // The journey left its progress behind, like any other player's.
    UserDefaults.standard.removePersistentDomain(forName: ProcessInfo.processInfo.processName)
    exit(0)
}
