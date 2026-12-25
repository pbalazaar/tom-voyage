/// Small shared pieces of the simulation. Nothing in Core imports a framework, so the test bot can play it.

/// One step of the simulation. The game always advances in these, whatever the screen's refresh rate.
let dt = 1.0 / 120.0

struct Vec: Equatable {
    var x = 0.0, y = 0.0

    static func + (a: Vec, b: Vec) -> Vec { Vec(x: a.x + b.x, y: a.y + b.y) }
    static func - (a: Vec, b: Vec) -> Vec { Vec(x: a.x - b.x, y: a.y - b.y) }
    static func * (a: Vec, k: Double) -> Vec { Vec(x: a.x * k, y: a.y * k) }
    var length: Double { (x * x + y * y).squareRoot() }
}

/// An upright rectangle, in tiles, with y pointing up.
struct Box {
    var x0, y0, x1, y1: Double

    init(x0: Double, y0: Double, x1: Double, y1: Double) {
        self.x0 = x0; self.y0 = y0; self.x1 = x1; self.y1 = y1
    }

    init(center x: Double, bottom y: Double, width: Double, height: Double) {
        self.init(x0: x - width / 2, y0: y, x1: x + width / 2, y1: y + height)
    }

    func hits(_ o: Box) -> Bool { x0 < o.x1 && x1 > o.x0 && y0 < o.y1 && y1 > o.y0 }
}

/// The column or row a coordinate falls in.
@inline(__always) func cell(_ v: Double) -> Int { Int(v.rounded(.down)) }

@inline(__always) func approach(_ v: Double, _ target: Double, _ step: Double) -> Double {
    v < target ? min(v + step, target) : max(v - step, target)
}

/// The sine of a number of whole turns. Plain arithmetic, so every device agrees to the last bit.
@inline(__always) func wave(_ turns: Double) -> Double {
    var t = turns - turns.rounded()
    if t > 0.25 { t = 0.5 - t } else if t < -0.25 { t = -0.5 - t }
    let x = t * 6.283185307179586, q = x * x
    return x * (1 + q * (-1 / 6 + q * (1 / 120 + q * (-1 / 5040 + q / 362880))))
}

/// What the player holds down.
struct Pad: Equatable {
    var left = false, right = false, up = false, down = false, jump = false

    init(left: Bool = false, right: Bool = false, up: Bool = false, down: Bool = false, jump: Bool = false) {
        self.left = left; self.right = right; self.up = up; self.down = down; self.jump = jump
    }

    init(bits: UInt8) {
        self.init(left: bits & 1 != 0, right: bits & 2 != 0, up: bits & 4 != 0, down: bits & 8 != 0, jump: bits & 16 != 0)
    }

    var bits: UInt8 { (left ? 1 : 0) | (right ? 2 : 0) | (up ? 4 : 0) | (down ? 8 : 0) | (jump ? 16 : 0) }
    var direction: Double { (right ? 1 : 0) - (left ? 1 : 0) }

    static func | (a: Pad, b: Pad) -> Pad { Pad(bits: a.bits | b.bits) }
}

/// A seeded random generator, so scenery and grain come out the same every time.
struct Dice: RandomNumberGenerator {
    private var state: UInt64
    init(_ seed: Int) { state = UInt64(bitPattern: Int64(seed)) &* 0x9E3779B97F4A7C15 &+ 0x1234567 }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    /// 0 up to 1
    mutating func roll() -> Double { Double(next() >> 11) / 9007199254740992 }
    mutating func roll(_ a: Double, _ b: Double) -> Double { a + (b - a) * roll() }
    mutating func pick(_ n: Int) -> Int { Int(next() % UInt64(n)) }
}
