import GameController

/// Keyboard, touch and game controllers, all turned into the same few buttons.
@MainActor
final class Controls {
    enum Key: Hashable { case left, right, up, down, jump, confirm, back }
    enum Device { case touch, keys, pad }

    static let shared = Controls()

    /// Set by the buttons on the screen.
    var touch = Pad()
    private(set) var device: Device
    private var held: Set<Key> = []
    private var tapped = false
    var onPress: ((Key) -> Void)?
    var onChange: (() -> Void)?

    private init() {
        #if os(macOS)
        device = .keys
        #else
        device = .touch
        #endif
        NotificationCenter.default.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] note in
            guard let pad = (note.object as? GCController)?.extendedGamepad else { return }
            MainActor.assumeIsolated { self?.attach(pad) }
        }
        for c in GCController.controllers() { if let pad = c.extendedGamepad { attach(pad) } }
    }

    private func attach(_ pad: GCExtendedGamepad) {
        func wire(_ b: GCControllerButtonInput?, _ keys: Key...) {
            b?.pressedChangedHandler = { [weak self] _, _, down in MainActor.assumeIsolated { for k in keys { self?.press(k, down, from: .pad) } } }
        }
        for d in [pad.dpad, pad.leftThumbstick] {
            wire(d.left, .left); wire(d.right, .right); wire(d.up, .up); wire(d.down, .down)
        }
        wire(pad.buttonA, .jump, .confirm)
        wire(pad.buttonB, .jump)
        wire(pad.buttonMenu, .back)
    }

    func press(_ key: Key, _ down: Bool, from device: Device) {
        use(device)
        if down {
            guard held.insert(key).inserted else { return }
            if key == .jump { tapped = true }
            onPress?(key)
        } else { held.remove(key) }
    }

    func use(_ d: Device) {
        guard device != d else { return }
        device = d
        onChange?()
    }

    func letGo() { held = []; touch = Pad(); tapped = false }

    /// What Tom should do now. A tap shorter than a frame still counts once.
    func pad() -> Pad {
        defer { tapped = false }
        return touch | Pad(left: held.contains(.left), right: held.contains(.right), up: held.contains(.up), down: held.contains(.down),
                           jump: held.contains(.jump) || tapped)
    }
}
