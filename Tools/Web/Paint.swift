import SpriteKit

/// Stands in for the game's own Paint while the pictures for the web are made. It paints as usual, and remembers every
/// picture and who asked for it.
final class Paint: @unchecked Sendable {
    static let shared = Paint()

    struct Found {
        var image: CGImage, texture: SKTexture
        var users: Set<String> = []
    }

    let scale = 2.0
    private(set) var found: [String: Found] = [:]
    /// Which scene is asking.
    var user = ""
    /// Every label that was made since the last look.
    var labels: [SKLabelNode] = []
    private let lock = NSLock()
    let queue = DispatchQueue(label: "paint", qos: .userInitiated, attributes: .concurrent)

    func texture(_ key: String, _ paint: (Double) -> CGImage) -> SKTexture {
        if let t = lock.withLock({ () -> SKTexture? in found[key]?.users.insert(user); return found[key]?.texture }) { return t }
        let image = paint(scale), t = SKTexture(cgImage: image)
        return lock.withLock {
            if found[key] == nil { found[key] = Found(image: image, texture: t) }
            found[key]!.users.insert(user)
            return found[key]!.texture
        }
    }

    func set(scale: Double) {}
    func nextScene() {}
    func tidy() {}
    func snap(_ v: Double) -> Double { (v * scale).rounded() / scale }
}
