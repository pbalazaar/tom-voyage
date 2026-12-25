import SpriteKit

/// The ticket that covers the screen while a level is being painted.
@MainActor
enum Ticket {
    static func node(_ level: Level, _ size: CGSize) -> SKNode {
        let n = SKNode(), s = Scheme.of(level.realm, level.mood)
        let back = SKSpriteNode(color: SKColor(Ink(0x10182f)), size: size)
        back.anchorPoint = .zero
        n.addChild(back)
        let levels = level.realm.levels, stop = (levels.firstIndex { $0.id == level.id } ?? 0) + 1
        let t = SKSpriteNode("ticket \(level.id)") { k in
            let c = Canvas(820, 330, scale: k, origin: CGPoint(x: 410, y: 165))
            let page = CGMutablePath()
            page.addRect(CGRect(x: -390, y: -140, width: 780, height: 280))
            let cut = CGMutablePath()
            for y in stride(from: -133.0, through: 133, by: 19) { for x in [-390.0, 390] { cut.addPath(ellipse(x, y, 6)) } }
            for y in [-140.0, 140] { cut.addPath(ellipse(-206, y, 15)) }
            let paper = page.subtracting(cut)
            c.form(paper, Tone(0xd9c79f, 0xfff6dc), 5, 5)
            c.inside(paper) {
                c.fill(CGRect(x: -390, y: -140, width: 184, height: 280), s.sky[1])
                c.inside(CGPath(rect: CGRect(x: -390, y: -140, width: 184, height: 280), transform: nil)) { c.speckle(Motif.rays(20, -298, 20, from: 40, to: 300), s.sky[4], 0.5) }
                c.form(ellipse(-298, 20, 46), s.sun, 6, 6)
            }
            for y in stride(from: -116.0, through: 116, by: 16) { c.fill(ellipse(-206, y, 2.4), Ink(0x17264a, 0.6)) }
            c.line(CGPath(rect: CGRect(x: -186, y: -122, width: 558, height: 244), transform: nil), Ink(0x9f2029), 2.4)
            func write(_ text: String, _ size: Double, _ x: Double, _ y: Double, _ ink: Ink, font: String = Lettering.heavy, tracking: Double = 0, fit: Double = 510) {
                let p = Lettering.path(text, size, font: font, tracking: tracking), b = p.boundingBoxOfPath, k = min(1, fit / b.width)
                c.fill(p.placed(x - b.midX * k, y, k), ink)
            }
            write(level.realm.name.uppercased(), 30, 93, 74, Ink(0x17264a), font: Lettering.bold, tracking: 5)
            write(level.name.uppercased(), 88, 93, -24, Ink(0xd8412f), tracking: 2)
            write(level.realm == .palace ? "LAST STOP. MIND THE TAIL." : "STOP \(stop) OF \(levels.count)   FIRST CLASS   ONE CAT", 22, 93, -92, Ink(0x17264a), font: Lettering.bold, tracking: 2)
            write("ADMIT", 26, -298, -62, Ink(0xfff6dc), tracking: 3)
            write("TOM", 46, -298, -108, Ink(0xfff6dc), tracking: 3)
            return c.image
        }
        t.position = CGPoint(x: size.width / 2, y: size.height / 2 + 14)
        t.zPosition = 1
        t.zRotation = 0.02
        n.addChild(t)
        t.setScale(0.94)
        t.run(.scale(to: 1, duration: 0.5).out)
        return n
    }
}

/// A page of Tom's passport, stamped when he arrives.
final class Passport: SKNode {
    private var stars: [(SKSpriteNode, Bool)] = []
    private let stamp: SKSpriteNode

    init(_ level: Level, stars found: [Bool], coins: Int, of all: Int, time: Double) {
        let s = Scheme.of(level.realm, .day)
        stamp = SKSpriteNode("stamp \(level.id)") { k in
            let c = Canvas(250, 250, scale: k, origin: CGPoint(x: 125, y: 125)), ink = Ink(0xc22f2a, 0.86)
            c.line(ellipse(0, 0, 112), ink, 6)
            c.line(ellipse(0, 0, 84), ink, 2.6)
            // The name runs round the rim.
            let name = Array("\(level.realm.name.uppercased()) • "), text = String(repeating: String(name), count: name.count > 13 ? 2 : 3), step = 2 * Double.pi / Double(text.count)
            for (i, ch) in text.enumerated() {
                let p = Lettering.path(String(ch), 21, font: Lettering.bold), b = p.boundingBoxOfPath, a = .pi / 2 - Double(i) * step
                c.fill(p.moved(-b.midX, -8).placed(cos(a) * 98, sin(a) * 98, 1, turn: a - .pi / 2), ink)
            }
            let name2 = Lettering.path(level.name.uppercased(), 40), b = name2.boundingBoxOfPath, k2 = min(1, 146 / b.width)
            c.fill(name2.placed(-b.midX * k2, -12 * k2, k2), ink)
            c.line(stroke([(-60, 30), (60, 30)]), ink, 3)
            c.line(stroke([(-60, -30), (60, -30)]), ink, 3)
            c.fill(Motif.star.placed(0, 52, 0.6), ink)
            c.fill(Motif.star.placed(0, -52, 0.6), ink)
            // Rubber never prints quite evenly.
            c.g.setBlendMode(.destinationOut)
            c.speckle(CGPath(rect: c.bounds, transform: nil), Ink(0), 0.14)
            return c.image
        }
        super.init()
        addChild(SKSpriteNode("passport \(level.realm)") { k in
            let c = Canvas(800, 460, scale: k, origin: CGPoint(x: 400, y: 230)), page = rounded(-380, -205, 760, 410, 18)
            c.fill(page.moved(-5, -9), Ink(0x0b1026, 0.4))
            c.form(page, Tone(0xd3c096, 0xfdf3d6), 6, 6)
            c.inside(page) {
                for i in 0..<22 { c.line(P("M-400 0 Q-300 -14 -200 0 Q-100 14 0 0 Q100 -14 200 0 Q300 14 400 0").placed(0, -205 + Double(i) * 20), s.sky[2].faded(0.16), 2) }
                c.speckle(CGPath(rect: CGRect(x: -26, y: -210, width: 52, height: 420), transform: nil), Ink(0x8f7a50)) { x, _ in 0.36 * max(0, 1 - abs(x) / 26) }
            }
            c.line(rounded(-364, -189, 728, 378, 10), Ink(0x17264a, 0.4), 2)
            return c.image
        })
        let title = SKSpriteNode("arrived") { Lettering.image(Text.arrived, 74, face: Tone(0x9f2029, 0xec4a2f), shadow: Ink(0x17264a), scale: $0) }
        addChild(title.at(-186, 132, z: 1))
        let where_ = SKLabelNode.poster(level.name == level.realm.name ? level.name : "\(level.name)\n\(level.realm.name)", 25, Ink(0x17264a), width: 330)
        where_.verticalAlignmentMode = .top
        where_.position = CGPoint(x: -186, y: 84)
        where_.zPosition = 1
        addChild(where_)
        for (i, got) in found.enumerated() {
            let empty = SKSpriteNode("star outline") { k in
                let c = Canvas(70, 70, scale: k, origin: CGPoint(x: 35, y: 34))
                c.fill(Motif.star.placed(0, 0, 1.2), Ink(0x17264a, 0.13))
                c.line(Motif.star.placed(0, 0, 1.2), Ink(0x17264a, 0.4), 2)
                return c.image
            }
            let x = -186 + (Double(i) - 1) * 92
            addChild(empty.at(x, -22, z: 1))
            let s = SKSpriteNode("star") { PropArt.star($0) }
            s.alpha = 0
            addChild(s.at(x, -22, z: 2))
            stars.append((s, got))
        }
        if all > 0 {
            addChild(SKSpriteNode("coin 0") { PropArt.coin(0, $0) }.at(-300, -112, z: 1))
            let count = SKLabelNode.poster("\(coins) of \(all)", 28, Ink(0x17264a), align: .left)
            count.position = CGPoint(x: -272, y: -122)
            count.zPosition = 1
            addChild(count)
        }
        let clock = SKLabelNode.poster(String(format: "%d:%02d", Int(time) / 60, Int(time) % 60), 28, Ink(0x17264a), align: .right)
        clock.position = CGPoint(x: -70, y: -122)
        clock.zPosition = 1
        addChild(clock)
        stamp.position = CGPoint(x: 190, y: 0)
        stamp.zRotation = 0.2
        stamp.zPosition = 3
        stamp.alpha = 0
        addChild(stamp)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    @MainActor
    func reveal() {
        for (i, (s, got)) in stars.enumerated() where got {
            s.setScale(2.2)
            s.run(.sequence([.wait(forDuration: 0.35 + Double(i) * 0.22), .group([.fadeIn(withDuration: 0.08), .scale(to: 1.16, duration: 0.18).into]), .run { MainActor.assumeIsolated { Sound.shared.play(.shine, take: i) } }]))
        }
        stamp.setScale(2.4)
        stamp.run(.sequence([.wait(forDuration: 1.15), .group([.fadeIn(withDuration: 0.06), .scale(to: 1, duration: 0.12).into]), .run { [weak self] in
            MainActor.assumeIsolated { Sound.shared.play(.stamp); Haptics.bump(1) }
            self?.run(.sequence([.moveBy(x: 0, y: -8, duration: 0.04), .moveBy(x: 0, y: 8, duration: 0.1)]))
        }]))
    }
}
