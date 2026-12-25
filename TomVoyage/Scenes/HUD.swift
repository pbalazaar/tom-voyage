import SpriteKit

/// Hearts, coins and stars, the postcards, and the buttons for thumbs.
final class HUD: SKNode {
    enum Part { case hearts, coins, stars, boss }
    private let size: CGSize, level: Level
    private var hearts: [SKSpriteNode] = [], stars: [SKSpriteNode] = [], plumes: [SKSpriteNode] = [], locks: [SKSpriteNode] = []
    private let coins = SKLabelNode.poster("0", 30, align: .left)
    private let left = SKNode(), right = SKNode(), middle = SKNode(), thumbs = SKNode()
    private var shown = (hearts: -1, coins: -1, stars: -1, boss: -1)
    private let ring = SKShapeNode(), ringBack = SKShapeNode()
    private var card: SKNode?, cardText: String?
    private var touches: [ObjectIdentifier: Controls.Key] = [:], keys: [Controls.Key: SKNode] = [:]
    private var vertical = false, onBoards = false, drop = false

    init(_ level: Level, _ stage: Stage, _ size: CGSize) {
        self.level = level
        self.size = size
        super.init()
        let safe = Director.shared.safe, top = size.height - 48 - safe.top
        for (n, x) in [(left, 24 + max(safe.left, 8)), (right, size.width - 24 - max(safe.right, 8)), (middle, size.width / 2)] { n.position = CGPoint(x: x, y: top); addChild(n) }
        left.addChild(HUD.pill(204, at: 102))
        for i in 0..<Feel.hearts {
            let s = SKSpriteNode("small heart true") { PropArt.heart($0 * 0.82) }
            s.setScale(0.82)
            s.fit()
            left.addChild(s.at(30 + Double(i) * 36, 0, z: 1))
            hearts.append(s)
        }
        right.addChild(HUD.pill(118, at: -59))
        let coin = SKSpriteNode("coin 0") { PropArt.coin(0, $0) }
        right.addChild(coin.at(-94, 0, z: 1))
        coins.verticalAlignmentMode = .center
        coins.position = CGPoint(x: -70, y: 1)
        coins.zPosition = 1
        right.addChild(coins)
        if level.realm != .palace {
            right.addChild(HUD.pill(132, at: -200))
            for i in 0..<3 { let s = SKSpriteNode(); right.addChild(s.at(-240 + Double(i) * 40, 0, z: 1)); stars.append(s) }
            if stage.keys > 0 {
                let wide = 26 + Double(stage.keys) * 38
                right.addChild(HUD.pill(wide, at: -276 - wide / 2))
                for i in 0..<stage.keys {
                    let s = SKSpriteNode("small key") { PropArt.key($0 * 0.6) }
                    right.addChild(s.at(-276 - wide + 32 + Double(i) * 38, 0, z: 1))
                    locks.append(s)
                }
            }
        } else {
            right.addChild(HUD.pill(196, at: -232))
            for i in 0..<5 {
                let s = SKSpriteNode("feather golden") { PropArt.feather($0, golden: true) }
                s.setScale(0.42)
                right.addChild(s.at(-300 + Double(i) * 34, 0, z: 1))
                plumes.append(s)
            }
        }
        for (r, w, ink) in [(ringBack, 9.0, Ink(0x10182f, 0.75)), (ring, 6, Ink(0x9ff0ec))] {
            r.lineWidth = w
            r.strokeColor = SKColor(ink)
            r.fillColor = .clear
            r.lineCap = .round
            r.isHidden = true
            addChild(r)
        }
        ring.zPosition = 1
        ringBack.path = CGPath(ellipseIn: CGRect(x: -17, y: -17, width: 34, height: 34), transform: nil)

        // Thumbs: run on the left, jump on the right.
        thumbs.alpha = 0.62
        addChild(thumbs)
        let l = max(safe.left, 20), r = size.width - max(safe.right, 20), b = 92 + safe.bottom * 0.5
        for (key, x, y, k) in [(Controls.Key.left, l + 74, b, 58.0), (.right, l + 210, b, 58), (.jump, r - 92, b + 8, 72), (.up, r - 238, b + 60, 46), (.down, r - 238, b - 42, 46)] {
            let n = SKNode()
            n.position = CGPoint(x: x, y: y)
            n.addChild(SKSpriteNode("thumb \(k)") { scale in
                let c = Canvas(k * 2 + 8, k * 2 + 8, scale: scale, origin: CGPoint(x: k + 4, y: k + 4))
                c.form(ellipse(0, 0, k), Tone(0x0b1430, 0x22355f), 5, 4)
                c.line(ellipse(0, 0, k - 6), Ink(0xfff6dc, 0.6), 2)
                return c.image
            })
            let picture = Icon.node("\(key)", k * 0.62)
            picture.zPosition = 1
            n.addChild(picture)
            thumbs.addChild(n)
            keys[key] = n
        }
        deviceChanged()
        update(stage, 0, card: nil)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    static func pill(_ width: Double, at x: Double) -> SKSpriteNode {
        let s = SKSpriteNode("pill \(width)") { k in
            let c = Canvas(width + 4, 54, scale: k, origin: CGPoint(x: 2, y: 2))
            c.form(rounded(0, 0, width, 50, 25), Tone(0x0b1430, 0x1a2a55), 4, 3)
            return c.image
        }
        s.position.x = x
        return s
    }

    func update(_ stage: Stage, _ dt: Double, card text: String?) {
        if shown.hearts != stage.hero.hearts {
            shown.hearts = stage.hero.hearts
            for (i, s) in hearts.enumerated() {
                let full = i < max(0, shown.hearts)
                s.texture = Paint.shared.texture("small heart \(full)") { PropArt.heart($0 * 0.82, full: full) }
            }
        }
        if shown.coins != stage.coins { shown.coins = stage.coins; coins.text = "\(stage.coins)" }
        let found = stage.stars, code = found.enumerated().reduce(0) { $0 + ($1.element ? 1 << $1.offset : 0) }
        if shown.stars != code {
            shown.stars = code
            for (i, s) in stars.enumerated() where i < found.count {
                s.texture = Paint.shared.texture("small star \(found[i])") { PropArt.star($0 * 0.6, found: found[i]) }
                s.fit()
            }
        }
        for (i, k) in locks.enumerated() { k.alpha = i < stage.count(.key) ? 1 : 0.24 }
        if let b = stage.boss, shown.boss != b.hits {
            shown.boss = b.hits
            for (i, p) in plumes.enumerated() { p.alpha = i < b.hits ? 1 : 0.16 }
        }
        let h = stage.hero, x = cell(h.p.x), y = cell(h.p.y + 0.5)
        vertical = h.mode == .climb || h.mode == .rope || h.mode == .swim || stage.map.tile(x, y) == .ladder || stage.map.tile(x, cell(h.p.y - 0.1)) == .ladder
        onBoards = h.mode == .foot && h.grounded && h.lift < 0 && stage.map.tile(x, cell(h.p.y - 0.1)) == .plank
        if !onBoards { drop = false }
        keys[.up]!.isHidden = !vertical
        keys[.down]!.isHidden = !vertical && !onBoards
        show(card: text)
    }

    func breath(_ air: Double, at p: CGPoint) {
        let hide = air > 0.985
        ring.isHidden = hide
        ringBack.isHidden = hide
        guard !hide else { return }
        for r in [ring, ringBack] { r.position = p }
        let arc = CGMutablePath()
        arc.addArc(center: .zero, radius: 17, startAngle: .pi / 2, endAngle: .pi / 2 - max(air, 0.02) * 2 * .pi, clockwise: true)
        ring.path = arc
        ring.strokeColor = SKColor(air < 0.3 ? Ink(0xff5a38) : Ink(0x9ff0ec))
    }

    func bump(_ part: Part) {
        let n: SKNode = part == .hearts ? left : part == .boss || part == .stars ? right : coins
        n.removeAction(forKey: "bump")
        n.run(.sequence([.scale(to: part == .coins ? 1.25 : 1.08, duration: 0.05), .scale(to: 1, duration: 0.16)]), withKey: "bump")
    }

    func leave() { run(.fadeOut(withDuration: 0.3)); touches = [:]; paintThumbs() }

    // MARK: Postcards

    private func show(card text: String?) {
        guard text != cardText else { return }
        cardText = text
        card?.run(.sequence([.group([.moveBy(x: 0, y: 60, duration: 0.18), .fadeOut(withDuration: 0.18)]), .removeFromParent()]))
        card = nil
        guard let text else { return }
        let n = SKNode(), words = SKLabelNode.poster(Text.card(text, Controls.shared.device), 25, Ink(0x17264a), font: Lettering.plain, align: .left, width: 420)
        let high = max(118, words.frame.height + 48)
        n.addChild(SKSpriteNode("postcard \(Int(high))") { k in
            let c = Canvas(620, high + 20, scale: k, origin: CGPoint(x: 310, y: high / 2 + 10)), page = CGRect(x: -300, y: -high / 2, width: 600, height: high)
            c.fill(CGPath(rect: page, transform: nil).moved(-3, -6), Ink(0x0b1026, 0.35))
            c.form(CGPath(rect: page, transform: nil), Tone(0xd9c79f, 0xfff6dc), 4, 4)
            c.line(CGPath(rect: page.insetBy(dx: 8, dy: 8), transform: nil), Ink(0xd8412f, 0.7), 2)
            c.line(stroke([(168, -high / 2 + 20), (168, high / 2 - 20)]), Ink(0x17264a, 0.35), 2)
            let y = high / 2 - 58
            c.fill(CGRect(x: 196, y: y - 34, width: 74, height: 74), Ink(0xfffdf4))
            c.fill(CGRect(x: 201, y: y - 29, width: 64, height: 64), Ink(0x2a9d96))
            c.inside(CGPath(rect: CGRect(x: 201, y: y - 29, width: 64, height: 64), transform: nil)) {
                c.speckle(Motif.rays(14, 233, y - 6, from: 16, to: 80), Ink(0xfff0b0), 0.6)
                c.fill(ellipse(233, y - 6, 16), Ink(0xffd25e))
            }
            for r in [22.0, 27] { c.line(ellipse(200, y - 26, r), Ink(0x17264a, 0.5), 2) }
            return c.image
        })
        words.verticalAlignmentMode = .center
        words.position = CGPoint(x: -274, y: 0)
        words.zPosition = 1
        n.addChild(words)
        let y = size.height - 100 - high / 2 - Director.shared.safe.top
        n.position = CGPoint(x: size.width / 2, y: y + 70)
        n.zPosition = 20
        n.zRotation = -0.012
        n.alpha = 0
        addChild(n)
        n.run(.group([.moveBy(x: 0, y: -70, duration: 0.24).out, .fadeIn(withDuration: 0.16)]))
        card = n
        Sound.shared.play(.tick)
    }

    // MARK: Thumbs

    func deviceChanged() { thumbs.isHidden = Controls.shared.device != .touch }

    func press(_ id: ObjectIdentifier, _ p: CGPoint) {
        guard !thumbs.isHidden else { return }
        touches[id] = key(p)
        if touches[id] == .down { drop = onBoards }
        paintThumbs()
    }
    func move(_ id: ObjectIdentifier, _ p: CGPoint) {
        // A thumb on the left may slide between the arrows; one that jumps stays a jump.
        guard let now = touches[id], now != .jump else { return }
        let next = key(p)
        if next != .jump, next != now { touches[id] = next; paintThumbs() }
    }
    func release(_ id: ObjectIdentifier) { if touches.removeValue(forKey: id) != nil { paintThumbs() } }

    private func key(_ p: CGPoint) -> Controls.Key {
        if p.x < size.width * 0.45 { return p.x < (keys[.left]!.position.x + keys[.right]!.position.x) / 2 ? .left : .right }
        for k in [Controls.Key.up, .down] where !keys[k]!.isHidden && hypot(p.x - keys[k]!.position.x, p.y - keys[k]!.position.y) < 60 { return k }
        return .jump
    }

    private func paintThumbs() { for (k, n) in keys { n.setScale(touches.values.contains(k) ? 0.9 : 1); n.alpha = touches.values.contains(k) ? 1.5 : 1 } }

    func pad() -> Pad {
        let t = Set(touches.values)
        // One thumb cannot press down and jump together, so on boards down is enough, once for each press.
        return Pad(left: t.contains(.left), right: t.contains(.right), up: t.contains(.up), down: t.contains(.down), jump: t.contains(.jump) || drop && t.contains(.down))
    }
}
