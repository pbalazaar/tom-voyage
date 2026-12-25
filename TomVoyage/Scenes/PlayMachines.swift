import SpriteKit

/// Everything in a level that moves by itself: lifts, wheels and carriages, blocks that take turns, gates, and whatever
/// comes after Tom.
extension PlayScene {
    func machines() {
        let t = Ground.tile, realm = level.realm
        for hub in stage.hubs {
            land.addChild(SKSpriteNode("stand \(realm)", foot: CGPoint(x: 165, y: 452)) { PropArt.stand(realm, $0) }.at(hub.x * t, hub.y * t, z: -6))
            let w = SKSpriteNode("wheel \(realm)") { PropArt.wheel(realm, $0) }
            land.addChild(w.at(hub.x * t, hub.y * t, z: -5))
            wheels.append(w)
        }
        for l in stage.lifts {
            let s: SKSpriteNode, x = (l.p.x + Lift.width / 2) * t, y = l.p.y * t
            switch l.way {
            case .line:
                s = SKSpriteNode("lift \(realm) 0", foot: CGPoint(x: 112, y: 48)) { PropArt.lift(realm, 0, $0) }
                if realm == .sol { s.run(.repeatForever(.animate(with: (0..<4).map { i in Paint.shared.texture("lift \(realm) \(i)") { PropArt.lift(realm, i, $0) } }, timePerFrame: 0.14))) }
            case .wheel: s = SKSpriteNode("seat \(realm)", foot: CGPoint(x: 108, y: 42)) { PropArt.seat(realm, $0) }
            case .ride(let until):
                s = SKSpriteNode("carriage \(realm) 0", foot: PropArt.carriageFoot) { PropArt.carriage(realm, 0, $0) }
                s.run(.repeatForever(.animate(with: (0..<4).map { i in Paint.shared.texture("carriage \(realm) \(i)") { PropArt.carriage(realm, i, $0) } }, timePerFrame: 0.14)))
                if [.ember, .hush].contains(realm) {
                    // The cable it hangs from.
                    let from = (l.home.x - 1) * t, cable = SKSpriteNode(color: SKColor(ground.scheme.frame), size: CGSize(width: (until + Lift.width + 1) * t - from, height: 4))
                    cable.anchorPoint = CGPoint(x: 0, y: 0.5)
                    land.addChild(cable.at(from, y + 301, z: -7))
                }
            }
            // A carriage passes behind the rock.
            if case .ride = l.way { s.zPosition = -1 } else { s.zPosition = 9 }
            s.position = CGPoint(x: x, y: y)
            land.addChild(s)
            lifts.append(s)
        }
        for g in level.map.gates where !stage.unlocked {
            let s = SKSpriteNode("gate \(g.high)", foot: CGPoint(x: 42, y: 5)) { PropArt.gate(g.high, $0) }
            land.addChild(s.at((Double(g.x) + 0.5) * t, Double(g.y) * t, z: 9))
            gates.append(s)
        }
        for y in 0..<level.map.height { for x in 0..<level.map.width where [.beatA, .beatB].contains(level.map.tile(x, y)) {
            let there = stage.whole(x, y), s = SKSpriteNode(texture: block(x, y, there))
            s.fit()
            s.anchorPoint = CGPoint(x: 4 / 72.0, y: 4 / 72.0)
            land.addChild(s.at(Double(x) * t, Double(y) * t, z: 7))
            turners.append((s, x, y, there))
        } }
    }

    private func block(_ x: Int, _ y: Int, _ there: Bool) -> SKTexture {
        let sun = level.map.tile(x, y) == .beatA
        return Paint.shared.texture("block \(sun) \(there)") { PropArt.block(sun: sun, there: there, $0) }
    }

    /// The blocks that are leaving tremble, and those about to come begin to glow.
    func takeTurns() {
        guard !turners.isEmpty else { return }
        let phase = stage.tick % Stage.turn, sun = stage.tick / Stage.turn % 2 == 0, pulse = 0.5 + 0.5 * sin(clock * 22)
        for i in turners.indices where abs(Double(turners[i].x) * 64 - camera2.x) < size.width / 2 + 100 {
            let b = turners[i], there = stage.whole(b.x, b.y), own = (level.map.tile(b.x, b.y) == .beatA) == sun
            if there != b.there {
                turners[i].there = there
                b.node.texture = block(b.x, b.y, there)
                if there { b.node.run(.sequence([.scale(to: 1.07, duration: 0.05), .scale(to: 1, duration: 0.1)])) }
            }
            b.node.alpha = there ? (own ? (phase > Stage.turn - 40 ? 0.78 + 0.22 * pulse : 1) : 0.35 + 0.5 * pulse) : (!own && phase > Stage.turn - 60 ? 0.65 + 0.35 * pulse : 0.55)
        }
    }

    /// All the keys are found.
    func openGates() {
        Sound.shared.play(.gate)
        for g in gates {
            g.run(.sequence([.wait(forDuration: 0.35), .group([.moveBy(x: 0, y: g.size.height * 0.8, duration: 1).into, .sequence([.wait(forDuration: 0.5), .fadeOut(withDuration: 0.5)])]), .removeFromParent()]))
        }
        gates = []
    }

    // MARK: What comes after him

    func chaser(_ c: Chase, _ s: Scheme) {
        let n = SKNode(), t = Ground.tile, map = level.map
        n.zPosition = 52
        n.isHidden = true
        if c.upward {
            // Lava, from wall to wall.
            let row = min(map.height - 1, cell(c.from) + 6), open = (0..<map.width).filter { ![.ground, .ice].contains(map.tile($0, row)) }
            let left = Double(open.first ?? 0) * t, wide = Double((open.last ?? map.width - 1) + 1) * t - left
            let body = SKSpriteNode("lava rising") { WaterArt.body(1100, s, lava: true, scale: $0) }
            body.size.width = wide
            body.anchorPoint = CGPoint(x: 0, y: 1)
            n.addChild(body.at(left, -12))
            sliding(body, repeats: (wide / WaterArt.crest, 1), speed: (0.02, 0))
            for isBack in [true, false] {
                let crest = SKSpriteNode("lava crest \(isBack)") { WaterArt.surface(s, lava: true, scale: $0, back: isBack) }
                crest.size.width = wide
                crest.anchorPoint = CGPoint(x: 0, y: 0.5)
                n.addChild(crest.at(left, isBack ? -7 : -12, z: isBack ? -1 : 1))
                sliding(crest, repeats: (wide / WaterArt.crest, 1), speed: (isBack ? -0.05 : 0.05, 0))
            }
        } else {
            let tone = s.dust
            for layer in [1, 0] {
                let bank = SKSpriteNode("bank \(level.realm) \(layer)") { PropArt.bank(layer == 0 ? tone : tone.mixed(tone.dark, 0.35), layer, $0 * 0.7) }
                bank.size = CGSize(width: PropArt.bankSize.width, height: PropArt.bankSize.height)
                // Its furthest bulge is where it catches him.
                bank.anchorPoint = CGPoint(x: (440 + Double(layer) * 70) / PropArt.bankSize.width, y: 0.5)
                bank.name = "bank"
                n.addChild(bank.at(layer == 0 ? 0 : 16, 0, z: layer == 0 ? 1 : 0))
                bank.run(.repeatForever(.sequence([.moveBy(x: 16, y: layer == 0 ? 22 : -20, duration: 0.5 + Double(layer) * 0.13).eased, .moveBy(x: -16, y: layer == 0 ? -22 : 20, duration: 0.5 + Double(layer) * 0.13).eased])))
            }
            let behind = SKSpriteNode(color: SKColor(tone.dark), size: CGSize(width: 2600, height: 1400))
            behind.anchorPoint = CGPoint(x: 1, y: 0.5)
            n.addChild(behind.at(-412, 0, z: 2))
        }
        land.addChild(n)
        pursuer = n
    }

    func pursue(_ c: Chase, _ dt: Double) {
        guard let n = pursuer else { return }
        let t = Ground.tile
        if c.on {
            n.isHidden = false
            n.alpha = min(1, n.alpha + dt * 4)
            n.position = c.upward ? CGPoint(x: 0, y: c.at * t) : CGPoint(x: c.at * t, y: camera2.y)
            let gap = (c.upward ? stage.hero.p.y : stage.hero.p.x) - c.at, close = max(0, 1 - gap / 14)
            shake = max(shake, 1 + close * 3)
            rumbled -= dt
            if rumbled <= 0 { rumbled = 0.42; Sound.shared.play(.rumble, 0.25 + close * 0.6) }
            if !c.upward, Int(clock * 20) % 3 == 0 { puff(Vec(x: c.at + 1.2, y: stage.hero.p.y + .random(in: -1...2)), 1, spread: 120, up: 60, size: 1.6) }
        } else if !n.isHidden {
            // It has given up, and sinks back.
            if c.upward { n.position.y -= dt * 200 } else { n.position = CGPoint(x: n.position.x - dt * 420, y: camera2.y) }
            n.alpha = max(0, n.alpha - dt * 0.7)
            if n.alpha == 0 { n.isHidden = true }
        }
    }

    // MARK: Light and dark

    /// Night without a moon: only what the lantern reaches can be seen, and the flags and keys further on.
    func nightfall() {
        let n = SKNode(), ink = Ink(0x070b1c), wide = 1500.0
        n.zPosition = 390
        let ring = SKSpriteNode("lantern") { k in
            let c = Canvas(wide, wide, scale: k * 0.5, origin: CGPoint(x: wide / 2, y: wide / 2)), all = CGPath(rect: CGRect(x: -wide / 2, y: -wide / 2, width: wide, height: wide), transform: nil)
            c.speckle(all, ink) { x, y in let r = hypot(x, y); return r < 250 ? 0 : min(1, pow((r - 250) / 250, 1.3)) }
            c.speckle(ellipse(0, 0, 300), Ink(0xffd98a, 0.16)) { x, y in max(0, 1 - hypot(x, y) / 300) * 0.8 }
            return c.image
        }
        ring.size = CGSize(width: wide, height: wide)
        ring.run(.repeatForever(.sequence([.scale(to: 1.02, duration: 0.5).eased, .scale(to: 0.985, duration: 0.42).eased])))
        n.addChild(ring)
        for (x, y, w, h) in [(-1.0, 0.0, 2000.0, 5000.0), (1, 0, 2000, 5000), (0, -1, wide, 2000), (0, 1, wide, 2000)] {
            let s = SKSpriteNode(color: SKColor(ink), size: CGSize(width: w, height: h))
            n.addChild(s.at(x * (wide * 0.49 + w / 2), y * (wide * 0.49 + h / 2)))
        }
        addChild(n)
        lamp = n
        lights.zPosition = 395
        addChild(lights)
        let exits = stage.exit.map { [$0 + Vec(y: 1.4)] } ?? []
        for p in stage.flags.map({ $0 + Vec(y: 1) }) + level.map.pickups.enumerated().filter({ $1.kind == .key && !stage.taken[$0] }).map(\.element.p) + exits {
            let g = SKSpriteNode("glow small") { PropArt.glow(64, Ink(0xffd98a), $0) }
            g.alpha = 0.5
            g.run(.repeatForever(.sequence([.fadeAlpha(to: 0.3, duration: 0.8).eased, .fadeAlpha(to: 0.6, duration: 0.8).eased])))
            lights.addChild(g.at(p.x * 64, p.y * 64))
        }
    }

    func fireflies() {
        let n = SKNode()
        n.zPosition = 38
        addChild(n)
        for i in 0..<16 {
            let f = SKSpriteNode("firefly") { PropArt.glow(20, Ink(0xe6ff9a), $0) }, wide = size.width, high = size.height
            f.position = CGPoint(x: .random(in: 0...wide), y: .random(in: 160...high - 60))
            f.alpha = 0
            n.addChild(f)
            f.run(.repeatForever(.sequence([.wait(forDuration: Double(i % 5) * 0.4), .group([.moveBy(x: .random(in: -90...90), y: .random(in: -50...50), duration: 2.4).eased, .sequence([.fadeAlpha(to: 0.95, duration: 0.7), .wait(forDuration: 0.6), .fadeOut(withDuration: 1.1)])]),
                                            .run { [weak f] in f?.position = CGPoint(x: .random(in: 0...wide), y: .random(in: 160...high - 60)) }])))
        }
    }
}
