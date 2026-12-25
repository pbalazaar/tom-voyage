import SpriteKit

/// A scene that can be laid out again for another window size, and is worked by touch, mouse, keys or controller.
class PosterScene: SKScene {
    private(set) var buttons: [PosterButton] = []
    private var pressed: [ObjectIdentifier: PosterButton] = [:]
    private var focus: PosterButton? { didSet { oldValue?.focused = false; focus?.focused = Controls.shared.device != .touch } }

    override func didMove(to view: SKView) {
        backgroundColor = SKColor(Ink(0x10182f))
        Controls.shared.onPress = { [weak self] in self?.key($0) }
        Controls.shared.onChange = { [weak self] in self?.deviceChanged() }
        rebuild()
    }

    func rebuild() {
        Paint.shared.nextScene()
        removeAllChildren()
        clearButtons()
        build()
    }

    /// Lays everything out for the current size.
    func build() {}

    func deviceChanged() { focus?.focused = Controls.shared.device != .touch }

    // MARK: Buttons

    /// `first` has the focus to begin with. A button that is only for pointers never gets it.
    func add(_ b: PosterButton, to parent: SKNode, first: Bool = false, focus takes: Bool = true) {
        parent.addChild(b)
        buttons.append(b)
        if takes, first || focus == nil { focus = b }
    }

    func clearButtons() { buttons.forEach { $0.removeFromParent() }; buttons = []; focus = nil; pressed = [:] }

    func key(_ k: Controls.Key) {
        guard let now = focus else { return }
        let way: CGVector
        switch k {
        case .left: way = CGVector(dx: -1, dy: 0)
        case .right: way = CGVector(dx: 1, dy: 0)
        case .up: way = CGVector(dx: 0, dy: 1)
        case .down: way = CGVector(dx: 0, dy: -1)
        case .confirm: return now.fire()
        case .jump, .back: return
        }
        let from = now.convert(CGPoint.zero, to: self)
        let ahead = buttons.filter { $0 !== now && !$0.isHidden }.compactMap { b -> (PosterButton, Double)? in
            let p = b.convert(CGPoint.zero, to: self), dx = p.x - from.x, dy = p.y - from.y, along = dx * way.dx + dy * way.dy
            return along > 4 ? (b, along + 2.5 * abs(dx * way.dy - dy * way.dx)) : nil
        }
        if let next = ahead.min(by: { $0.1 < $1.1 })?.0 { focus = next; Sound.shared.play(.tick) }
    }

    // MARK: Pointer

    /// Returns whether a button took it.
    @discardableResult
    func pointerDown(_ id: ObjectIdentifier, _ p: CGPoint) -> Bool {
        guard let b = buttons.last(where: { !$0.isHidden && $0.holds(p, in: self) }) else { return false }
        pressed[id] = b
        b.down = true
        return true
    }
    func pointerMoved(_ id: ObjectIdentifier, _ p: CGPoint) { if let b = pressed[id] { b.down = b.holds(p, in: self) } }
    func pointerUp(_ id: ObjectIdentifier, _ p: CGPoint) {
        guard let b = pressed.removeValue(forKey: id), b.down else { return }
        b.down = false
        // A touch that the system takes away ends far outside.
        if b.holds(p, in: self) { focus = b; b.fire() }
    }

    #if os(macOS)
    private static let mouse = ObjectIdentifier(PosterScene.self)
    override func mouseDown(with e: NSEvent) { pointerDown(Self.mouse, e.location(in: self)) }
    override func mouseDragged(with e: NSEvent) { pointerMoved(Self.mouse, e.location(in: self)) }
    override func mouseUp(with e: NSEvent) { pointerUp(Self.mouse, e.location(in: self)) }
    #else
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        Controls.shared.use(.touch)
        for t in touches { pointerDown(ObjectIdentifier(t), t.location(in: self)) }
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { for t in touches { pointerMoved(ObjectIdentifier(t), t.location(in: self)) } }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { for t in touches { pointerUp(ObjectIdentifier(t), t.location(in: self)) } }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches { pointerUp(ObjectIdentifier(t), CGPoint(x: -9999, y: -9999)) }
    }
    #endif
}

/// A label, a picture or both, on a pill of ink.
final class PosterButton: SKNode {
    enum Style { case main, plain, round }
    private let action: () -> Void
    private let area: CGSize
    private let ring = SKShapeNode()
    var focused = false { didSet { ring.isHidden = !focused } }
    var down = false { didSet { run(.scale(to: down ? 0.94 : 1, duration: 0.07)) } }

    init(_ title: String, _ style: Style = .plain, width: Double = 300, height: Double = 64, picture: SKNode? = nil, action: @escaping () -> Void) {
        self.action = action
        area = CGSize(width: width, height: height)
        super.init()
        let tone = style == .main ? Tone(0x9f2029, 0xec4a2f) : Tone(0x0b1430, 0x1f3160)
        let back = SKSpriteNode("button \(style) \(width) \(height)") { scale in
            let c = Canvas(width + 12, height + 12, scale: scale, origin: CGPoint(x: 6, y: 8))
            let r = style == .round ? height / 2 : 16.0
            c.fill(rounded(-1, -4, width, height, r), Ink(0x0b1026, 0.4))
            c.form(rounded(0, 0, width, height, r), tone, 4, 4)
            if style != .round { c.line(rounded(6, 6, width - 12, height - 12, 11), Ink(0xfff6dc, 0.55), 1.6) }
            return c.image
        }
        addChild(back)
        ring.path = rounded(-width / 2 - 5, -height / 2 - 4, width + 10, height + 10, style == .round ? height / 2 + 5 : 20)
        ring.strokeColor = SKColor(Ink(0xffd25e))
        ring.lineWidth = 4
        ring.isHidden = true
        ring.zPosition = 1
        addChild(ring)
        if let picture { picture.zPosition = 2; addChild(picture) }
        if !title.isEmpty {
            let l = SKLabelNode.poster(title, min(30, height * 0.44), font: Lettering.heavy)
            l.zPosition = 2
            l.verticalAlignmentMode = .center
            l.position.y = 1
            addChild(l)
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func holds(_ p: CGPoint, in scene: SKScene) -> Bool {
        let q = convert(p, from: scene)
        return abs(q.x) < area.width / 2 + 10 && abs(q.y) < area.height / 2 + 10
    }

    func fire() { Sound.shared.play(.select); action() }
}

extension SKLabelNode {
    static func poster(_ text: String, _ size: Double, _ ink: Ink = Ink(0xfff6dc), font: String = Lettering.bold,
                       align: SKLabelHorizontalAlignmentMode = .center, width: Double? = nil) -> SKLabelNode {
        let l = SKLabelNode(fontNamed: font)
        l.text = text
        l.fontSize = size
        l.fontColor = SKColor(ink)
        l.horizontalAlignmentMode = align
        if let width { l.numberOfLines = 0; l.preferredMaxLayoutWidth = width; l.lineBreakMode = .byWordWrapping }
        return l
    }
}

/// Small drawings for buttons.
enum Icon {
    static func node(_ name: String, _ size: Double = 30, ink: Ink = Ink(0xfff6dc)) -> SKSpriteNode {
        SKSpriteNode("icon \(name) \(size) \(ink.r)") { scale in
            let c = Canvas(size * 1.4, size * 1.4, scale: scale, origin: CGPoint(x: size * 0.7, y: size * 0.7)), k = size / 30
            func put(_ d: String) -> CGPath { P(d).placed(0, 0, k) }
            switch name {
            case "pause": c.fill(rounded(-9 * k, -11 * k, 6 * k, 22 * k, 2 * k).joined(rounded(3 * k, -11 * k, 6 * k, 22 * k, 2 * k)), ink)
            case "left": c.fill(put("M8 -13 L8 13 L-12 0 Z"), ink)
            case "right": c.fill(put("M-8 -13 L-8 13 L12 0 Z"), ink)
            case "up": c.fill(put("M-13 8 L13 8 L0 -12 Z"), ink)
            case "down": c.fill(put("M-13 -8 L13 -8 L0 12 Z"), ink)
            case "jump":
                c.fill(put("M-14 2 L14 2 L0 -16 Z"), ink)
                c.fill(put("M-14 14 L14 14 L14 7 L-14 7 Z"), ink)
            case "music": c.fill(put("M-6 12 L-6 -12 L10 -15 L10 8 L6 8 L6 -8 L-2 -6 L-2 12 Z").joined(ellipse(-7 * k, -11 * k, 6 * k, 4.6 * k), ellipse(5 * k, -8 * k, 6 * k, 4.6 * k)), ink)
            case "sound":
                c.fill(put("M-13 -5 L-6 -5 L2 -13 L2 13 L-6 5 L-13 5 Z"), ink)
                c.line(put("M6 -7 Q12 0 6 7 M10 -12 Q19 0 10 12"), ink, 2.6 * k)
            case "haptics":
                c.fill(rounded(-6 * k, -13 * k, 12 * k, 26 * k, 3 * k), ink)
                c.line(put("M-11 -7 L-13 0 L-11 7 M11 -7 L13 0 L11 7"), ink, 2.4 * k)
            case "off": c.line(put("M-15 -15 L15 15"), Ink(0xec4a2f), 4 * k)
            case "lock":
                c.line(put("M-7 -2 L-7 -8 C-7 -17 7 -17 7 -8 L7 -2"), ink, 3.6 * k)
                c.fill(rounded(-11 * k, -13 * k, 22 * k, 16 * k, 3 * k), ink)
            default: break
            }
            return c.image
        }
    }

    /// A round button that switches a setting on and off.
    @MainActor
    static func toggle(_ setting: String, changed: @escaping () -> Void) -> PosterButton {
        let picture = SKNode(), off = node("off")
        picture.addChild(node(setting))
        off.zPosition = 1
        off.isHidden = Progress.shared.setting(setting)
        picture.addChild(off)
        return PosterButton("", .round, width: 62, height: 62, picture: picture) {
            Progress.shared.set(setting, !Progress.shared.setting(setting))
            off.isHidden = Progress.shared.setting(setting)
            changed()
        }
    }

    static var settings: [String] {
        #if os(iOS)
        UIDevice.current.userInterfaceIdiom == .phone ? ["music", "sound", "haptics"] : ["music", "sound"]
        #else
        ["music", "sound"]
        #endif
    }
}
