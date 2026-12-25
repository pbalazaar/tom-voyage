import SpriteKit

/// A level on the screen. The rules live in Stage; this only shows what happens there.
final class PlayScene: PosterScene {
    private enum Phase { case card, playing, paused, over }
    private static let t = Ground.tile

    let level: Level
    var stage: Stage
    var ground: Ground!
    private var phase = Phase.card
    private var loading = 0

    private var back = SKNode(), front = SKNode()
    var land = SKNode()
    private var strips: [(node: SKNode, depth: Double, low: Double)] = []
    private var blocks: [SIMD2<Int32>: SKSpriteNode?] = [:]
    private var hero = HeroNode()
    private var foes: [Int: SKSpriteNode] = [:], shots: [SKSpriteNode] = []
    var lifts: [SKSpriteNode] = []
    private var ropes: [SKSpriteNode] = [], ledges: [SKSpriteNode] = [], flags: [SKSpriteNode] = []
    private var pickups: [Int: SKSpriteNode] = [:], springs: [SIMD2<Int32>: SKSpriteNode] = [:]
    private var veils: [(node: SKSpriteNode, tiles: Set<Int>)] = []
    private var exit: SKSpriteNode?
    private var pavo: SKSpriteNode?, fan: SKSpriteNode?, rays: SKSpriteNode?
    var wheels: [SKSpriteNode] = [], gates: [SKSpriteNode] = [], turners: [(node: SKSpriteNode, x: Int, y: Int, there: Bool)] = []
    var pursuer: SKNode?, rumbled = 0.0
    var lamp: SKNode?, lights = SKNode()
    private var hud: HUD!

    var camera2 = CGPoint.zero, shake = 0.0, clock = 0.0
    private var ahead = 0.0, horizon = 300.0
    private var before: TimeInterval = 0, owed = 0.0, slow = 0.0
    private var played = 0
    private lazy var recorded = Debug.run(level.id)
    /// The level itself is on the screen, not the page after it.
    var busy: Bool { phase != .over || hud?.parent != nil && childNode(withName: "results") == nil }
    /// Thumbs that were already down when the ticket went away.
    private var early: [ObjectIdentifier: CGPoint] = [:]

    init(_ level: Level) {
        self.level = level
        stage = Stage(level.map)
        super.init(size: CGSize(width: 1280, height: 720))
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    // MARK: Curtain up

    override func build() {
        phase = .card
        (back, land, front) = (SKNode(), SKNode(), SKNode())
        (strips, blocks, foes, shots, lifts, ropes, ledges, flags, pickups, springs, veils) = ([], [:], [:], [], [], [], [], [], [:], [:], [])
        (exit, pavo, fan, rays) = (nil, nil, nil, nil)
        (wheels, gates, turners, pursuer, lamp, lights) = ([], [], [], nil, nil, SKNode())
        hero = HeroNode()
        land.zPosition = 0
        back.zPosition = -100
        front.zPosition = 500
        for n in [back, land, front] { addChild(n) }

        let card = Ticket.node(level, size)
        card.zPosition = 900
        addChild(card)
        loading += 1
        camera2 = .zero
        let ticket = loading, level = level, size = size, scale = Paint.shared.scale
        let began = Date(), pause = recorded == nil ? 1.5 : 0.1, first = aim(), here = blocksAround(first, ahead: (3, 3))
        Paint.shared.queue.async { [weak self] in
            // The slow painting happens behind the ticket.
            let work = DispatchGroup(), q = Paint.shared.queue
            var ground: Ground!, sky: CGImage!, strips: [Backdrop.Strip] = []
            q.async(group: work) { ground = Ground(level.map, level.realm, level.mood) }
            q.async(group: work) { sky = Backdrop.sky(level.realm, level.mood, size.width, size.height, horizon: 300, scale: scale) }
            q.async(group: work) { strips = Backdrop.strips(level.realm, level.mood, scale: scale) }
            q.async(group: work) { HeroNode.prepare() }
            q.async(group: work) { PlayScene.prepareCreatures(level) }
            for k in 0..<DecorArt.kinds(level.realm, level.mood) { q.async(group: work) { _ = PlayScene.decor(level, k) } }
            work.wait()
            var veils: [(node: SKTexture, frame: CGRect, tiles: Set<Int>)] = []
            q.async(group: work) { veils = ground.veils(scale: scale).map { (SKTexture(cgImage: $0.image), $0.frame, $0.tiles) } }
            q.async(group: work) { _ = PlayScene.grain() }
            // The ground that shows first.
            var shown = [(SKTexture, CGRect)?](repeating: nil, count: here.count)
            let lock = NSLock()
            DispatchQueue.concurrentPerform(iterations: here.count) { n in
                let made = PlayScene.paint(here[n], ground, scale)
                lock.withLock { shown[n] = made }
            }
            work.wait()
            let textures = (sky: SKTexture(cgImage: sky), strips: strips.map { ($0, SKTexture(cgImage: $0.image)) })
            let wait = max(0, pause + began.timeIntervalSinceNow)
            DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
                guard let self, self.loading == ticket else { return }
                self.ground = ground
                for (key, made) in zip(here, shown) { self.place(key, made) }
                self.furnish(textures.sky, textures.strips, veils)
                card.run(.sequence([.wait(forDuration: 0.35), .fadeOut(withDuration: 0.3), .removeFromParent()]))
                self.phase = .playing
                self.before = 0
                for (id, p) in self.early { self.hud.press(id, p) }
                self.early = [:]
                Sound.shared.music(level.realm, level.mood)
            }
        }
    }

    private static func prepareCreatures(_ level: Level) {
        let skins = Set(level.map.spawns.compactMap { Foe.Kind(rawValue: $0.kind) }.map { FoeArt.skin($0, level.realm) })
        for s in skins { for i in 0..<FoeArt.frames(s) { for f in [1.0, -1] { _ = creature(s, i, f) } } }
        if level.realm == .palace {
            for look in PavoArt.Look.allCases { for f in [1.0, -1] { _ = PlayScene.pavo(look, f) } }
            for n in 0...5 { _ = PlayScene.fan(n) }
        }
        for i in 0..<6 { _ = Paint.shared.texture("coin \(i)") { PropArt.coin(i, $0) } }
    }

    /// Paper over everything: a small piece that is laid side by side, for the grain repeats without a seam.
    nonisolated private static func grain() -> SKTexture {
        Paint.shared.texture("grain") {
            let side = (Double(Grain.side * Canvas.speck($0)) - 0.01) / $0, c = Canvas(side, side, scale: $0), all = CGPath(rect: c.bounds.insetBy(dx: -8, dy: -8), transform: nil)
            c.speckle(all, Ink(0x4a3020, 0.13), 0.24)
            c.speckle(all.moved(3, 5), Ink(0xfff5d7, 0.12), 0.16)
            return c.image
        }
    }
    private static func decor(_ level: Level, _ kind: Int) -> SKTexture {
        Paint.shared.texture("decor \(level.realm) \(level.mood) \(kind)") { DecorArt.paint(level.realm, level.mood, kind, scale: $0) }
    }
    private static func creature(_ s: FoeArt.Skin, _ i: Int, _ facing: Double) -> SKTexture {
        Paint.shared.texture("foe \(s) \(i) \(facing)") { FoeArt.paint(s, i, facing: facing, scale: $0) }
    }
    private static func pavo(_ look: PavoArt.Look, _ facing: Double) -> SKTexture {
        Paint.shared.texture("pavo \(look) \(facing)") { PavoArt.paint(look, facing: facing, scale: $0) }
    }
    private static func fan(_ golden: Int) -> SKTexture { Paint.shared.texture("fan \(golden)") { PavoArt.fan(golden: golden, scale: $0) } }

    private func furnish(_ sky: SKTexture, _ pictures: [(Backdrop.Strip, SKTexture)], _ walls: [(node: SKTexture, frame: CGRect, tiles: Set<Int>)]) {
        let t = PlayScene.t, map = level.map, realm = level.realm, scheme = ground.scheme
        let heaven = SKSpriteNode(texture: sky, size: size)
        heaven.anchorPoint = .zero
        heaven.zPosition = -90
        back.addChild(heaven)
        for (i, (s, picture)) in pictures.enumerated() {
            let node = SKNode()
            for k in 0...(Int(size.width / Backdrop.wide) + 1) {
                let p = SKSpriteNode(texture: picture, size: CGSize(width: s.size.width + 0.6, height: s.size.height))
                p.anchorPoint = .zero
                p.position.x = Double(k) * Backdrop.wide
                node.addChild(p)
            }
            let under = SKSpriteNode(color: SKColor(s.under), size: CGSize(width: Backdrop.wide * 3, height: 1400))
            under.anchorPoint = CGPoint(x: 0, y: 1)
            under.position.y = 1
            node.addChild(under)
            node.zPosition = -80 + Double(i) * 5
            back.addChild(node)
            strips.append((node, s.depth, s.low))
        }

        for d in DecorArt.furnish(ground) {
            let s = SKSpriteNode(texture: PlayScene.decor(level, d.kind))
            s.fit()
            s.anchorPoint = CGPoint(x: DecorArt.foot.x / DecorArt.size.width, y: DecorArt.foot.y / DecorArt.size.height)
            land.addChild(s.at(d.x, d.y - 2, z: -20))
            if DecorArt.sways(realm, level.mood, d.kind) {
                let lean = 0.012, time = 1.7 + (d.x / 97).truncatingRemainder(dividingBy: 1)
                s.run(.repeatForever(.sequence([.rotate(toAngle: lean, duration: time).eased, .rotate(toAngle: -lean, duration: time).eased])))
            }
            if level.mood == .cave, d.kind == 0, [.coral, .ember, .sol].contains(realm) { flame(at: CGPoint(x: d.x, y: d.y + 88)) }
        }
        for r in stage.ropes {
            let long = r.length * t, s = SKSpriteNode("rope \(long) \(realm == .mist)", foot: CGPoint(x: 28, y: long + 10)) { PropArt.rope(long, realm, $0) }
            land.addChild(s.at(r.anchor.x * t, r.anchor.y * t, z: 8))
            ropes.append(s)
        }
        machines()
        for (i, at) in map.ledgeCells.enumerated() {
            let s = SKSpriteNode("ledge \(realm) \(i % 5)", foot: CGPoint(x: 4, y: 4)) { PropArt.ledge(realm, i % 5, $0) }
            land.addChild(s.at(Double(at.x) * t, Double(at.y) * t, z: 7))
            ledges.append(s)
        }
        for y in 0..<map.height { for x in 0..<map.width where map.tile(x, y) == .spring {
            let s = SKSpriteNode("spring \(realm == .mist) false", foot: CGPoint(x: 52, y: 4)) { PropArt.spring(realm, pressed: false, $0) }
            land.addChild(s.at((Double(x) + 0.5) * t, Double(y) * t, z: 6))
            springs[SIMD2(Int32(x), Int32(y))] = s
        } }
        for p in stage.postcards { land.addChild(SKSpriteNode("sign", foot: CGPoint(x: 42, y: 6)) { PropArt.sign($0) }.at(p.x * t, p.y * t, z: 4)) }
        for (i, p) in stage.flags.enumerated() {
            let s = SKSpriteNode("flag 0 false", foot: CGPoint(x: 18, y: 6)) { PropArt.flag(0, raised: false, $0) }
            land.addChild(s.at(p.x * t, p.y * t, z: 4))
            flags.append(s)
            wave(s, raised: i <= stage.flag)
        }
        if let e = stage.exit {
            if map.first("E") != nil {
                let s = SKSpriteNode("balloon", foot: CGPoint(x: 108, y: 6)) { PropArt.balloon($0) }
                land.addChild(s.at(e.x * t, e.y * t, z: 5))
                s.run(.repeatForever(.sequence([.rotate(toAngle: 0.02, duration: 2.1).eased, .rotate(toAngle: -0.02, duration: 2.1).eased])))
                exit = s
            } else {
                let s = SKSpriteNode("ray", foot: CGPoint(x: 80, y: 80)) { PropArt.ray($0) }
                land.addChild(s.at(e.x * t, e.y * t + 78, z: 5))
                s.run(.repeatForever(.sequence([.moveBy(x: 0, y: 12, duration: 1.1).eased, .moveBy(x: 0, y: -12, duration: 1.1).eased])))
                exit = s
            }
        }
        for (i, p) in map.pickups.enumerated() where !stage.taken[i] {
            let s: SKSpriteNode
            switch p.kind {
            case .coin: s = SKSpriteNode("coin 0") { PropArt.coin(0, $0) }
            case .star:
                s = SKSpriteNode("star") { PropArt.star($0) }
                if Progress.shared.has(level.id, star: starNumber(i)) { s.alpha = 0.55 }
                s.run(.repeatForever(.sequence([.scale(to: 1.12, duration: 0.6).eased, .scale(to: 0.96, duration: 0.6).eased])))
            case .heart: s = SKSpriteNode("heart") { PropArt.heart($0) }
            case .key:
                s = SKSpriteNode("key") { PropArt.key($0) }
                s.run(.repeatForever(.sequence([.rotate(toAngle: 0.16, duration: 0.7).eased, .rotate(toAngle: -0.16, duration: 0.7).eased])))
            }
            land.addChild(s.at(p.p.x * t, p.p.y * t, z: 10))
            pickups[i] = s
        }
        for v in walls {
            let s = SKSpriteNode(texture: v.node, size: v.frame.size)
            s.anchorPoint = .zero
            land.addChild(s.at(v.frame.minX, v.frame.minY, z: 60))
            veils.append((s, v.tiles))
        }
        liquids(scheme)
        currents()
        if let c = stage.chase { chaser(c, scheme) }
        if level.dark { nightfall() }
        if realm == .mist, level.mood == .night { fireflies() }
        if stage.boss != nil {
            let f = SKSpriteNode(texture: PlayScene.fan(5)), p = SKSpriteNode(texture: PlayScene.pavo(.fly1, -1))
            f.fit(); p.fit()
            f.anchorPoint = CGPoint(x: 0.5, y: 72 / 300)
            p.anchorPoint = CGPoint(x: PavoArt.feet.x / PavoArt.size.width, y: PavoArt.feet.y / PavoArt.size.height)
            f.zPosition = 18; p.zPosition = 20
            land.addChild(f); land.addChild(p)
            (fan, pavo) = (f, p)
        }
        hero.zPosition = 30
        land.addChild(hero)
        let paper = PlayScene.grain(), pixels = Paint.shared.scale, grain = SKSpriteNode(texture: paper, size: size)
        sliding(grain, repeats: (size.width * pixels / paper.size().width, size.height * pixels / paper.size().height), speed: (0, 0))
        grain.anchorPoint = .zero
        grain.zPosition = 400
        addChild(grain)

        hud = HUD(level, stage, size)
        front.addChild(hud)
        pauseButton()
        camera2 = aim()
        track(0)
        Paint.shared.tidy()
    }

    private func starNumber(_ pickup: Int) -> Int { level.map.pickups[..<pickup].filter { $0.kind == .star }.count }

    private func wave(_ s: SKSpriteNode, raised: Bool) {
        let frames = (0..<4).map { i in Paint.shared.texture("flag \(i) \(raised)") { PropArt.flag(i, raised: raised, $0) } }
        s.run(.repeatForever(.animate(with: frames, timePerFrame: 0.13)), withKey: "wave")
    }

    // MARK: Water, lava and wind

    private static let slide: SKShader = {
        let s = SKShader(source: """
        void main() {
            vec2 at = vec2(fract(v_tex_coord.x * a_repeat.x + u_time * a_speed.x), fract(v_tex_coord.y * a_repeat.y + u_time * a_speed.y));
            gl_FragColor = texture2D(u_texture, at) * v_color_mix.a;
        }
        """)
        s.attributes = [SKAttribute(name: "a_repeat", type: .vectorFloat2), SKAttribute(name: "a_speed", type: .vectorFloat2)]
        return s
    }()

    func sliding(_ s: SKSpriteNode, repeats: (Double, Double), speed: (Double, Double)) {
        s.shader = PlayScene.slide
        s.setValue(SKAttributeValue(vectorFloat2: [Float(repeats.0), Float(repeats.1)]), forAttribute: "a_repeat")
        s.setValue(SKAttributeValue(vectorFloat2: [Float(speed.0), Float(speed.1)]), forAttribute: "a_speed")
    }

    private func liquids(_ s: Scheme) {
        let map = level.map, t = PlayScene.t
        for (kind, lava) in [(Tile.water, false), (.lava, true)] {
            func airAbove(_ x: Int, _ y: Int) -> Bool { ![kind, .ground, .ice].contains(map.tile(x, y + 1)) }
            var left = Set(map.tiles.indices.filter { map.tiles[$0] == kind })
            while let start = left.min() {
                // One pool: everything joined together.
                var pool: Set<Int> = [start], queue = [start]
                left.remove(start)
                while let i = queue.popLast() {
                    for j in [i - 1, i + 1, i - map.width, i + map.width] where left.contains(j) && abs(j % map.width - i % map.width) <= 1 { left.remove(j); pool.insert(j); queue.append(j) }
                }
                let low = pool.map { $0 / map.width }.min()!, high = pool.map { $0 / map.width }.max()! + 1, deep = Double(high - low) * t
                let texture = Paint.shared.texture("liquid \(level.id) \(lava) \(low) \(high)") { WaterArt.body(deep, s, lava: lava, scale: $0) }
                var rows: [Int: [Range<Int>]] = [:]
                for y in low..<high {
                    let xs = pool.filter { $0 / map.width == y }.map { $0 % map.width }.sorted()
                    var from = xs[0], prior = xs[0]
                    for x in xs.dropFirst() + [Int.max] {
                        if x != prior + 1 || airAbove(x, y) != airAbove(prior, y) { rows[y, default: []].append(from..<(prior + 1)); from = x }
                        prior = x
                    }
                }
                let snap = { (v: Double) in Paint.shared.snap(v) }
                for bottom in low..<high { for run in rows[bottom]! where !(rows[bottom - 1]?.contains(run) ?? false) {
                    // Rows of the same width are one picture, and edges lie on whole pixels: water shows every seam.
                    var y = bottom
                    while rows[y + 1]?.contains(run) ?? false { y += 1 }
                    let open = airAbove(run.lowerBound, y)
                    let cut = open ? 12.0 : 0, from = snap(Double(bottom) * t), to = snap(Double(y + 1) * t - cut), left = snap(Double(run.lowerBound) * t), right = snap(Double(run.upperBound) * t)
                    let part = SKTexture(rect: CGRect(x: 0, y: Double(bottom - low) * t / deep, width: 1, height: (Double(y - bottom + 1) * t - cut) / deep), in: texture)
                    for (z, alpha) in lava ? [(50.0, 1.0)] : [(-3, 0.8), (50, 0.24)] {
                        let b = SKSpriteNode(texture: part, size: CGSize(width: right - left, height: to - from))
                        b.anchorPoint = .zero
                        b.alpha = alpha
                        land.addChild(b.at(left, from, z: z))
                    }
                    guard open else { continue }
                    for (isBack, z, alpha) in lava ? [(true, 12.0, 1.0), (false, 51, 1)] : [(true, -2, 0.9), (false, 51, 0.62)] {
                        let c = SKSpriteNode("crest \(level.id) \(lava) \(isBack)") { WaterArt.surface(s, lava: lava, scale: $0, back: isBack) }
                        c.size.width = Double(run.count) * t
                        c.anchorPoint = CGPoint(x: 0, y: 0.5)
                        c.alpha = alpha
                        land.addChild(c.at(Double(run.lowerBound) * t, Double(y + 1) * t - 12 + (isBack ? 5 : 0), z: z))
                        sliding(c, repeats: (Double(run.count) * t / WaterArt.crest, 1), speed: ((isBack ? -1 : 1) * (lava ? 0.05 : 0.12), 0))
                    }
                } }
            }
        }
        for b in stage.bubbles {
            let source = SKNode()
            source.position = CGPoint(x: b.x * t, y: b.y * t + 8)
            source.zPosition = 48
            land.addChild(source)
            source.run(.repeatForever(.sequence([.run { [weak source] in
                let r = [5.0, 8, 11].randomElement()!, s = SKSpriteNode("bubble \(r)") { PropArt.bubble(r, $0) }
                s.position.x = .random(in: -16...16)
                source?.addChild(s)
                s.run(.sequence([.group([.moveBy(x: .random(in: -18...18), y: 210, duration: 1.9), .fadeAlpha(to: 0, duration: 1.9).late]), .removeFromParent()]))
            }, .wait(forDuration: 0.17)])))
        }
    }

    private func currents() {
        let map = level.map, t = PlayScene.t
        for x in 0..<map.width {
            var y = 0
            while y < map.height {
                guard map.tile(x, y) == .wind else { y += 1; continue }
                let from = y
                while y < map.height, map.tile(x, y) == .wind { y += 1 }
                let s = SKSpriteNode("draught \(x % 3)") { scale in
                    let c = Canvas(64, 256, scale: scale)
                    var dice = Dice(x % 3 + 60)
                    for _ in 0..<5 {
                        let q = dice.roll(6, 58), at = dice.roll(0, 256), long = dice.roll(50, 120)
                        for turn in [-256.0, 0, 256] { c.line(P("M0 0 C4 \(-long * 0.3) -4 \(-long * 0.7) 0 \(-long)").placed(q, at + turn), Ink(0xfffdf0, 0.6), 3) }
                    }
                    return c.image
                }
                s.size.height = Double(y - from) * t
                s.anchorPoint = .zero
                s.alpha = 0.8
                land.addChild(s.at(Double(x) * t, Double(from) * t, z: 12))
                sliding(s, repeats: (1, Double(y - from) * t / 256), speed: (0, -0.9 - Double(x % 3) * 0.13))
            }
        }
    }

    private func flame(at p: CGPoint) {
        let f = SKSpriteNode("foe wisp 0 1.0", foot: FoeArt.feet) { FoeArt.paint(.wisp, 0, facing: 1, scale: $0) }
        f.setScale(0.8)
        f.run(.repeatForever(.sequence([.group([.scaleX(to: 0.72, duration: 0.16), .scaleY(to: 0.95, duration: 0.16)]), .group([.scaleX(to: 0.84, duration: 0.14), .scaleY(to: 0.76, duration: 0.14)])])))
        land.addChild(f.at(p.x, p.y, z: -19))
        let g = SKSpriteNode("glow") { PropArt.glow(190, Ink(0xffc060), $0) }
        g.alpha = 0.7
        land.addChild(g.at(p.x, p.y + 20, z: -21))
        g.run(.repeatForever(.sequence([.fadeAlpha(to: 0.5, duration: 0.3), .fadeAlpha(to: 0.75, duration: 0.24)])))
    }

    // MARK: Every frame

    override func update(_ now: TimeInterval) {
        let dt = before == 0 ? 1 / 60.0 : min(now - before, 0.1)
        if before != 0 { Debug.frame(now - before, clock) }
        before = now
        guard phase == .playing || phase == .over else { return }
        clock += dt
        var pad = phase == .playing ? hud.pad() | Controls.shared.pad() : Pad()
        slow = max(0, slow - dt)
        owed += dt * 120 * Double(Debug.speed) * (slow > 0 ? 0.12 : 1)
        let steps = min(Int(owed.rounded()), 12 * Debug.speed)
        owed = min(max(owed - Double(steps), -1), 1)
        for _ in 0..<steps {
            if let run = recorded { pad = Pad(bits: played < run.count ? run[played] : 0); played += 1 }
            stage.step(pad)
            for e in stage.events { react(e) }
        }
        show(pad, dt * (slow > 0 ? 0.12 : 1))
        track(dt)
        Debug.snap(self, clock)
        if let recorded { Debug.album(self, level.id, played, of: recorded.count) }
    }

    private func show(_ pad: Pad, _ dt: Double) {
        let t = PlayScene.t, h = stage.hero
        if !hero.riding {
            hero.position = CGPoint(x: h.p.x * t, y: h.p.y * t)
            hero.isHidden = h.mode == .lost && h.timer < (h.fainted ? 0.9 : 0.5)
        }
        hero.update(h, pad, dt, swing: h.rope >= 0 ? h.v.x : 0)

        for (i, r) in stage.ropes.enumerated() { ropes[i].zRotation = r.angle }
        for (i, l) in stage.lifts.enumerated() { lifts[i].position = CGPoint(x: (l.p.x + 1.5) * t, y: l.p.y * t) }
        for w in wheels { w.zRotation = -stage.time / Lift.turn * 2 * .pi }
        takeTurns()
        if let c = stage.chase { pursue(c, dt) }
        for (i, l) in stage.ledges.enumerated() where l.state != .whole || ledges[i].alpha < 1 || ledges[i].userData != nil {
            let at = level.map.ledgeCells[i], s = ledges[i], shaking = l.state == .shaking
            s.position = CGPoint(x: Double(at.x) * t + (shaking ? sin(clock * 70 + Double(i)) * 2.4 : 0), y: Double(at.y) * t)
            s.alpha = l.state == .gone ? 0 : min(1, s.alpha + dt * 5)
        }
        let spin = Paint.shared.texture("coin \(Int(clock * 9) % 6)") { PropArt.coin(Int(self.clock * 9) % 6, $0) }
        for (i, s) in pickups where level.map.pickups[i].kind == .coin && s.texture !== spin { s.texture = spin }

        creatures(dt)
        while shots.count < stage.shots.count { let s = SKSpriteNode(); s.zPosition = 34; land.addChild(s); shots.append(s) }
        while shots.count > stage.shots.count { shots.removeLast().removeFromParent() }
        for (i, shot) in stage.shots.enumerated() {
            let s = shots[i], spit = shot.kind == .spit
            let picture = Paint.shared.texture(spit ? "spit" : "feather") { spit ? PropArt.spit($0) : PropArt.feather($0) }
            s.show(picture)
            s.anchorPoint = CGPoint(x: 0.5, y: spit ? 0.5 : 0.85)
            s.position = CGPoint(x: shot.p.x * t, y: shot.p.y * t)
            s.zRotation = spit ? clock * 6 : shot.stuck ? s.zRotation : atan2(shot.v.y, shot.v.x) - .pi / 2
            s.alpha = min(1, shot.life * 3)
        }
        for v in veils {
            let near = h.playing && (0...1).contains { k in v.tiles.contains((cell(h.p.y + 0.2 + Double(k) * 0.9)) * level.map.width + cell(h.p.x)) }
            v.node.alpha = approach(v.node.alpha, near ? 0 : 1, dt * 5)
        }
        if let b = stage.boss { emperor(b) }
        // In front of the emperor the hint only shows until the first hit.
        hud.update(stage, dt, card: stage.boss.map { $0.hits < 5 } ?? false ? nil : stage.postcard.map { level.cards[$0] })
        hud.breath(stage.hero.underwater ? stage.hero.air : 1, at: CGPoint(x: hero.position.x + land.position.x, y: hero.position.y + land.position.y + 128))
    }

    private func creatures(_ dt: Double) {
        let t = PlayScene.t, reach = size.width / 2 / t + 3
        for (i, f) in stage.foes.enumerated() {
            let here = f.state != .gone && f.state != .hidden && abs(f.p.x - camera2.x / t) < reach
            guard here else { foes.removeValue(forKey: i)?.removeFromParent(); continue }
            let skin = FoeArt.skin(f.kind, level.realm), n = FoeArt.frames(skin)
            var frame = 0, facing = f.facing
            switch f.kind {
            case .walker, .prickly: frame = Int(abs(f.p.x) * 4.2) % 4
            case .flyer, .bobber: frame = Int(clock * (skin == .hornet ? 30 : 8) + f.phase * 4) % n
            case .jelly: frame = Int(clock * 5 + f.phase * 4) % 4; facing = 1
            case .goose:
                switch f.state {
                case .alert: frame = 4
                case .rush: frame = 5 + Int(clock * 13) % 2
                case .dazed: frame = 7 + Int(clock * 6) % 2
                default: frame = Int(abs(f.p.x) * 3.6) % 4
                }
            case .tumbler: frame = ((Int((f.p.x * 2.1 * f.facing).rounded(.down)) % 8) + 8) % 8
            case .roller: frame = f.state == .dazed ? 8 : ((Int((f.p.x * 2.9 * f.facing).rounded(.down)) % 8) + 8) % 8
            case .hopper: frame = f.v.y != 0 ? 1 : 0
            case .puffer: frame = min(3, Int(f.size * 3.4))
            case .spitter: frame = f.state == .alert ? 2 : Int(clock * 2) % 2
            case .wisp: frame = Int(clock * 12) % 2; facing = 1
            case .icicle: facing = 1
            }
            let s = foes[i] ?? {
                let s = SKSpriteNode()
                s.anchorPoint = CGPoint(x: FoeArt.feet.x / FoeArt.size.width, y: FoeArt.feet.y / FoeArt.size.height)
                s.zPosition = f.kind == .wisp ? 13 : 20
                land.addChild(s)
                foes[i] = s
                return s
            }()
            let picture = PlayScene.creature(skin, frame, facing)
            s.show(picture)
            s.position = CGPoint(x: f.p.x * t + (f.kind == .icicle && f.state == .alert ? sin(clock * 80) * 3 : 0), y: f.p.y * t)
            if f.kind == .wisp { s.yScale = f.v.y < 0 ? -1 : 1; s.position.y += f.v.y < 0 ? 44 : 0 }
        }
    }

    private func emperor(_ b: Pavo) {
        guard let pavo, let fan else { return }
        let t = PlayScene.t, look: PavoArt.Look, wide = b.state == .tell || b.state == .fan || b.state == .waiting
        switch b.state {
        case .waiting, .arrive, .rise, .hover, .rain, .shake: look = Int(clock * 9) % 2 == 0 ? .fly1 : .fly2
        case .strut: look = Int(clock * 6) % 2 == 0 ? .strut1 : .strut2
        case .tell, .fan: look = .call
        case .dive: look = .dive
        case .stuck: look = Int(clock * 7) % 2 == 0 ? .stuck1 : .stuck2
        case .reel: look = .dizzy
        case .beaten: look = .plucked
        }
        let picture = PlayScene.pavo(look, b.facing)
        pavo.show(picture)
        pavo.position = CGPoint(x: b.p.x * t + (b.state == .shake ? sin(clock * 90) * 4 : 0), y: b.p.y * t)
        let plumes = PlayScene.fan(b.hits)
        fan.show(plumes)
        fan.position = CGPoint(x: pavo.position.x - b.facing * 16, y: pavo.position.y + 62)
        let open = wide ? 1.0 : 0
        fan.setScale(approach(Double(fan.yScale), max(0.02, open), 0.14))
        fan.alpha = fan.yScale < 0.08 ? 0 : 1
    }

    // MARK: The camera

    private func aim() -> CGPoint {
        let t = PlayScene.t, h = stage.hero, w = size.width, tall = size.height
        let x = h.p.x * t + ahead, y = h.p.y * t + 96
        let limit = (Double(level.map.width) * t, max(Double(level.map.height) * t, tall))
        return CGPoint(x: min(max(x, w / 2), max(w / 2, limit.0 - w / 2)), y: min(max(y, tall / 2 + 26), max(tall / 2 + 26, limit.1 - tall / 2)))
    }

    private func track(_ dt: Double) {
        let h = stage.hero
        ahead += ((h.mode == .foot || h.mode == .swim ? h.facing * 120 + h.v.x * 10 : 0) - ahead) * min(1, dt * 1.9)
        let goal = aim()
        // Up and down only once he has landed, or is about to leave the picture.
        let steady = h.grounded || h.mode != .foot, off = abs(goal.y - camera2.y)
        camera2.x += (goal.x - camera2.x) * min(1, dt * 9)
        camera2.y += (goal.y - camera2.y) * min(1, dt * (steady ? 5 : off > 150 ? 7 : 1.1))
        shake = Motion.reduced ? 0 : max(0, shake - dt * 26)
        let paint = Paint.shared, jolt = (sin(clock * 91) * shake, sin(clock * 77) * shake)
        land.position = CGPoint(x: paint.snap(size.width / 2 - camera2.x + jolt.0), y: paint.snap(size.height / 2 - camera2.y + jolt.1))
        lights.position = land.position
        lamp?.position = CGPoint(x: hero.position.x + land.position.x, y: hero.position.y + land.position.y + 46)
        let floor = size.height / 2 + 26
        for s in strips {
            let x = (camera2.x * s.depth).truncatingRemainder(dividingBy: Backdrop.wide)
            s.node.position = CGPoint(x: paint.snap(-x), y: paint.snap(horizon + s.low - (camera2.y - floor) * s.depth))
        }
        blocksInView()
    }

    private static let block = (wide: 8, high: 12)

    /// The blocks of ground that touch the picture when the camera is at a point, and a few tiles beyond it.
    private func blocksAround(_ p: CGPoint, ahead: (Double, Double)) -> [SIMD2<Int32>] {
        let t = PlayScene.t, b = PlayScene.block, map = level.map
        func range(_ mid: Double, _ half: Double, _ n: Int, _ count: Int) -> ClosedRange<Int> {
            let low = min(max(0, Int((mid - half).rounded(.down)) / n), (count - 1) / n)
            return low...max(low, min(Int(mid + half) / n, (count - 1) / n))
        }
        return range(p.x / t, size.width / 2 / t + ahead.0, b.wide, map.width).flatMap { i in
            range(p.y / t, size.height / 2 / t + ahead.1, b.high, map.height).map { SIMD2(Int32(i), Int32($0)) }
        }
    }

    nonisolated private static func paint(_ k: SIMD2<Int32>, _ ground: Ground, _ scale: Double) -> (SKTexture, CGRect)? {
        let x = Int(k.x) * 8, y = Int(k.y) * 12
        return ground.block(x..<(x + 8), y..<(y + 12), scale: scale).map { (SKTexture(cgImage: $0.image), $0.frame) }
    }

    private func place(_ k: SIMD2<Int32>, _ made: (SKTexture, CGRect)?) {
        blocks[k] = .some(nil)
        guard let made else { return }
        let s = SKSpriteNode(texture: made.0, size: made.1.size)
        s.anchorPoint = .zero
        land.addChild(s.at(made.1.minX, made.1.minY, z: Double((k.x + k.y) % 2) * 0.01))
        blocks[k] = s
    }

    /// Paints the ground well before it comes into view, and drops it once it is far behind.
    private func blocksInView() {
        let ground = ground!, scale = Paint.shared.scale, id = loading
        for k in blocksAround(camera2, ahead: (10, 8)) where blocks.index(forKey: k) == nil {
            blocks[k] = .some(nil)
            Paint.shared.queue.async { [weak self] in
                let made = PlayScene.paint(k, ground, scale)
                DispatchQueue.main.async { if let self, self.loading == id { self.place(k, made) } }
            }
        }
        // What is already in the picture cannot wait.
        for k in blocksAround(camera2, ahead: (0, 0)) where blocks.index(forKey: k) == nil { place(k, PlayScene.paint(k, ground, scale)) }
        let keep = Set(blocksAround(camera2, ahead: (18, 16)))
        for (k, node) in blocks where !keep.contains(k) { if let node { node.removeFromParent(); blocks[k] = nil } }
    }

    // MARK: What happened

    func puff(_ p: Vec, _ n: Int, _ tone: Tone? = nil, spread: Double = 60, up: Double = 40, size k: Double = 1) {
        let tone = tone ?? ground.scheme.dust
        for i in 0..<n {
            let s = SKSpriteNode("puff \(i % 3) \(tone.light.r) \(tone.light.g)") { PropArt.puff(i % 3, tone, $0) }
            land.addChild(s.at(p.x * 64 + .random(in: -10...10), p.y * 64 + 6, z: 45))
            s.setScale(0.5 * k)
            let time = Double.random(in: 0.3...0.55)
            s.run(.sequence([.group([.moveBy(x: .random(in: -spread...spread), y: .random(in: 4...up), duration: time).out, .scale(to: 0.1, duration: time), .rotate(byAngle: .random(in: -2...2), duration: time)]), .removeFromParent()]))
        }
    }

    private func burst(_ p: Vec, _ ink: Ink, _ n: Int = 10, reach: Double = 70) {
        for i in 0..<n {
            let s = SKSpriteNode("spark \(ink.r) \(ink.g) \(ink.b)") { k in
                let c = Canvas(16, 16, scale: k, origin: CGPoint(x: 8, y: 8))
                c.fill(Motif.star.placed(0, 0, 0.32), ink)
                return c.image
            }
            let a = Double(i) / Double(n) * 2 * .pi
            land.addChild(s.at(p.x * 64, p.y * 64, z: 46))
            s.run(.sequence([.group([.moveBy(x: cos(a) * reach, y: sin(a) * reach, duration: 0.45).out, .scale(to: 0.2, duration: 0.45), .rotate(byAngle: 3, duration: 0.45)]), .removeFromParent()]))
        }
    }

    /// What it sounds like when Tom comes down where he is now.
    private var floor: Effect {
        switch (stage.hero.surface, level.realm) {
        case (.ice, _): .landIce
        case (.plank, _), (.timber, _), (.beatA, _), (.beatB, _): .landWood
        case (_, .hush): .landSnow
        case (_, .mist) where level.mood != .cave: .landLeaf
        case (_, .coral) where level.mood != .cave, (_, .sol) where level.mood != .cave: .landSand
        default: .landStone
        }
    }

    private func react(_ e: Event) {
        let sound = Sound.shared, s = ground.scheme
        switch e {
        case .jump(let p): puff(p, 3, spread: 26, up: 12); sound.play(.jump)
        case .airJump(let p): hero.somersault(); puff(p, 5, spread: 44, up: 8); sound.play(.airJump)
        case .land(let p, let v):
            hero.landedHard(v)
            puff(p, v > 11 ? 5 : 2, spread: 50, up: 14)
            sound.play(floor, min(1, 0.45 + v / 30))
        case .stomp(let p): puff(p, 6); burst(p, Ink(0xfff6dc), 8, reach: 54); sound.play(.stomp); Haptics.bump(0.8); felled(p)
        case .spring(let p):
            sound.play(.spring); Haptics.bump(0.6)
            guard let pad = springs[SIMD2(Int32(cell(p.x)), Int32(cell(p.y - 0.5)))] else { break }
            let mist = level.realm == .mist, realm = level.realm
            let pictures = [true, false].map { q in Paint.shared.texture("spring \(mist) \(q)") { PropArt.spring(realm, pressed: q, $0) } }
            pad.run(.sequence([.setTexture(pictures[0]), .wait(forDuration: 0.1), .setTexture(pictures[1]), .scaleY(to: 1.16, duration: 0.05), .scaleY(to: 1, duration: 0.14)]))
        case .clang(let p): burst(p, Ink(0xffd25e), 6, reach: 44); sound.play(.clang)
        case .coin(let p): take(p); burst(p, Ink(0xffd25e), 5, reach: 30); sound.play(.coin); hud.bump(.coins)
        case .star(let p): take(p); burst(p, Ink(0xffe27a), 16, reach: 120); sound.play(.star, take: stage.count(.star) - 1); hud.bump(.stars); Haptics.bump(1); slow = 0.16
        case .heart(let p): take(p); burst(p, Ink(0xff7a5a), 10); sound.play(.heart)
        case .flag(let p):
            for (i, f) in flags.enumerated() where i <= stage.flag { wave(f, raised: true) }
            burst(p + Vec(x: 0.4, y: 1.4), Ink(0xec4a2f), 12); sound.play(.flag)
        case .breath(let p): burst(p + Vec(y: 0.8), Ink(0xe6fbf6), 8, reach: 40); sound.play(.breath)
        case .hurt(let p): puff(p + Vec(y: 0.6), 5); sound.play(.hurt); shake = 9; slow = 0.1; Haptics.bump(1); hud.bump(.hearts)
        case .lost(let p): puff(p + Vec(y: 0.4), 8, spread: 80, up: 90); sound.play(.lost); hud.bump(.hearts)
        case .respawn(let p): puff(p, 6, up: 70); sound.play(.grab)
        case .splash(let p, let v): puff(p + Vec(y: 0.7), min(9, 3 + Int(v / 2)), Tone(dark: s.water[0], light: s.water[0].mixed(Ink(0xffffff), 0.7)), spread: 60, up: 90); sound.play(.splash)
        case .stroke(let p):
            sound.play(.stroke)
            for _ in 0..<3 {
                let b = SKSpriteNode("bubble 5.0") { PropArt.bubble(5, $0) }
                land.addChild(b.at(p.x * 64 + .random(in: -20...20), p.y * 64 + .random(in: 0...40), z: 48))
                b.run(.sequence([.group([.moveBy(x: 0, y: 70, duration: 0.8), .fadeOut(withDuration: 0.8)]), .removeFromParent()]))
            }
        case .grab: sound.play(.grab)
        case .release: hero.somersault(); sound.play(.jump)
        case .crack: sound.play(level.map.icy ? .iceCrack : .crack)
        case .crumble(let p): puff(p, 3, Tone(dark: s.crumble.dark, light: s.crumble.light), spread: 30, up: 6); sound.play(.crumble)
        case .shatter(let p): puff(p, 5, Tone(0x8fc4e0, 0xf2fcff)); sound.play(.shatter)
        case .honk: sound.play(.honk)
        case .spit: sound.play(.spit)
        case .splat(let p): puff(p, 3, Tone(0x4a7a2c, 0xc3e05a), spread: 24, up: 14, size: 0.7)
        case .sizzle(let p): sound.play(.sizzle, near(p))
        case .tumble(let p): sound.play(.rumble, near(p) * 0.6)
        case .key(let p): take(p); burst(p, Ink(0xffd25e), 14, reach: 90); sound.play(.key); hud.bump(.stars); Haptics.bump(0.8)
        case .gates: openGates()
        case .turn: if turners.contains(where: { abs(Double($0.x) - stage.hero.p.x) < 13 && abs(Double($0.y) - stage.hero.p.y) < 9 }) { sound.play(.turn) }
        case .depart: sound.play(.depart)
        case .chase: sound.play(.rumble); shake = 14; Haptics.bump(1)
        case .escaped: sound.play(.flag)
        case .bossFan: sound.play(.fan); shake = 5
        case .bossRise: sound.play(.rise)
        case .bossLand(let p): shake = 16; puff(p, 9, spread: 130, up: 40); sound.play(.slam); Haptics.bump(1)
        case .bossHit(let p, let left):
            shake = 12; slow = 0.22; burst(p, Ink(0xffe27a), 18, reach: 150); sound.play(.hit); Haptics.bump(1); hud.bump(.boss)
            plume(p)
            if left == 0 { Sound.shared.music(nil) }
        case .bossBeaten: sound.play(.ray)
        case .won(let p): arrive(p)
        }
    }

    private func near(_ p: Vec) -> Double { max(0, 1 - abs(p.x - stage.hero.p.x) / 16) * 0.8 }

    private func take(_ p: Vec) {
        guard let i = pickups.first(where: { level.map.pickups[$0.key].p == p })?.key, let s = pickups.removeValue(forKey: i) else { return }
        s.removeAllActions()
        s.run(.sequence([.group([.moveBy(x: 0, y: 40, duration: 0.18).out, .scale(to: 1.4, duration: 0.18), .fadeOut(withDuration: 0.2)]), .removeFromParent()]))
    }

    /// A creature that has been stomped tumbles out of the picture.
    private func felled(_ p: Vec) {
        for (i, f) in stage.foes.enumerated() where f.state == .gone {
            guard let s = foes.removeValue(forKey: i) else { continue }
            s.zPosition = 52
            s.run(.sequence([.group([.sequence([.moveBy(x: 0, y: 50, duration: 0.16).out, .moveBy(x: 0, y: -900, duration: 0.75).into]),
                                     .moveBy(x: stage.hero.facing * 90, y: 0, duration: 0.9), .rotate(byAngle: -stage.hero.facing * 5, duration: 0.9), .scaleY(to: 0.7, duration: 0.08)]), .removeFromParent()]))
        }
    }

    /// A golden plume flies back to the sun.
    private func plume(_ p: Vec) {
        let s = SKSpriteNode("feather golden") { PropArt.feather($0, golden: true) }
        s.position = CGPoint(x: p.x * 64 + land.position.x, y: p.y * 64 + land.position.y)
        s.zPosition = 300
        front.addChild(s)
        let sun = CGPoint(x: size.width * 0.7, y: 300 + (size.height - 300) * 0.55)
        s.run(.sequence([.group([.move(to: sun, duration: 1).into, .rotate(byAngle: 9, duration: 1), .scale(to: 0.5, duration: 1)]), .removeFromParent()]))
        guard !Motion.reduced else { return }
        let flash = SKSpriteNode(color: SKColor(Ink(0xffe9a0)), size: size)
        flash.anchorPoint = .zero
        flash.alpha = 0
        flash.zPosition = 290
        front.addChild(flash)
        flash.run(.sequence([.wait(forDuration: 0.95), .fadeAlpha(to: 0.55, duration: 0.08), .fadeOut(withDuration: 0.5), .removeFromParent()]))
    }

    // MARK: Arriving

    private func arrive(_ p: Vec) {
        phase = .over
        Controls.shared.letGo()
        Sound.shared.music(nil)
        hud.leave()
        buttons.last?.isHidden = true
        let stars = stage.stars, coins = stage.coins, time = stage.time
        Progress.shared.finish(level.id, stars: stars, coins: coins, time: time)
        var wait = 1.5
        if level.map.first("E") != nil, let balloon = exit {
            // Into the basket and away.
            Sound.shared.play(.win)
            hero.riding = true
            balloon.zPosition = 31
            hero.run(.sequence([.move(to: CGPoint(x: p.x * 64, y: p.y * 64 + 30), duration: 0.35).out, .wait(forDuration: 0.25), .moveBy(x: 60, y: 900, duration: 3.4).into]))
            balloon.removeAllActions()
            balloon.run(.sequence([.wait(forDuration: 0.6), .moveBy(x: 60, y: 900, duration: 3.4).into]))
            wait = 1.9
        } else if let ray = exit {
            Sound.shared.play(.ray)
            shine(at: CGPoint(x: p.x * 64, y: p.y * 64 + 80))
            ray.removeAllActions()
            ray.run(.sequence([.group([.move(to: CGPoint(x: p.x * 64, y: p.y * 64 + 190), duration: 0.7).out, .scale(to: 1.5, duration: 0.7)]), .repeatForever(.rotate(byAngle: 1, duration: 1))]))
            wait = 2.2
        } else { Sound.shared.play(.win); wait = 1.6 }
        run(.sequence([.wait(forDuration: wait), .run { [weak self] in
            guard let self else { return }
            self.phase = .over
            self.clearButtons()
            self.results(stars, coins, time)
        }]))
    }

    private func shine(at p: CGPoint) {
        let r = SKSpriteNode("sunburst") { k in
            let c = Canvas(900, 900, scale: k * 0.6, origin: CGPoint(x: 450, y: 450))
            c.speckle(Motif.rays(18, 0, 0, from: 40, to: 440), Ink(0xfff0b0)) { x, y in 0.9 * max(0, 1 - hypot(x, y) / 440) }
            return c.image
        }
        r.size = CGSize(width: 900, height: 900)
        r.setScale(0.1)
        land.addChild(r.at(p.x, p.y, z: 28))
        r.run(.group([.scale(to: 1.5, duration: 0.8).out, .repeatForever(.rotate(byAngle: 0.5, duration: 1))]))
    }

    private func results(_ stars: [Bool], _ coins: Int, _ time: Double) {
        let all = level.map.pickups.filter { $0.kind == .coin }.count
        let page = Passport(level, stars: stars, coins: coins, of: all, time: time)
        page.position = CGPoint(x: size.width / 2, y: size.height / 2 + 30)
        page.zPosition = 600
        page.name = "results"
        addChild(page)
        page.alpha = 0
        page.setScale(0.9)
        page.run(.group([.fadeIn(withDuration: 0.25), .scale(to: 1, duration: 0.25).out]))
        page.reveal()
        let row = SKNode(), last = level.realm == .palace
        row.position = CGPoint(x: size.width / 2, y: size.height / 2 - 268)
        row.zPosition = 610
        addChild(row)
        let next = PosterButton(last ? Text.carryOn : Text.next, .main, width: 250) { [level] in
            last ? Director.shared.show(StoryScene(ending: true)) : Director.shared.play(level.id + 1)
        }
        let again = PosterButton(Text.again, width: 220) { [level] in Director.shared.play(level.id) }
        let map = PosterButton(Text.map, width: 300) { Director.shared.show(GalleryScene()) }
        for (b, x) in [(again, -290.0), (next, -40), (map, 250)] { b.position.x = x; add(b, to: row, first: b === next) }
    }

    // MARK: Pausing

    func pauseGame() {
        guard phase == .playing, recorded == nil else { return }
        phase = .paused
        Controls.shared.letGo()
        let veil = SKSpriteNode(color: SKColor(Ink(0x10182f, 0.62)), size: size)
        veil.anchorPoint = .zero
        veil.name = "pause"
        veil.zPosition = 700
        addChild(veil)
        let title = SKLabelNode.poster(Text.paused, 62, font: Lettering.heavy)
        title.position = CGPoint(x: size.width / 2, y: size.height / 2 + 178)
        title.zPosition = 1
        veil.addChild(title)
        clearButtons()
        let rows: [(String, PosterButton.Style, () -> Void)] = [
            (Text.resume, .main, { [weak self] in self?.resume() }),
            (Text.again, .plain, { [level] in Director.shared.play(level.id) }),
            (Text.map, .plain, { Director.shared.show(GalleryScene()) }),
        ]
        for (i, r) in rows.enumerated() {
            let b = PosterButton(r.0, r.1, width: 330, action: r.2)
            b.position = CGPoint(x: size.width / 2, y: size.height / 2 + 100 - Double(i) * 80)
            b.zPosition = 2
            add(b, to: veil, first: i == 0)
        }
        for (i, s) in Icon.settings.enumerated() {
            let b = Icon.toggle(s) { Sound.shared.settingsChanged() }
            b.position = CGPoint(x: size.width / 2 + (Double(i) - Double(Icon.settings.count - 1) / 2) * 84, y: size.height / 2 - 158)
            b.zPosition = 2
            add(b, to: veil)
        }
    }

    private func pauseButton() {
        let b = PosterButton("", .round, width: 56, height: 56, picture: Icon.node("pause", 26)) { [weak self] in self?.pauseGame() }
        b.position = CGPoint(x: size.width / 2, y: size.height - 48 - Director.shared.safe.top)
        add(b, to: front, focus: false)
    }

    private func resume() {
        childNode(withName: "pause")?.removeFromParent()
        clearButtons()
        pauseButton()
        before = 0
        phase = .playing
    }

    // MARK: Input

    override func key(_ k: Controls.Key) {
        switch phase {
        case .playing: if k == .back { pauseGame() }
        case .paused: k == .back ? resume() : super.key(k)
        default: super.key(k)
        }
    }

    override func deviceChanged() { super.deviceChanged(); hud?.deviceChanged() }

    override func pointerDown(_ id: ObjectIdentifier, _ p: CGPoint) -> Bool {
        if super.pointerDown(id, p) { return true }
        if phase == .playing { hud.press(id, p) } else if phase == .card { early[id] = p }
        return false
    }
    override func pointerMoved(_ id: ObjectIdentifier, _ p: CGPoint) { super.pointerMoved(id, p); if phase == .playing { hud.move(id, p) } }
    override func pointerUp(_ id: ObjectIdentifier, _ p: CGPoint) { early[id] = nil; hud?.release(id); super.pointerUp(id, p) }
}

extension SKAction {
    var eased: SKAction { timingMode = .easeInEaseOut; return self }
    var out: SKAction { timingMode = .easeOut; return self }
    var into: SKAction { timingMode = .easeIn; return self }
    /// Only at the end of its time.
    var late: SKAction { timingFunction = { max(0, $0 * 3 - 2) }; return self }
}

/// People who ask their device for less movement get no shaking and no flashes.
@MainActor
enum Motion {
    static var reduced: Bool {
        #if os(iOS)
        UIAccessibility.isReduceMotionEnabled
        #else
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        #endif
    }
}

@MainActor
enum Haptics {
    static func bump(_ strength: Double) {
        #if os(iOS)
        guard Progress.shared.setting("haptics") else { return }
        UIImpactFeedbackGenerator(style: strength > 0.9 ? .heavy : .medium).impactOccurred(intensity: strength)
        #endif
    }
}
