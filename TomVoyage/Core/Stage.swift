/// Things that happened during a step, for the picture and the sound to react to.
enum Event {
    case jump(Vec), airJump(Vec), land(Vec, Double), stomp(Vec), spring(Vec), clang(Vec)
    case coin(Vec), star(Vec), heart(Vec), flag(Vec), breath(Vec)
    case hurt(Vec), lost(Vec), respawn(Vec)
    case splash(Vec, Double), stroke(Vec), grab(Vec), release(Vec)
    case crack(Vec), crumble(Vec), shatter(Vec)
    case honk(Vec), spit(Vec), splat(Vec), sizzle(Vec), tumble(Vec)
    case key(Vec), gates, turn, depart(Vec), chase, escaped
    case bossFan(Vec), bossRise(Vec), bossLand(Vec), bossHit(Vec, Int), bossBeaten(Vec)
    case won(Vec)
}

struct Lift {
    enum Way {
        case line(Vec, period: Double)              // there and back, all the time
        case wheel(hub: Vec, phase: Double)         // one of the four seats of a big wheel
        case ride(until: Double)                    // waits for Tom, then takes him as far as the way is clear
    }
    static let width = 3.0
    static let radius = 4.2, turn = 11.0            // of a big wheel, and how long it takes to go round
    static let pace = 4.8, patience = 3.2           // of a carriage, and how long it goes on without Tom

    var home: Vec           // left end of its upper side
    var way: Way
    var p: Vec
    var moved = Vec()
    var speed = 0.0, idle = 0.0                     // only a carriage needs to remember these

    /// Where it is at a time, unless it is a carriage.
    func place(_ time: Double) -> Vec {
        switch way {
        case .line(let travel, let period): home + travel * (0.5 - 0.5 * wave(time / period + 0.25))
        case .wheel(let hub, let phase): hub + Vec(x: Lift.radius * wave(time / Lift.turn + phase) - Lift.width / 2, y: Lift.radius * wave(time / Lift.turn + phase + 0.25))
        case .ride: p
        }
    }
}

/// Lava from below, an avalanche or a sandstorm from behind.
struct Chase {
    var from: Double, to: Double
    var upward: Bool
    var at = 0.0
    var on = false, over = false
    /// How far behind it starts, how far it lets him get ahead, and how fast it comes.
    var start: Double { upward ? 4.6 : 10 }
    var lead: Double { upward ? 6 : 10 }
    var pace: Double { upward ? 1.5 : 4.9 }
}

struct Rope {
    var anchor: Vec
    var length: Double
    var phase: Double
    var angle = 0.0         // radians, 0 hangs straight down
    var turning = 0.0       // radians per second
    var period: Double { 1.7 + length * 0.2 }

    func point(_ grip: Double) -> Vec {
        Vec(x: anchor.x + grip * wave(angle / 6.283185307179586),
            y: anchor.y - grip * wave(angle / 6.283185307179586 + 0.25))
    }

    func speed(_ grip: Double) -> Vec {
        Vec(x: grip * turning * wave(angle / 6.283185307179586 + 0.25), y: grip * turning * wave(angle / 6.283185307179586))
    }
}

struct Ledge {
    enum State: UInt8 { case whole, shaking, gone }
    var state = State.whole
    var timer = 0.0
}

/// One level being played: everything that moves, and the rules it follows.
struct Stage {
    let map: LevelMap
    var tick = 0
    var hero = Hero()
    var foes: [Foe] = []
    var lifts: [Lift] = []
    var ropes: [Rope] = []
    var ledges: [Ledge] = []
    var shots: [Shot] = []
    var taken: [Bool]
    var flag = -1
    var boss: Pavo?
    var chase: Chase?
    var events: [Event] = []
    /// Every key of the level has been found.
    var unlocked = false
    /// Blocks that would have appeared where Tom is. They wait until he has gone.
    private var held: Set<Int> = []

    let flags: [Vec], bubbles: [Vec], postcards: [Vec], hubs: [Vec]
    let exit: Vec?
    let keys: Int, turning: Bool

    /// How many steps go by before the A and B blocks change places. The old ones linger for a moment.
    static let turn = 204, linger = 46

    var time: Double { Double(tick) * dt }
    var coins: Int { count(.coin) }
    var stars: [Bool] { map.pickups.indices.filter { map.pickups[$0].kind == .star }.map { taken[$0] } }

    init(_ map: LevelMap) {
        self.map = map
        taken = Array(repeating: false, count: map.pickups.count)
        let middle = { (s: Spawn) in Vec(x: Double(s.x) + 0.5, y: Double(s.y)) }
        // In the order Tom gets there: from the left, and in a tall level from below.
        let onTheWay = { (kind: Character) in map.tall ? map.all(kind).sorted { $0.y < $1.y } : map.all(kind) }
        flags = onTheWay("F").map(middle)
        bubbles = map.all("O").map(middle)
        postcards = onTheWay("?").map(middle)
        exit = (map.first("E") ?? map.first("Z")).map(middle)
        hubs = map.all("6").map { middle($0) + Vec(y: 0.5) }
        keys = map.all("K").count
        turning = map.tiles.contains(.beatA) || map.tiles.contains(.beatB)
        for spawn in map.spawns {
            let x = Double(spawn.x), y = Double(spawn.y)
            switch spawn.kind {
            case "1", "2", "3", "4":
                let far = spawn.kind == "2" || spawn.kind == "4", span = far ? 7.0 : 4.0
                let across = spawn.kind == "1" || spawn.kind == "2"
                let home = Vec(x: x, y: y + 1)
                lifts.append(Lift(home: home, way: .line(across ? Vec(x: span) : Vec(y: span), period: far ? 6.4 : 4.6), p: home))
            case "5":
                var until = spawn.x
                while until + 3 < map.width, ![.ground, .ice, .plank, .gate, .timber].contains(map.tile(until + 3, spawn.y)) { until += 1 }
                lifts.append(Lift(home: Vec(x: x, y: y + 1), way: .ride(until: Double(until)), p: Vec(x: x, y: y + 1)))
            case "6":
                for k in 0..<4 {
                    var seat = Lift(home: Vec(x: x, y: y), way: .wheel(hub: Vec(x: x + 0.5, y: y + 0.5), phase: Double(k) / 4), p: Vec())
                    seat.p = seat.place(0)
                    lifts.append(seat)
                }
            case "R":
                ropes.append(Rope(anchor: Vec(x: x + 0.5, y: y + 0.5), length: Double(spawn.length) + 0.5,
                                  phase: Double(ropes.count % 2) * 0.5))
            default: break
            }
        }
        ledges = Array(repeating: Ledge(), count: map.ledgeCells.count)
        hero.p = map.first("S").map(middle) ?? Vec(x: 2, y: Double(map.height))
        hero.safe = hero.p
        let marks = map.all("W").map { map.tall ? Double($0.y) : Double($0.x) }.sorted()
        if let from = marks.first { chase = Chase(from: from, to: marks.count > 1 ? marks[1] : .infinity, upward: map.tall) }
        populate()
    }

    private mutating func populate() {
        foes = nests()
        shots = []
        boss = map.first("P").map { Pavo(home: Vec(x: Double($0.x) + 0.5, y: Double($0.y))) }
        for i in ledges.indices { ledges[i] = Ledge() }
    }

    private func nests() -> [Foe] { map.spawns.compactMap { s in Foe.Kind(rawValue: s.kind).map { Foe(kind: $0, x: s.x, y: s.y) } } }

    func count(_ kind: Pickup.Kind) -> Int { zip(map.pickups, taken).lazy.filter { $0.kind == kind && $1 }.count }

    /// The postcard Tom is standing at, if any.
    var postcard: Int? {
        postcards.firstIndex { abs($0.x - hero.p.x) < 1.6 && abs($0.y - hero.p.y) < 2.2 }
    }

    // MARK: One step

    mutating func step(_ pad: Pad) {
        events.removeAll(keepingCapacity: true)
        tick += 1
        moveLifts()
        for i in ropes.indices {
            let turns = time / ropes[i].period + ropes[i].phase, swing = 0.74
            ropes[i].angle = swing * wave(turns)
            ropes[i].turning = swing * wave(turns + 0.25) * 6.283185307179586 / ropes[i].period
        }
        moveLedges()
        if turning { takeTurns() }

        let press = pad.jump && !hero.heldJump
        hero.heldJump = pad.jump
        hero.buffer = press ? Feel.buffer : max(0, hero.buffer - dt)
        hero.shield = max(0, hero.shield - dt)
        hero.grabPause = max(0, hero.grabPause - dt)
        hero.stun = max(0, hero.stun - dt)

        switch hero.mode {
        case .foot: onFoot(pad, press)
        case .climb: onLadder(pad, press)
        case .rope: onRope(pad, press)
        case .swim: inWater(pad, press)
        case .lost: comeBack()
        case .won: onFoot(Pad(), false)
        }
        moveFoes()
        moveShots()
        if boss != nil { moveBoss() }
        if chase != nil { pursue() }
        if hero.playing { touch() }
    }

    // MARK: The ground and what moves in it

    @inline(__always) func blocks(_ x: Int, _ y: Int) -> Bool {
        switch map.tile(x, y) {
        case .ground, .ice, .spring, .timber: true
        case .crumble: ledges[map.ledge(x, y)].state != .gone
        case .gate: !unlocked
        case .beatA, .beatB: whole(x, y)
        default: false
        }
    }

    /// Whether one of the blocks that take turns is there now.
    func whole(_ x: Int, _ y: Int) -> Bool {
        let sun = tick / Stage.turn % 2 == 0
        return ((map.tile(x, y) == .beatA) == sun || tick % Stage.turn < Stage.linger) && (held.isEmpty || !held.contains(y * map.width + x))
    }

    private mutating func takeTurns() {
        let b = hero.box, map = map
        func inside(_ i: Int) -> Bool { b.hits(Box(x0: Double(i % map.width), y0: Double(i / map.width), x1: Double(i % map.width) + 1, y1: Double(i / map.width) + 1)) }
        if tick % Stage.turn == 0 {
            held = []
            for y in max(0, cell(b.y0))...max(0, cell(b.y1)) { for x in max(0, cell(b.x0))...max(0, cell(b.x1)) where [.beatA, .beatB].contains(map.tile(x, y)) {
                if inside(y * map.width + x) { held.insert(y * map.width + x) }
            } }
            events.append(.turn)
        } else if !held.isEmpty { held = held.filter(inside) }
    }

    private mutating func moveLifts() {
        for i in lifts.indices {
            var next = lifts[i].place(time)
            if case .ride(let until) = lifts[i].way {
                var l = lifts[i]
                let on = hero.lift == i, along = hero.p.x > l.home.x && hero.p.x < until + Lift.width
                l.idle = on ? 0 : l.idle + dt
                // It rolls on for a while when Tom hops off. Then it comes to where he waits, or goes home.
                let goal = along ? min(max(hero.p.x - Lift.width / 2, l.home.x), until) : l.home.x, called = l.idle >= Lift.patience
                if on, l.speed == 0, l.p.x < until { events.append(.depart(l.p)) }
                let pace = on || (!called && l.p.x > l.home.x) ? Lift.pace : !called || abs(goal - l.p.x) < 0.1 ? 0 : goal < l.p.x ? -9 : 9
                l.speed = pace == 0 ? 0 : approach(l.speed, pace, 14 * dt)
                // From far away it comes back into the picture at once.
                let x = called ? min(l.p.x, max(hero.p.x, l.home.x) + 17) : l.p.x
                next.x = min(max(x + l.speed * dt, l.home.x), until)
                if next.x == l.p.x { l.speed = 0 }
                lifts[i] = l
            }
            lifts[i].moved = next - lifts[i].p
            lifts[i].p = next
        }
    }

    // MARK: What comes after him

    private mutating func pursue() {
        guard var c = chase else { return }
        let here = c.upward ? hero.p.y : hero.p.x
        if c.on {
            let gap = here - c.at
            if hero.playing { c.at += (c.pace + max(0, gap - c.lead) * 1.6) * dt }
            if here > c.to { c.on = false; c.over = true; events.append(.escaped) }
            chase = c
            if hero.playing, c.on, gap < 0.25 { lose() }
        } else if !c.over, hero.playing, here > c.from, here < c.to {
            c.on = true
            c.at = here - c.start
            chase = c
            events.append(.chase)
        }
    }

    /// After a fall it gives him a new start.
    private mutating func calm() {
        guard var c = chase, !c.over else { return }
        let here = c.upward ? hero.p.y : hero.p.x
        c.on = here > c.from
        c.at = here - c.lead
        chase = c
    }

    private mutating func moveLedges() {
        for i in ledges.indices where ledges[i].state != .whole {
            ledges[i].timer -= dt
            guard ledges[i].timer <= 0 else { continue }
            let c = map.ledgeCells[i], corner = Vec(x: Double(c.x), y: Double(c.y))
            if ledges[i].state == .shaking {
                ledges[i] = Ledge(state: .gone, timer: 3.2)
                events.append(.crumble(corner + Vec(x: 0.5, y: 0.5)))
            } else if !hero.box.hits(Box(x0: corner.x, y0: corner.y, x1: corner.x + 1, y1: corner.y + 1)) {
                ledges[i] = Ledge()
            }
        }
    }

    // MARK: Tom on his feet

    private mutating func onFoot(_ pad: Pad, _ press: Bool) {
        let dir = hero.stun > 0 ? 0 : pad.direction, icy = hero.surface == .ice
        if hero.stun == 0 {
            let push = hero.grounded
                ? (dir == 0 ? (icy ? Feel.iceBrake : Feel.brake) : (icy ? Feel.iceAccelerate : Feel.accelerate))
                : (dir == 0 ? Feel.airBrake : Feel.airAccelerate)
            hero.v.x = approach(hero.v.x, dir * Feel.run, push * dt)
        }
        if dir != 0 { hero.facing = dir }
        if dir * hero.carry < 0 { hero.carry = 0 }

        if hero.grabPause == 0, hero.stun == 0 {
            let column = cell(hero.p.x), offset = abs(hero.p.x - Double(column) - 0.5)
            let within = map.tile(column, cell(hero.p.y + 0.5)) == .ladder
            let below = hero.grounded && map.tile(column, cell(hero.p.y - 0.1)) == .ladder
            if offset < 0.45, (pad.up && within) || (pad.down && below) {
                hero.mode = .climb
                hero.lift = -1
                if pad.down { hero.p.y -= 0.12 }
                hero.grounded = false
                return onLadder(pad, false)
            }
        }

        hero.coyote = hero.grounded ? Feel.coyote : max(0, hero.coyote - dt)
        if hero.buffer > 0, hero.stun == 0 {
            if pad.down, hero.grounded, hero.surface == .plank {
                takeAlong()
                hero.p.y -= 0.06
                hero.grounded = false
                hero.coyote = 0
                hero.buffer = 0
                hero.lift = -1
            } else if hero.coyote > 0 {
                leap(Feel.jump)
                events.append(.jump(hero.p))
            } else if press, hero.airJump, !landingSoon {
                hero.airJump = false
                leap(Feel.airJump)
                events.append(.airJump(hero.p))
            }
        }

        if hero.v.y <= 0 { hero.rising = false }
        if hero.rising, !pad.jump, hero.v.y > Feel.cut { hero.v.y = Feel.cut; hero.rising = false }
        if map.tile(cell(hero.p.x), cell(hero.p.y + 0.5)) == .wind {
            hero.v.y = approach(hero.v.y, Feel.updraft, Feel.updraftForce * dt)
            hero.airJump = true
        } else {
            let hang = pad.jump && abs(hero.v.y) < 1.6 ? 0.55 : 1
            hero.v.y = max(hero.v.y - (hero.v.y > 0 ? Feel.rise : Feel.fall) * hang * dt, -Feel.terminal)
        }
        travel()

        if map.tile(cell(hero.p.x), cell(hero.p.y + 0.65)) == .water {
            hero.mode = .swim
            hero.grounded = false
            hero.lift = -1
            hero.carry = 0
            if hero.v.y < -3 { events.append(.splash(hero.p, -hero.v.y)) }
            hero.v = Vec(x: hero.v.x * 0.6, y: max(hero.v.y * 0.45, -7))
        } else if !hero.grounded, hero.grabPause == 0, hero.stun == 0 {
            grabRope()
        }
    }

    /// Falling, with ground close enough below that a press of jump should wait for it.
    private var landingSoon: Bool {
        guard hero.v.y < 0 else { return false }
        let x = cell(hero.p.x)
        for depth in [0.2, 0.45] {
            let y = cell(hero.p.y - depth), t = map.tile(x, y)
            if blocks(x, y) || (t == .plank && Double(y) + 1 <= hero.p.y) { return true }
        }
        return false
    }

    /// Leaving a moving lift, Tom keeps its speed until he lands.
    private mutating func takeAlong() { if hero.lift >= 0 { hero.carry = lifts[hero.lift].moved.x / dt } }

    private mutating func leap(_ speed: Double) {
        takeAlong()
        hero.v.y = speed
        hero.rising = true
        hero.grounded = false
        hero.coyote = 0
        hero.buffer = 0
        hero.lift = -1
    }

    /// Moves Tom by his speed, first sideways and then up or down, stopping at whatever is solid.
    private mutating func travel() {
        slide(hero.lift >= 0 ? lifts[hero.lift].moved.x : hero.carry * dt)
        slide(hero.v.x * dt)

        let wasGrounded = hero.grounded, impact = -hero.v.y, feet = hero.p.y
        hero.grounded = false
        if hero.lift >= 0 {
            let lift = lifts[hero.lift]
            if hero.v.y <= 0, hero.p.x > lift.p.x - 0.25, hero.p.x < lift.p.x + Lift.width + 0.25 {
                hero.p.y = lift.p.y
                stand(on: .plank)
            } else { takeAlong(); hero.lift = -1 }
        }
        if hero.lift < 0 {
            hero.p.y += hero.v.y * dt
            if hero.v.y > 0 { bumpHead() } else { findFloor(from: feet) }
        }
        if hero.grounded, !wasGrounded, impact > 4 { events.append(.land(hero.p, impact)) }
        if hero.grounded { rememberSafeGround() }
        if hero.p.y < -2 { lose() }
    }

    private mutating func slide(_ dx: Double) {
        guard dx != 0 else { return }
        hero.p.x += dx
        let half = Feel.width / 2, side = dx > 0 ? 1.0 : -1.0
        let column = cell(hero.p.x + side * half)
        for y in cell(hero.p.y + 0.02)...cell(hero.p.y + Feel.height - 0.02) where blocks(column, y) {
            hero.p.x = dx > 0 ? Double(column) - half - 0.001 : Double(column) + 1 + half + 0.001
            hero.v.x = 0
            hero.carry = 0
            return
        }
    }

    private mutating func bumpHead() {
        let half = Feel.width / 2 - 0.02, top = hero.p.y + Feel.height, y = cell(top)
        let left = blocks(cell(hero.p.x - half), y), right = blocks(cell(hero.p.x + half), y)
        guard left || right else { return }
        // Clip only a corner and Tom slips past it.
        if left != right, hero.v.y > 3 {
            let edge = left ? Double(cell(hero.p.x - half)) + 1 : Double(cell(hero.p.x + half))
            let overlap = left ? edge - (hero.p.x - half) : (hero.p.x + half) - edge
            if overlap < 0.24 { hero.p.x += (left ? overlap : -overlap) * 1.02; return }
        }
        hero.p.y = Double(y) - Feel.height - 0.001
        hero.v.y = 0
    }

    private mutating func findFloor(from feet: Double) {
        let half = Feel.width / 2 - 0.02
        let columns = cell(hero.p.x - half)...cell(hero.p.x + half), y = cell(hero.p.y), top = Double(y) + 1
        var found: Tile?
        for x in columns {
            let t = map.tile(x, y)
            if blocks(x, y) {
                if t == .spring {
                    hero.p.y = top
                    leap(Feel.spring)
                    hero.rising = false
                    hero.airJump = true
                    events.append(.spring(Vec(x: Double(x) + 0.5, y: top)))
                    return
                }
                // The tile under his middle decides how the ground feels.
                if found == nil || x == cell(hero.p.x) { found = t }
                if t == .crumble { crack(x, y) }
            } else if feet >= top - 0.001, t == .plank || (t == .ladder && map.tile(x, y + 1) != .ladder) {
                if found == nil { found = .plank }
            }
        }
        if let found {
            hero.p.y = top
            stand(on: found == .crumble ? (map.icy ? .ice : .ground) : found)
            return
        }
        for i in lifts.indices {
            let l = lifts[i].p
            if hero.p.x > l.x - 0.25, hero.p.x < l.x + Lift.width + 0.25,
               feet >= l.y - lifts[i].moved.y - 0.03, hero.p.y <= l.y + 0.001 {
                hero.p.y = l.y
                hero.lift = i
                stand(on: .plank)
                return
            }
        }
    }

    private mutating func stand(on surface: Tile) {
        hero.v.y = 0
        hero.carry = 0
        hero.grounded = true
        hero.airJump = true
        hero.surface = surface
    }

    private mutating func crack(_ x: Int, _ y: Int) {
        let i = map.ledge(x, y)
        guard ledges[i].state == .whole else { return }
        // Neighbours in the same slab go together.
        for step in [-1, 1] {
            var j = x + (step > 0 ? 0 : -1)
            while map.tile(j, y) == .crumble {
                let k = map.ledge(j, y)
                if ledges[k].state == .whole { ledges[k] = Ledge(state: .shaking, timer: 0.55) }
                j += step
            }
        }
        events.append(.crack(Vec(x: Double(x) + 0.5, y: Double(y) + 1)))
    }

    private mutating func rememberSafeGround() {
        guard hero.lift < 0 else { return }
        let y = cell(hero.p.y - 0.1)
        for x in cell(hero.p.x - 1)...cell(hero.p.x + 1) {
            let t = map.tile(x, y), above = map.tile(x, y + 1)
            guard [.ground, .ice, .plank, .timber].contains(t), above != .spikes, above != .lava else { return }
        }
        hero.safe = hero.p
    }

    // MARK: Ladders, ropes and water

    private mutating func onLadder(_ pad: Pad, _ press: Bool) {
        let x = cell(hero.p.x)
        hero.v = Vec()
        hero.airJump = true
        hero.p.x = approach(hero.p.x, Double(x) + 0.5, 7 * dt)
        if press {
            hero.mode = .foot
            hero.grabPause = 0.22
            hero.v.x = pad.direction * Feel.run * 0.85
            if pad.direction != 0 { hero.facing = pad.direction }
            if pad.down { hero.buffer = 0; return }
            leap(13)
            events.append(.jump(hero.p))
            return
        }
        let dir = (pad.up ? 1.0 : 0) - (pad.down ? 1.0 : 0)
        guard dir != 0 else { return }
        let y = hero.p.y + dir * Feel.climb * dt
        if dir > 0 {
            if map.tile(x, cell(y + 0.02)) != .ladder {      // his feet are past the last rung
                hero.p.y = Double(cell(y + 0.02))
                hero.mode = .foot
                stand(on: .plank)
            } else if !blocks(x, cell(y + Feel.height)) { hero.p.y = y }
        } else if blocks(x, cell(y)) {
            hero.p.y = Double(cell(y)) + 1
            hero.mode = .foot
            stand(on: .ground)
        } else {
            hero.p.y = y
            if map.tile(x, cell(y + 0.9)) != .ladder { hero.mode = .foot; hero.grabPause = 0.2 }
        }
    }

    private mutating func grabRope() {
        let hands = hero.p + Vec(y: Feel.reach)
        for i in ropes.indices {
            let r = ropes[i], away = hands - r.anchor
            guard abs(away.x) < r.length, away.y < 0 else { continue }
            let turns = r.angle / 6.283185307179586, along = Vec(x: wave(turns), y: -wave(turns + 0.25))
            let grip = away.x * along.x + away.y * along.y, aside = away.x * along.y - away.y * along.x
            guard abs(aside) < 0.45, grip > 1, grip < r.length + 0.35 else { continue }
            hero.mode = .rope
            hero.rope = i
            hero.lift = -1
            hero.carry = 0
            hero.grip = min(grip, r.length)
            hero.airJump = true
            events.append(.grab(hands))
            return
        }
    }

    private mutating func onRope(_ pad: Pad, _ press: Bool) {
        let r = ropes[hero.rope]
        hero.grip = min(max(hero.grip + ((pad.down ? 1 : 0) - (pad.up ? 1 : 0)) * Feel.ropeClimb * dt, 1.2), r.length)
        hero.p = r.point(hero.grip) - Vec(y: Feel.reach)
        hero.v = r.speed(hero.grip)
        if pad.direction != 0 { hero.facing = pad.direction }
        let b = hero.box
        let walled = blocks(cell(b.x0), cell(b.y0 + 0.1)) || blocks(cell(b.x1), cell(b.y0 + 0.1))
            || blocks(cell(b.x0), cell(b.y1)) || blocks(cell(b.x1), cell(b.y1))
        guard press || walled else { return }
        hero.mode = .foot
        hero.rope = -1
        hero.grabPause = 0.4
        if press {
            let v = hero.v
            leap(Feel.ropeUp + max(0, v.y) * 0.5)
            hero.v.x = min(max(v.x * 1.1 + pad.direction * Feel.ropeAcross, -11), 11)
            events.append(.release(hero.p))
        } else { hero.v = Vec() }
    }

    private mutating func inWater(_ pad: Pad, _ press: Bool) {
        let dir = hero.stun > 0 ? 0 : pad.direction
        hero.airJump = true
        hero.v.x = approach(hero.v.x, dir * Feel.swim, Feel.swimForce * (dir == 0 ? 0.45 : 1) * dt)
        if dir != 0 { hero.facing = dir }
        let surface = map.tile(cell(hero.p.x), cell(hero.p.y + 1.1)) != .water
        if surface, hero.buffer > 0 {
            hero.mode = .foot
            leap(Feel.leap)
            events.append(.splash(hero.p + Vec(y: 0.6), 6))
        } else if press {
            hero.v.y = max(hero.v.y, Feel.stroke)
            events.append(.stroke(hero.p))
        } else if pad.up != pad.down {
            hero.v.y = approach(hero.v.y, pad.up ? Feel.swim : -Feel.swim, Feel.swimForce * dt)
        } else if surface {
            // Float with his head out.
            let line = Double(cell(hero.p.y + 1.1))
            hero.v.y = approach(hero.v.y, (line - 0.92 - hero.p.y) * 7, Feel.swimForce * dt)
        } else {
            hero.v.y = approach(hero.v.y, -Feel.sink, 13 * dt)
        }
        if surface, hero.mode == .swim { hero.v.y = min(hero.v.y, 2) }
        travel()
        hero.coyote = 0

        hero.underwater = map.tile(cell(hero.p.x), cell(hero.p.y + 1.1)) == .water
        if hero.underwater {
            hero.air -= dt / Feel.breath
            if hero.air <= 0 {
                hero.air = 0.12
                hero.shield = 0
                _ = hurt(from: hero.p.x + hero.facing)
            }
        } else { hero.air = min(1, hero.air + dt * 1.6) }
        if hero.mode == .swim, map.tile(cell(hero.p.x), cell(hero.p.y + 0.65)) != .water {
            hero.mode = .foot
            hero.underwater = false
        }
        if hero.mode != .swim { hero.air = 1; hero.underwater = false }
    }

    // MARK: Getting hurt and coming back

    /// Takes a heart unless Tom is still blinking from the last one.
    mutating func hurt(from x: Double) -> Bool {
        guard hero.playing, hero.shield == 0 else { return false }
        hero.hearts -= 1
        events.append(.hurt(hero.p))
        hero.shield = Feel.shield
        if hero.mode == .climb || hero.mode == .rope { hero.mode = .foot; hero.rope = -1; hero.grabPause = 0.4 }
        hero.v = Vec(x: hero.p.x < x ? -6.5 : 6.5, y: hero.mode == .swim ? 2.5 : 9.5)
        hero.stun = 0.28
        hero.rising = false
        hero.grounded = false
        hero.lift = -1
        hero.carry = 0
        hero.coyote = 0
        if hero.hearts <= 0 { vanish(fainted: true) }
        return true
    }

    /// Fell into a pit or the lava: a heart gone, then back to where he last stood safely.
    private mutating func lose() {
        guard hero.playing else { return }
        hero.hearts -= 1
        vanish(fainted: hero.hearts <= 0)
    }

    private mutating func vanish(fainted: Bool) {
        hero.mode = .lost
        hero.fainted = fainted
        hero.timer = fainted ? 1.3 : 0.75
        hero.rope = -1
        hero.lift = -1
        hero.carry = 0
        hero.v = Vec()
        events.append(.lost(hero.p))
    }

    private mutating func comeBack() {
        hero.timer -= dt
        guard hero.timer <= 0 else { return }
        if hero.fainted {
            hero.hearts = Feel.hearts
            hero.safe = flag >= 0 ? flags[flag] : (map.first("S").map { Vec(x: Double($0.x) + 0.5, y: Double($0.y)) } ?? hero.safe)
            populate()
        } else {
            // Whoever he bounced on may be the only way across.
            for (i, foe) in nests().enumerated() where foes[i].state == .gone && abs(foe.p.x - hero.safe.x) < 30 { foes[i] = foe }
        }
        hero.p = hero.safe
        hero.v = Vec()
        hero.mode = .foot
        hero.fainted = false
        hero.shield = Feel.shield
        hero.air = 1
        hero.airJump = true
        hero.stun = 0
        for i in lifts.indices { lifts[i].idle = Lift.patience }
        calm()
        events.append(.respawn(hero.p))
    }

    // MARK: Everything Tom can touch

    private mutating func touch() {
        let box = hero.box
        for y in cell(box.y0 + 0.08)...cell(box.y1 - 0.1) {
            for x in cell(box.x0 + 0.08)...cell(box.x1 - 0.08) {
                let t = map.tile(x, y), left = Double(x), floor = Double(y)
                if t == .lava, box.y0 < floor + 0.7 { return lose() }
                let spiky = t == .spikes ? Box(x0: left + 0.12, y0: floor, x1: left + 0.88, y1: floor + 0.5)
                    : t == .fangs ? Box(x0: left + 0.2, y0: floor + 0.45, x1: left + 0.8, y1: floor + 1) : nil
                if let spiky, box.hits(spiky) { _ = hurt(from: left + 0.5) }
            }
        }
        let heart = hero.p + Vec(y: 0.65)
        for i in taken.indices where !taken[i] {
            let item = map.pickups[i], away = item.p - heart
            guard abs(away.x) < 0.75, abs(away.y) < 0.95 else { continue }
            switch item.kind {
            case .coin: events.append(.coin(item.p))
            case .star: events.append(.star(item.p))
            case .heart:
                if hero.hearts == Feel.hearts { continue }
                hero.hearts += 1
                events.append(.heart(item.p))
            case .key: events.append(.key(item.p))
            }
            taken[i] = true
            if item.kind == .key, count(.key) == keys { unlocked = true; events.append(.gates) }
        }
        for i in flags.indices where i > flag && abs(flags[i].x - hero.p.x) < 0.8 && abs(flags[i].y - hero.p.y) < 1.5 {
            flag = i
            events.append(.flag(flags[i]))
        }
        if hero.mode == .swim, hero.air < 0.97 {
            for b in bubbles where abs(b.x - hero.p.x) < 0.9 && hero.p.y > b.y - 1 && hero.p.y < b.y + 3 {
                hero.air = 1
                events.append(.breath(hero.p))
                break
            }
        }
        for i in foes.indices where hero.playing { meet(i) }
        if hero.playing, let exit, box.hits(Box(center: exit.x, bottom: exit.y, width: 1.5, height: 2)) {
            hero.mode = .won
            hero.shield = 0
            events.append(.won(exit))
        }
    }

    private mutating func meet(_ i: Int) {
        var f = foes[i]
        guard abs(f.p.x - hero.p.x) < 2, f.state != .gone, f.state != .hidden, hero.box.hits(f.box) else { return }
        let above = hero.p.y > f.p.y + f.height - 0.42 && hero.v.y < f.v.y + 1 && hero.mode == .foot && !hero.grounded
        guard f.stompable, above else {
            if f.harmful { _ = hurt(from: f.p.x) }
            return
        }
        if f.kind == .roller {
            bounce(Feel.armadillo)
            f.state = .dazed
            f.timer = 1.2
        } else {
            bounce(hero.heldJump ? Feel.stompHeld : Feel.stomp)
            hero.rising = hero.heldJump
            f.hits -= 1
            if f.hits <= 0 { f.state = .gone } else { f.state = .dazed; f.timer = 1.6 }
        }
        events.append(.stomp(Vec(x: f.p.x, y: f.p.y + f.height)))
        foes[i] = f
    }

    mutating func bounce(_ speed: Double) {
        hero.v.y = speed
        hero.rising = false
        hero.grounded = false
        hero.airJump = true
        hero.coyote = 0
        hero.buffer = 0
    }
}
