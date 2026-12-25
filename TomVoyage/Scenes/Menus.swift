import SpriteKit

/// A landscape with a figure or two in it, for the title, the posters and the story.
enum Vista {
    static func paint(_ realm: Realm, _ mood: Mood, _ width: Double, _ height: Double, scale: Double, camera: Double = 700, horizon share: Double = 0.4, rays: Bool = true,
                      ground: Bool = true, floor: Double = 0.2, _ figures: (Canvas) -> Void = { _ in }) -> CGImage {
        let c = Canvas(width, height, scale: scale), horizon = height * share, s = Scheme.of(realm, mood)
        c.g.draw(Backdrop.sky(realm, mood, width, height, horizon: horizon, scale: scale, rays: rays), in: c.bounds)
        for strip in Backdrop.strips(realm, mood, scale: scale) {
            c.fill(CGRect(x: 0, y: 0, width: width, height: max(0, horizon + strip.low + 1)), strip.under)
            var x = -(camera * (0.4 + strip.depth)).truncatingRemainder(dividingBy: Backdrop.wide)
            while x < width { c.g.draw(strip.image, in: CGRect(x: x, y: horizon + strip.low, width: strip.size.width, height: strip.size.height)); x += Backdrop.wide }
        }
        if ground {
            // A ledge in front for somebody to stand on.
            let rock = P("M-40 0 C80 -8 240 -4 \(width * 0.4) -2 C\(width * 0.47) 0 \(width * 0.5) 14 \(width * 0.47) 34 C\(width * 0.42) 58 \(width * 0.43) 96 \(width * 0.36) 130 L\(width * 0.33) 420 L-40 420 Z").moved(0, height * floor)
            c.form(rock, s.rock, 12, 9)
            c.inside(rock) {
                for i in 0..<16 { let x = Double(i) * width * 0.034 - 10; c.speckle(polygon([(x, height), (x + 22, height), (x + 14, 0), (x - 8, 0)]), i % 2 == 0 ? s.rock.dark : s.rockLight, 0.6) }
                c.shade(rock, s.rock.dark, from: CGPoint(x: 0, y: height * (floor - 0.04)), to: CGPoint(x: 0, y: height * (floor - 0.2)))
                var lip: [(Double, Double)] = [(-50, height * (floor + 0.04)), (width * 0.55, height * (floor + 0.04))]
                for k in 0...30 { lip.append((width * 0.55 - Double(k) * width * 0.021, height * floor - 22 - Double(k * 7 % 5) * 3)) }
                c.fill(polygon(lip), s.top.dark)
                c.fill(polygon(lip).moved(0, 9), s.top.light)
            }
        }
        figures(c)
        c.paper()
        return c.image
    }

    static func tom(_ c: Canvas, _ name: String, _ i: Int, _ x: Double, _ y: Double, _ k: Double, facing: Double = 1) {
        c.g.draw(HeroArt.paint(name, i, facing: facing, scale: c.scale * k, loose: true), in: CGRect(x: x - HeroArt.feet.x * k, y: y - HeroArt.feet.y * k, width: HeroArt.size.width * k, height: HeroArt.size.height * k))
    }
    static func pavo(_ c: Canvas, _ look: PavoArt.Look, _ x: Double, _ y: Double, _ k: Double, facing: Double = -1, golden: Int? = 5) {
        if let golden { c.g.draw(PavoArt.fan(golden: golden, scale: c.scale * k * 1.15), in: CGRect(x: x - 276 * k - facing * 14, y: y + 62 * k - 83 * k, width: 552 * k, height: 345 * k)) }
        c.g.draw(PavoArt.paint(look, facing: facing, scale: c.scale * k), in: CGRect(x: x - PavoArt.feet.x * k, y: y - PavoArt.feet.y * k, width: PavoArt.size.width * k, height: PavoArt.size.height * k))
    }
    static func put(_ c: Canvas, _ image: (Double) -> CGImage, _ x: Double, _ y: Double, _ k: Double, foot: CGPoint, size: CGSize) {
        c.g.draw(image(c.scale * k), in: CGRect(x: x - foot.x * k, y: y - foot.y * k, width: size.width * k, height: size.height * k))
    }
}

final class TitleScene: PosterScene {
    override func build() {
        Sound.shared.music(.coral)
        let w = size.width, h = size.height
        let back = SKSpriteNode("title \(w) \(h)") { Vista.paint(.coral, .day, w, h, scale: $0, camera: 520, horizon: 0.44) }
        back.anchorPoint = .zero
        addChild(back)
        let balloon = SKSpriteNode("balloon", foot: CGPoint(x: 108, y: 180)) { PropArt.balloon($0) }
        balloon.setScale(0.62)
        addChild(balloon.at(w * 0.14, h * 0.74, z: 1))
        balloon.run(.repeatForever(.sequence([.group([.moveBy(x: -46, y: 26, duration: 4.4).eased, .rotate(toAngle: 0.03, duration: 4.4).eased]), .group([.moveBy(x: 46, y: -26, duration: 4.4).eased, .rotate(toAngle: -0.03, duration: 4.4).eased])])))
        let tom = SKSpriteNode()
        let poses = (0..<6).map { i in Paint.shared.texture("big tom \(i)") { HeroArt.paint("idle", i, facing: 1, scale: $0 * 2.7, loose: true) } }
        tom.texture = poses[0]
        tom.size = CGSize(width: HeroArt.size.width * 2.7, height: HeroArt.size.height * 2.7)
        tom.anchorPoint = CGPoint(x: HeroArt.feet.x / HeroArt.size.width, y: HeroArt.feet.y / HeroArt.size.height)
        addChild(tom.at(w * 0.3, h * 0.2 - 2, z: 2))
        tom.run(.repeatForever(.sequence([.animate(with: [poses[0], poses[1], poses[2], poses[2], poses[4], poses[5]], timePerFrame: 0.22), .animate(with: [poses[0], poses[1], poses[3], poses[2], poses[4], poses[5]], timePerFrame: 0.22)])))

        let x = w * 0.66
        let motto = SKSpriteNode("motto") { k in
            let p = Lettering.path(Text.motto, 32, font: Lettering.bold, tracking: 9), b = p.boundingBoxOfPath
            let c = Canvas(b.width + 124, 64, scale: k, origin: CGPoint(x: b.midX + 0 - b.minX + 62, y: 32))
            // A ribbon with cut ends.
            c.form(polygon([(-b.width / 2 - 56, -23), (b.width / 2 + 56, -23), (b.width / 2 + 38, 0), (b.width / 2 + 56, 23), (-b.width / 2 - 56, 23), (-b.width / 2 - 38, 0)]), Tone(0x0b1430, 0x1f3160), 4, 4)
            c.fill(p.moved(-b.midX, -b.midY), Ink(0xfff6dc))
            return c.image
        }
        let tomWord = SKSpriteNode("word tom") { Lettering.image(Text.title.0, 128, face: Tone(0x9f2029, 0xec4a2f), shadow: Ink(0x17264a), rim: Ink(0xfff6dc), tracking: 8, scale: $0) }
        let voyage = SKSpriteNode("word voyage") { Lettering.image(Text.title.1, 212, face: Tone(0x9f2029, 0xec4a2f), shadow: Ink(0x17264a), rim: Ink(0xfff6dc), tracking: 6, scale: $0) }
        let fit = min(1, w * 0.6 / voyage.size.width)
        for (n, y) in [(tomWord, h * 0.86), (voyage, h * 0.67), (motto, h * 0.5)] { n.setScale(fit); addChild(n.at(x, y, z: 5)) }

        let started = Progress.shared.started
        let go = PosterButton(started ? Text.carryOn : Text.start, .main, width: 300, height: 72) {
            started ? Director.shared.show(GalleryScene()) : Director.shared.show(StoryScene(ending: false))
        }
        go.position = CGPoint(x: x, y: h * 0.3)
        go.zPosition = 6
        add(go, to: self, first: true)
        for (i, s) in Icon.settings.enumerated() {
            let b = Icon.toggle(s) { Sound.shared.settingsChanged() }
            b.position = CGPoint(x: x + (Double(i) - Double(Icon.settings.count - 1) / 2) * 84, y: h * 0.3 - 92)
            b.zPosition = 6
            add(b, to: self)
        }
    }

    override func update(_ now: TimeInterval) { Debug.snap(self, tick(now)) }
}

/// Six posters on a wall, one for each land.
final class GalleryScene: PosterScene {
    private static let poster = CGSize(width: 316, height: 428)
    private var level = Progress.shared.latest
    private let wall = SKNode(), tray = SKNode()
    private var posters: [SKNode] = []
    private var dragged: (id: ObjectIdentifier, from: CGPoint, moved: Bool)?
    private var taps = 0

    override func build() {
        Sound.shared.music(.mist)
        posters = []
        let w = size.width, h = size.height, safe = Director.shared.safe, progress = Progress.shared
        let back = SKSpriteNode("wall \(w) \(h)") { k in
            let c = Canvas(w, h, scale: k)
            c.bands([Ink(0x1f4f63), Ink(0x1a4358), Ink(0x15364c), Ink(0x112b40)], in: c.bounds)
            for i in 0..<Int(w / 96) + 1 { c.speckle(CGPath(rect: CGRect(x: Double(i) * 96, y: 0, width: 48, height: h), transform: nil), Ink(0x2f7384), 0.2) }
            c.form(CGPath(rect: CGRect(x: 0, y: 0, width: w, height: 62), transform: nil), Tone(0x3a2036, 0x6e3f3a), 0, 8)
            c.fill(CGRect(x: 0, y: 58, width: w, height: 8), Ink(0xd99a52))
            return c.image
        }
        back.anchorPoint = .zero
        back.zPosition = -10
        addChild(back)
        for n in [wall, tray] { n.removeAllChildren(); n.removeFromParent(); addChild(n) }
        tray.zPosition = 20

        for r in Realm.allCases {
            let n = SKNode(), open = r.levels.contains { progress.open($0.id) }, p = GalleryScene.poster
            let blank = SKSpriteNode("poster blank") { k in
                let c = Canvas(p.width + 24, p.height + 24, scale: k, origin: CGPoint(x: 12, y: 14))
                c.fill(CGRect(x: -4, y: -9, width: p.width, height: p.height), Ink(0x060c1c, 0.45))
                c.form(CGPath(rect: CGRect(x: 0, y: 0, width: p.width, height: p.height), transform: nil), Tone(0xd9c79f, 0xfff6dc), 3, 3)
                return c.image
            }
            n.addChild(blank)
            wall.addChild(n)
            posters.append(n)
            if open, r != .palace {
                // How many of its stars are found.
                let badge = SKNode()
                badge.addChild(HUD.pill(138, at: 0))
                badge.addChild(SKSpriteNode("badge star") { PropArt.star($0 * 0.5) }.at(-46, 1, z: 1))
                let count = SKLabelNode.poster("\(progress.stars(r.levels))/\(r.levels.count * 3)", 23, align: .left)
                count.verticalAlignmentMode = .center
                count.position = CGPoint(x: -25, y: 1)
                count.zPosition = 1
                badge.addChild(count)
                badge.position = CGPoint(x: p.width / 2 - 78, y: p.height / 2 - 36)
                badge.zPosition = 3
                n.addChild(badge)
            }
            Paint.shared.queue.async {
                let t = Paint.shared.texture("poster \(r) \(open)") { GalleryScene.poster(r, open: open, scale: $0) }
                DispatchQueue.main.async {
                    let s = SKSpriteNode(texture: t)
                    s.fit()
                    s.zPosition = 1
                    s.alpha = 0
                    n.addChild(s)
                    s.run(.fadeIn(withDuration: 0.2))
                    guard !open else { return }
                    let lock = SKSpriteNode("big lock") { k in
                        let c = Canvas(110, 110, scale: k, origin: CGPoint(x: 55, y: 55))
                        c.form(ellipse(0, 0, 48), Tone(0x0b1430, 0x22355f), 4, 4)
                        return c.image
                    }
                    lock.zPosition = 2
                    lock.addChild(Icon.node("lock", 46))
                    n.addChild(lock)
                }
            }
        }

        // What has been won so far.
        let top = h - 46 - safe.top, sun = SKNode()
        for (i, r) in Realm.allCases.dropLast().enumerated() {
            let won = progress.ray(r), s = SKSpriteNode("small ray \(won)") { k in
                let c = Canvas(26, 50, scale: k, origin: CGPoint(x: 13, y: 25))
                c.form(polygon([(0, 22), (8, 2), (0, -22), (-8, 2)]), won ? Tone(0xf08a2a, 0xffe06a) : Tone(0x2c5568, 0x4f8596), 2, 2)
                return c.image
            }
            sun.addChild(s.at(Double(i) * 26, 0))
        }
        sun.position = CGPoint(x: w - 372 - safe.right, y: top)
        addChild(sun)
        let star = SKSpriteNode("small star true") { PropArt.star($0 * 0.6) }
        star.setScale(0.6); star.fit()
        addChild(star.at(w - 208 - safe.right, top + 1))
        let total = SKLabelNode.poster("\(progress.stars(Atlas.levels))/\((Atlas.levels.count - 1) * 3)", 30, align: .left)
        total.verticalAlignmentMode = .center
        total.position = CGPoint(x: w - 182 - safe.right, y: top)
        addChild(total)
        let home = PosterButton("", .round, width: 56, height: 56, picture: Icon.node("left", 24)) { Director.shared.show(TitleScene()) }
        home.position = CGPoint(x: 58 + safe.left, y: top)
        home.zPosition = 30
        add(home, to: self, focus: false)
        let title = SKLabelNode.poster(Text.map, 34, font: Lettering.heavy)
        title.position = CGPoint(x: w / 2, y: top - 12)
        addChild(title)
        arrange(animated: false)
    }

    private var realm: Realm { Atlas.levels[level].realm }

    private func arrange(animated: Bool) {
        let mid = CGPoint(x: size.width / 2, y: size.height / 2 + 46)
        for (i, p) in posters.enumerated() {
            let d = Double(i - realm.rawValue), here = CGPoint(x: mid.x + d * 336 + (d == 0 ? 0 : d > 0 ? 18 : -18), y: mid.y + (d == 0 ? 0 : 8)), k = d == 0 ? 1.0 : 0.86
            p.zPosition = d == 0 ? 10 : 5 - abs(d)
            if animated { p.run(.group([.move(to: here, duration: 0.26).out, .scale(to: k, duration: 0.26).out])) } else { p.position = here; p.setScale(k) }
            p.run(.fadeAlpha(to: d == 0 ? 1 : 0.72, duration: 0.2))
        }
        tray.removeAllChildren()
        let levels = realm.levels, progress = Progress.shared, low = 54 + Director.shared.safe.bottom * 0.4, chosen = Atlas.levels[level], ready = progress.open(level)
        // Where to go next: press it to set off.
        let plate = SKNode()
        plate.position = CGPoint(x: mid.x, y: realm == .palace ? 78 : low + 74)
        plate.addChild(SKSpriteNode("plate \(ready)") { k in
            let c = Canvas(480, 66, scale: k, origin: CGPoint(x: 240, y: 34))
            c.fill(rounded(-228, -30, 454, 56, 14), Ink(0x060c1c, 0.4))
            c.form(rounded(-226, -25, 452, 54, 14), ready ? Tone(0x9f2029, 0xec4a2f) : Tone(0x0f2438, 0x2c4c60), 4, 4)
            c.line(rounded(-219, -18, 438, 40, 9), Ink(0xfff6dc, ready ? 0.7 : 0.25), 2)
            return c.image
        })
        let words = SKLabelNode.poster(ready ? chosen.name : realm == .palace ? Text.palaceLocked : Text.locked, ready ? 25 : 18)
        words.verticalAlignmentMode = .center
        words.position = CGPoint(x: ready ? -12 : 0, y: 2)
        words.zPosition = 1
        plate.addChild(words)
        if ready { plate.addChild(Icon.node("right", 17).at(200, 2, z: 1)) }
        plate.name = "go"
        tray.addChild(plate)
        guard realm != .palace else { return }

        // The stops along the line.
        let step = min(104, (size.width - 190) / Double(levels.count)), long = step * Double(levels.count - 1)
        tray.addChild(SKSpriteNode("line \(Int(long))") { k in
            let c = Canvas(long + 20, 24, scale: k, origin: CGPoint(x: long / 2 + 10, y: 12))
            for x in stride(from: -long / 2, through: long / 2, by: 17) { c.fill(CGRect(x: x - 3, y: -9, width: 6, height: 18), Ink(0x0b1a2c)) }
            for y in [-4.5, 4.5] { c.line(stroke([(-long / 2, y), (long / 2, y)]), Ink(0xd9c79f, 0.85), 2.6) }
            return c.image
        }.at(mid.x, low))
        for (i, l) in levels.enumerated() {
            let open = progress.open(l.id), done = progress.done(l.id), here = l.id == level, r = here ? 29.0 : 23.0, stop = SKNode()
            stop.position = CGPoint(x: mid.x + (Double(i) - Double(levels.count - 1) / 2) * step, y: low)
            stop.zPosition = 1
            stop.name = "\(l.id)"
            stop.addChild(SKSpriteNode("stop \(open) \(done) \(here)") { k in
                let c = Canvas(76, 76, scale: k, origin: CGPoint(x: 38, y: 40))
                c.fill(ellipse(-2, -5, r), Ink(0x060c1c, 0.45))
                c.form(ellipse(0, 0, r), here && open ? Tone(0x9f2029, 0xec4a2f) : done ? Tone(0xc9731f, 0xffd25e) : open ? Tone(0xd9c79f, 0xfff6dc) : Tone(0x0f2438, 0x2c4c60), 3, 3)
                c.line(ellipse(0, 0, r - 4), here ? Ink(0xfff6dc, 0.85) : Ink(0x17264a, open ? 0.35 : 0), 2)
                return c.image
            })
            let number = SKLabelNode.poster("\(i + 1)", here ? 25 : 20, here || !open ? Ink(0xfff6dc, open ? 1 : 0.4) : Ink(0x17264a), font: Lettering.heavy)
            number.verticalAlignmentMode = .center
            number.zPosition = 1
            stop.addChild(number)
            if done {
                for k in 0..<3 {
                    let got = progress.has(l.id, star: k)
                    stop.addChild(SKSpriteNode("speck \(got)") { PropArt.star($0 * 0.3, found: got) }.at(Double(k - 1) * 18, -r - 11, z: 1))
                }
            }
            tray.addChild(stop)
        }
    }

    /// Another land, at the furthest place Tom has seen there.
    private func travel(_ by: Int) {
        guard let r = Realm(rawValue: realm.rawValue + by) else { return }
        choose((r.levels.first { !Progress.shared.done($0.id) && Progress.shared.open($0.id) } ?? r.levels.last { Progress.shared.done($0.id) } ?? r.levels[0]).id)
    }

    private func choose(_ n: Int) {
        guard Atlas.levels.indices.contains(n), n != level else { return }
        level = n
        Sound.shared.play(.tick)
        arrange(animated: true)
    }

    private func go() {
        guard Progress.shared.open(level) else { Sound.shared.play(.clang); return }
        Sound.shared.play(.select)
        Director.shared.play(level)
    }

    override func key(_ k: Controls.Key) {
        switch k {
        case .left: choose(level - 1)
        case .right: choose(level + 1)
        case .up: travel(-1)
        case .down: travel(1)
        case .confirm: go()
        case .back: Director.shared.show(TitleScene())
        default: break
        }
    }

    override func pointerDown(_ id: ObjectIdentifier, _ p: CGPoint) -> Bool {
        if super.pointerDown(id, p) { return true }
        dragged = (id, p, false)
        if p.x > size.width - 240 - Director.shared.safe.right, p.y > size.height - 90 - Director.shared.safe.top {
            taps += 1
            if taps == 5 {
                taps = 0
                Progress.shared.everything.toggle()
                Sound.shared.play(.gate)
                rebuild()
            }
        }
        return false
    }

    override func pointerMoved(_ id: ObjectIdentifier, _ p: CGPoint) {
        super.pointerMoved(id, p)
        guard let d = dragged, d.id == id, !d.moved, abs(p.x - d.from.x) > 60 else { return }
        dragged!.moved = true
        travel(p.x < d.from.x ? 1 : -1)
    }

    override func pointerUp(_ id: ObjectIdentifier, _ p: CGPoint) {
        super.pointerUp(id, p)
        defer { dragged = nil }
        guard let d = dragged, d.id == id, !d.moved else { return }
        if let plate = tray.childNode(withName: "go"), abs(plate.position.x - p.x) < 232, abs(plate.position.y - p.y) < 34 {
            go()
        } else if let stop = tray.children.first(where: { Int($0.name ?? "") != nil && hypot($0.position.x - p.x, $0.position.y - p.y) < 46 }), let n = stop.name.flatMap(Int.init) {
            n == level ? go() : choose(n)
        } else if let i = posters.indices.sorted(by: { posters[$0].zPosition > posters[$1].zPosition })
            .first(where: { abs(posters[$0].position.x - p.x) < 150 && abs(posters[$0].position.y - p.y) < 210 }) {
            let r = Realm(rawValue: i)!
            r == realm ? go() : travel(r.rawValue - realm.rawValue)
        }
    }

    override func update(_ now: TimeInterval) { Debug.snap(self, tick(now)) }

    /// The poster itself: a small view of the land, with its name along the foot.
    nonisolated private static func poster(_ r: Realm, open: Bool, scale: Double) -> CGImage {
        let c = Canvas(292, 404, scale: scale), k = 0.42, w = 292 / k, h = 404 / k, s = Scheme.of(r, .day)
        let art = Vista.paint(r, r == .hush ? .night : r == .palace ? .dusk : .day, w, h, scale: scale * k, camera: Double(r.rawValue) * 260 + 300, horizon: 0.44, rays: true, ground: r != .palace) { c in
            switch r {
            case .coral: Vista.tom(c, "run", 1, w * 0.26, h * 0.2, 2.4)
            case .ember: Vista.tom(c, "idle", 0, w * 0.26, h * 0.2, 2.4)
            case .mist: Vista.tom(c, "jump", 0, w * 0.5, h * 0.42, 2.4)
            case .hush: Vista.tom(c, "cheer", 1, w * 0.26, h * 0.2, 2.4)
            case .sol: Vista.tom(c, "skid", 0, w * 0.3, h * 0.2, 2.4)
            case .palace: Vista.pavo(c, .strut1, w * 0.5, h * 0.22, 1.7)
            }
        }
        c.g.draw(art, in: c.bounds)
        c.fill(CGRect(x: 0, y: 0, width: 292, height: 62), s.frame)
        c.fill(CGRect(x: 0, y: 62, width: 292, height: 5), Ink(0xfff6dc))
        let p = Lettering.path(r.name.uppercased(), 46, tracking: 2), b = p.boundingBoxOfPath, fit = min(1, 262 / b.width)
        c.fill(p.placed(146 - b.midX * fit, 31 - b.midY * fit, fit), Ink(0xfff6dc))
        if !open {
            // Not printed in full colour yet.
            c.g.setBlendMode(.color)
            c.fill(c.bounds, Ink(0x2a4a60))
            c.g.setBlendMode(.normal)
            c.fill(c.bounds, Ink(0x12283c, 0.42))
        }
        return c.image
    }
}

/// Three pages from Aunt Olive, before the journey and after it.
final class StoryScene: PosterScene {
    private let ending: Bool
    private var page = 0

    init(ending: Bool, page: Int = 0) { self.ending = ending; self.page = page; super.init(size: CGSize(width: 1280, height: 720)) }
    required init?(coder: NSCoder) { fatalError("not used") }

    private var words: [String] { ending ? Text.ending : Text.opening }

    override func build() {
        Sound.shared.music(ending ? .coral : .palace, ending ? .day : .dusk)
        let w = size.width, h = size.height, page = page, ending = ending
        let s = SKSpriteNode("story \(ending) \(page) \(w) \(h)") { StoryScene.picture(ending, page, w, h, scale: $0) }
        s.anchorPoint = .zero
        addChild(s)
        let text = SKLabelNode.poster(words[page], 30, Ink(0x17264a), font: Lettering.plain, width: min(820, w - 200))
        let high = text.frame.height + 56, wide = min(900, w - 120)
        let paper = SKSpriteNode("page \(Int(high)) \(Int(wide))") { k in
            let c = Canvas(wide + 16, high + 16, scale: k, origin: CGPoint(x: 8, y: 10))
            c.fill(CGRect(x: -3, y: -7, width: wide, height: high), Ink(0x0b1026, 0.35))
            c.form(CGPath(rect: CGRect(x: 0, y: 0, width: wide, height: high), transform: nil), Tone(0xd9c79f, 0xfff6dc), 4, 4)
            c.line(CGPath(rect: CGRect(x: 8, y: 8, width: wide - 16, height: high - 16), transform: nil), Ink(0xd8412f, 0.7), 2)
            return c.image
        }
        addChild(paper.at(w / 2, 52 + high / 2, z: 5))
        text.verticalAlignmentMode = .center
        text.position = CGPoint(x: w / 2, y: 52 + high / 2)
        text.zPosition = 6
        addChild(text)
        if ending, page == 2 {
            let bon = SKSpriteNode("bon voyage") { Lettering.image(Text.bonVoyage, 150, face: Tone(0x9f2029, 0xec4a2f), shadow: Ink(0x17264a), rim: Ink(0xfff6dc), tracking: 5, scale: $0) }
            bon.setScale(min(1, w * 0.8 / bon.size.width))
            addChild(bon.at(w / 2, h * 0.8, z: 6))
        }
        let next = PosterButton("", .round, width: 72, height: 72, picture: Icon.node("right", 30)) { [weak self] in self?.turn() }
        next.position = CGPoint(x: w - 76 - Director.shared.safe.right, y: 88)
        next.zPosition = 10
        add(next, to: self, first: true)
    }

    private func turn() {
        if page < words.count - 1 {
            page += 1
            let cover = SKSpriteNode(color: SKColor(Ink(0x10182f)), size: size)
            cover.anchorPoint = .zero
            cover.zPosition = 100
            cover.alpha = 0
            addChild(cover)
            cover.run(.sequence([.fadeIn(withDuration: 0.2), .run { [weak self] in MainActor.assumeIsolated { self?.rebuild() } }]))
        } else if ending { Director.shared.show(TitleScene()) } else { Director.shared.play(0) }
    }

    override func pointerDown(_ id: ObjectIdentifier, _ p: CGPoint) -> Bool {
        if !super.pointerDown(id, p) { buttons.first?.fire() }
        return true
    }

    override func update(_ now: TimeInterval) { Debug.snap(self, tick(now)) }

    nonisolated private static func picture(_ ending: Bool, _ page: Int, _ w: Double, _ h: Double, scale: Double) -> CGImage {
        switch (ending, page) {
        case (false, 0): Vista.paint(.palace, .dusk, w, h, scale: scale, camera: 300, horizon: 0.5, rays: false, ground: false) { Vista.pavo($0, .call, w * 0.5, h * 0.36, 1.5) }
        case (false, 1): Vista.paint(.sol, .day, w, h, scale: scale, camera: 900, horizon: 0.5, rays: false, floor: 0.34) { c in
            Vista.put(c, { PropArt.ray($0) }, w * 0.17, h * 0.37, 1.7, foot: CGPoint(x: 80, y: 8), size: CGSize(width: 160, height: 160))
            Vista.put(c, { FoeArt.paint(.goose, 0, facing: 1, scale: $0) }, w * 0.35, h * 0.34, 1.9, foot: FoeArt.feet, size: FoeArt.size)
        }
        case (false, _): Vista.paint(.coral, .day, w, h, scale: scale, camera: 520, horizon: 0.5, rays: false, floor: 0.32) { c in
            Vista.put(c, { PropArt.balloon($0) }, w * 0.68, h * 0.3, 1.15, foot: CGPoint(x: 108, y: 6), size: CGSize(width: 216, height: 366))
            Vista.tom(c, "cheer", 1, w * 0.28, h * 0.32, 2.6)
        }
        case (true, 0): Vista.paint(.coral, .day, w, h, scale: scale, camera: 520, horizon: 0.5, ground: false)
        case (true, 1): Vista.paint(.hush, .day, w, h, scale: scale, camera: 240, horizon: 0.5, floor: 0.34) { c in
            Vista.pavo(c, .plucked, w * 0.33, h * 0.34, 1.5, facing: -1, golden: nil)
            Vista.put(c, { PropArt.sign($0) }, w * 0.15, h * 0.34, 1.8, foot: CGPoint(x: 42, y: 6), size: CGSize(width: 84, height: 92))
        }
        default: Vista.paint(.coral, .dusk, w, h, scale: scale, camera: 520, horizon: 0.5, ground: false) { c in
            Vista.put(c, { PropArt.balloon($0) }, w * 0.2, h * 0.3, 0.72, foot: CGPoint(x: 108, y: 6), size: CGSize(width: 216, height: 366))
        }
        }
    }
}

extension PosterScene {
    /// How long the scene has been on screen.
    func tick(_ now: TimeInterval) -> Double {
        let began = userData?["began"] as? Double ?? now
        if userData?["began"] == nil { userData = ["began": now] }
        return now - began
    }
}
