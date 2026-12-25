/// How Tom moves. Speeds are in tiles per second, forces in tiles per second squared.
enum Feel {
    static let run = 7.6, accelerate = 56.0, brake = 64.0
    static let airAccelerate = 44.0, airBrake = 20.0
    static let iceAccelerate = 15.0, iceBrake = 5.0
    static let rise = 44.0, fall = 60.0, terminal = 20.0
    static let jump = 16.6, airJump = 14.2, cut = 6.0
    static let stomp = 12.5, stompHeld = 17.0, spring = 24.5, armadillo = 21.5
    static let coyote = 0.10, buffer = 0.13
    static let climb = 4.2, ropeClimb = 3.0, ropeUp = 12.0, ropeAcross = 3.2
    static let swim = 4.8, swimForce = 26.0, sink = 1.3, stroke = 6.4, leap = 14.5
    static let updraft = 8.0, updraftForce = 85.0
    static let hearts = 5, shield = 1.8, breath = 20.0
    static let width = 0.62, height = 1.3
    /// From Tom's feet to his paws when he hangs on a rope.
    static let reach = 1.2
}

struct Hero {
    enum Mode: UInt8 { case foot, climb, rope, swim, lost, won }

    var p = Vec()           // middle of the feet
    var v = Vec()
    var facing = 1.0
    var mode = Mode.foot
    var grounded = false
    var surface = Tile.air
    var lift = -1, rope = -1
    var carry = 0.0         // speed he took along from a moving lift
    var grip = 0.0          // distance from the rope's anchor
    var airJump = true
    var coyote = 0.0, buffer = 0.0
    var rising = false      // letting go of jump now would cut the jump short
    var heldJump = false
    var stun = 0.0, shield = 0.0, grabPause = 0.0, timer = 0.0
    var hearts = Feel.hearts
    var air = 1.0           // breath left, 0 to 1
    var underwater = false
    var fainted = false
    var safe = Vec()

    var box: Box { Box(center: p.x, bottom: p.y, width: Feel.width, height: Feel.height) }
    var playing: Bool { mode != .lost && mode != .won }
}
