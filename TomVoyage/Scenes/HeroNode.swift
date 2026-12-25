import SpriteKit

/// Tom on the screen: picks the picture that fits what he is doing, and lets his scarf fly.
final class HeroNode: SKNode {
    private let body = SKSpriteNode()
    private let ribbon = SKShapeNode(), ribbonShade = SKShapeNode()
    private let shadow: SKSpriteNode
    private var stride = 0.0, clock = 0.0, landed = 0.0, spin = 0.0
    private var chain = [CGPoint](repeating: .zero, count: 7), last = [CGPoint](repeating: .zero, count: 7)
    private var fresh = true
    var riding = false      // in the balloon

    override init() {
        shadow = SKSpriteNode("shadow") { scale in
            let c = Canvas(64, 14, scale: scale, origin: CGPoint(x: 32, y: 7))
            c.fill(ellipse(0, 0, 30, 5.6), Ink(0x10182f, 0.3))
            return c.image
        }
        super.init()
        ribbonShade.fillColor = SKColor(HeroArt.red.dark)
        ribbon.fillColor = SKColor(HeroArt.red.light)
        for (n, z) in [(ribbonShade, -2.0), (ribbon, -1.9)] { n.strokeColor = .clear; n.zPosition = z; n.isAntialiased = true; addChild(n) }
        shadow.zPosition = -3
        addChild(shadow)
        addChild(body)
        body.anchorPoint = CGPoint(x: HeroArt.feet.x / HeroArt.size.width, y: HeroArt.feet.y / HeroArt.size.height)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// Paints every picture ahead of time.
    static func prepare() {
        DispatchQueue.concurrentPerform(iterations: HeroArt.frames.count) { k in
            let (name, n) = HeroArt.frames[k]
            for i in 0..<n { for f in [1.0, -1] { _ = picture(name, i, f) } }
        }
    }

    static func picture(_ name: String, _ i: Int, _ facing: Double) -> SKTexture {
        Paint.shared.texture("tom \(name) \(i) \(facing)") { HeroArt.paint(name, i, facing: facing, scale: $0) }
    }

    func landedHard(_ speed: Double) { landed = speed > 11 ? 0.14 : 0.07 }
    func somersault() { spin = 0.34 }

    func update(_ h: Hero, _ pad: Pad, _ dt: Double, swing: Double) {
        clock += dt
        landed = max(0, landed - dt)
        spin = h.grounded || h.mode != .foot ? 0 : max(0, spin - dt)
        stride += abs(h.v.x) * dt * 2.7

        var name = "idle", i = 0, turn = 0.0
        switch h.mode {
        case .won: name = "cheer"; i = Int(clock * 6) % 2
        case .lost: name = "hurt"
        case .climb: name = "climb"; i = Int((h.p.y * 2.4).rounded(.down)) & 1
        case .rope: name = "rope"; i = swing * h.facing > 2.6 ? 2 : swing * h.facing < -2.6 ? 0 : 1
        case .swim: name = "swim"; i = Int(clock * (abs(h.v.x) + abs(h.v.y) > 1.6 ? 9 : 4)) % 4
        case .foot:
            if h.stun > 0 { name = "hurt" }
            else if !h.grounded {
                if spin > 0 { name = "tuck"; turn = -h.facing * (1 - spin / 0.34) * 2 * .pi }
                else if h.v.y > 0.5 { name = "jump"; i = h.v.y > 8 ? 0 : 1 }
                else { name = "fall"; i = Int(clock * 9) % 2 }
            }
            else if landed > 0, abs(h.v.x) < 2 { name = "land" }
            else if abs(h.v.x) > 0.7 {
                if pad.direction * h.v.x < 0 || (pad.direction == 0 && abs(h.v.x) > 4.5) { name = "skid" } else { name = "run"; i = Int(stride) % 8 }
            } else { i = Int(clock * 5) % 6; if i == 3, Int(clock / 1.2) % 3 != 0 { i = 2 } }
        }
        let facing = name == "skid" ? (h.v.x < 0 ? -1.0 : 1) : h.facing
        let picture = HeroNode.picture(name, i, facing)
        body.show(picture)

        // Squash and stretch, turning about his middle.
        let stretch = h.mode == .foot && !h.grounded && spin == 0 ? min(0.1, abs(h.v.y) * 0.006) : landed > 0 && abs(h.v.x) >= 2 ? -0.08 : 0
        body.xScale = 1 - stretch * 0.7
        body.yScale = 1 + stretch
        body.zRotation = turn
        body.position = turn == 0 ? .zero : CGPoint(x: sin(turn) * 40, y: 40 - cos(turn) * 40)
        shadow.isHidden = !h.grounded || riding
        alpha = h.shield > 0 && h.playing && Int(clock * 14) % 2 == 0 ? 0.35 : 1
        scarf(h, facing, dt, tucked: spin > 0, name)
    }

    private func scarf(_ h: Hero, _ facing: Double, _ dt: Double, tucked: Bool, _ name: String) {
        // The ribbon lives in the level, not on Tom, so that it trails behind him.
        let me = position
        var knot = CGPoint(x: me.x + HeroArt.knot.x * facing, y: me.y + HeroArt.knot.y)
        if name == "swim" { knot = CGPoint(x: me.x + 4 * facing, y: me.y + 40) }
        if name == "land" { knot.y -= 9 }
        if name == "rope" { knot.x -= 6 * facing }
        if tucked { knot = CGPoint(x: me.x, y: me.y + 44) }
        if fresh || hypot(chain[0].x - knot.x, chain[0].y - knot.y) > 240 {
            fresh = false
            for i in chain.indices { chain[i] = CGPoint(x: knot.x - Double(i) * 7 * facing, y: knot.y); last[i] = chain[i] }
        }
        let wet = h.mode == .swim, k = min(dt, 1 / 30.0)
        for i in 1..<chain.count {
            let v = CGPoint(x: (chain[i].x - last[i].x) * (wet ? 0.86 : 0.93), y: (chain[i].y - last[i].y) * (wet ? 0.86 : 0.93))
            last[i] = chain[i]
            let breeze = -facing * 250 + sin(clock * 5 + Double(i) * 0.9) * 210
            chain[i].x += v.x + breeze * k * k
            chain[i].y += v.y + ((wet ? 30 : -330) + sin(clock * 6.3 + Double(i) * 1.1) * 330) * k * k
        }
        chain[0] = knot
        for _ in 0..<4 {
            for i in 1..<chain.count {
                let dx = chain[i].x - chain[i - 1].x, dy = chain[i].y - chain[i - 1].y, d = max(hypot(dx, dy), 0.01), pull = (d - 7) / d
                if i == 1 { chain[i].x -= dx * pull; chain[i].y -= dy * pull } else {
                    chain[i].x -= dx * pull / 2; chain[i].y -= dy * pull / 2
                    chain[i - 1].x += dx * pull / 2; chain[i - 1].y += dy * pull / 2
                }
            }
        }
        let widths = [3.6, 4.6, 5.4, 5.6, 5.2, 4.4, 3.4]
        let line = chain.map { (Double($0.x - me.x), Double($0.y - me.y)) }
        let shape = limb(line, widths)
        ribbonShade.path = shape
        ribbon.path = limb(line.map { ($0.0 + 0.7, $0.1 + 1.2) }, widths.map { $0 * 0.74 })
    }
}
