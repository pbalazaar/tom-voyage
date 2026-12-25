import SpriteKit

/// Painted pictures, kept as textures for as long as they are needed: when a level begins, what it does not use is let go.
final class Paint: @unchecked Sendable {
    static let shared = Paint()

    /// Pixels per game unit. Pictures are painted at exactly the size they are shown, so the grain stays crisp.
    private(set) var scale = 2.0
    private var kept: [String: (picture: SKTexture, asked: Int)] = [:], scene = 0
    private let lock = NSLock()
    let queue = DispatchQueue(label: "paint", qos: .userInitiated, attributes: .concurrent)

    func set(scale: Double) {
        let scale = min(max(scale, 1), 3.2)
        guard abs(scale - self.scale) > 0.01 else { return }
        lock.withLock { kept = [:] }
        self.scale = scale
    }

    func texture(_ key: String, _ paint: (Double) -> CGImage) -> SKTexture {
        let found: SKTexture? = lock.withLock {
            guard let i = kept.index(forKey: key) else { return nil }
            kept.values[i].asked = scene
            return kept.values[i].picture
        }
        if let found { return found }
        let t = SKTexture(cgImage: paint(scale))
        lock.withLock { kept[key] = (t, scene) }
        return t
    }

    /// Another scene begins to ask for pictures.
    func nextScene() { lock.withLock { scene += 1 } }

    /// Lets go of every picture that this scene has not asked for.
    func tidy() { lock.withLock { kept = kept.filter { $0.value.asked == scene } } }

    /// Moves a coordinate to the nearest pixel.
    func snap(_ v: Double) -> Double { (v * scale).rounded() / scale }
}

extension SKSpriteNode {
    /// A painted picture standing on `foot`, or centred when there is none.
    convenience init(_ key: String, foot: CGPoint? = nil, _ paint: (Double) -> CGImage) {
        self.init(texture: Paint.shared.texture(key, paint))
        fit()
        if let foot { anchorPoint = CGPoint(x: foot.x / size.width, y: foot.y / size.height) }
    }

    /// Takes the size its picture was painted for.
    func fit() {
        guard let t = texture?.size() else { return }
        size = CGSize(width: t.width / Paint.shared.scale, height: t.height / Paint.shared.scale)
    }

    /// Changes to another picture. A node's size counts its scale in, so the scale has to step aside meanwhile.
    func show(_ picture: SKTexture) {
        guard texture !== picture else { return }
        let (x, y) = (xScale, yScale)
        xScale = 1
        yScale = 1
        texture = picture
        fit()
        xScale = x
        yScale = y
    }

    func at(_ x: Double, _ y: Double, z: Double = 0) -> Self {
        position = CGPoint(x: x, y: y)
        zPosition = z
        return self
    }
}
