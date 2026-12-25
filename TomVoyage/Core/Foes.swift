/// The creatures. Each world dresses them differently; how they behave depends only on the kind.
struct Foe {
    enum Kind: Character, CaseIterable {
        case walker = "a"       // walks to and fro
        case flyer = "b"        // glides from side to side
        case bobber = "d"       // hovers up and down
        case goose = "g"        // the emperor's guard: honks, then charges. Two stomps
        case roller = "r"       // armadillo, a living spring
        case hopper = "h"       // hops after Tom
        case jelly = "j"        // drifts in the water, stings
        case puffer = "p"       // swells up when Tom comes near
        case prickly = "k"      // walks, too spiky to stomp
        case spitter = "s"      // stays put and spits
        case wisp = "f"         // leaps out of the lava
        case icicle = "i"       // drops when Tom passes below
        case tumbler = "t"      // a boulder or a snowball: rolls down to the left, again and again
    }

    enum State: UInt8 { case calm, alert, rush, dazed, hidden, fall, gone }

    var kind: Kind
    var home: Vec               // where it was drawn: middle of the tile, on its floor
    var p: Vec
    var v = Vec()
    var facing = -1.0
    var state = State.calm
    var timer = 0.0
    var phase = 0.0
    var hits = 1
    var size = 0.0              // how far a pufferfish has swollen, 0 to 1

    init(kind: Kind, x: Int, y: Int) {
        self.kind = kind
        home = Vec(x: Double(x) + 0.5, y: Double(y) + (kind == .flyer ? 0.5 : 0))
        p = home
        phase = Double((x * 37 + y * 11) % 100) / 100
        if kind == .goose { hits = 2 }
        if kind == .icicle { home.y += 1 - height; p = home }
        if kind == .tumbler { state = .hidden; timer = 2.4 * phase }
    }

    var width: Double {
        switch kind {
        case .walker, .prickly: 0.9
        case .flyer, .bobber: 0.8
        case .goose: 0.9
        case .roller: 0.9
        case .hopper: 0.8
        case .jelly: 0.7
        case .puffer: 0.7 + 0.7 * size
        case .spitter: 0.8
        case .wisp: 0.6
        case .icicle: 0.4
        case .tumbler: 1.1
        }
    }

    var height: Double {
        switch kind {
        case .walker: 0.65
        case .prickly: 0.75
        case .flyer, .bobber: 0.6
        case .goose: 1.25
        case .roller: 0.85
        case .hopper: 0.75
        case .jelly: 0.8
        case .puffer: 0.6 + 0.7 * size
        case .spitter: 1.0
        case .wisp: 0.7
        case .icicle: 0.95
        case .tumbler: 1.2
        }
    }

    var box: Box { Box(center: p.x, bottom: p.y, width: width, height: height) }
    var harmful: Bool { state != .gone && state != .hidden && state != .dazed }

    var stompable: Bool {
        switch kind {
        case .walker, .flyer, .bobber, .goose, .roller, .hopper, .spitter: state != .gone
        case .jelly, .puffer, .prickly, .wisp, .icicle, .tumbler: false
        }
    }
}

struct Shot {
    enum Kind: UInt8 { case spit, feather }
    var kind: Kind
    var p: Vec, v: Vec
    var life = 5.0
    var stuck = false
    var box: Box { Box(center: p.x, bottom: p.y - 0.17, width: 0.34, height: 0.34) }
}

extension Stage {
    /// Creatures further away than this stand still until Tom comes closer.
    static let awake = 20.0

    mutating func moveFoes() {
        for i in foes.indices where foes[i].state != .gone {
            // Boulders come from far away.
            let reach = foes[i].kind == .tumbler ? Stage.awake * 1.7 : Stage.awake
            guard abs(foes[i].p.x - hero.p.x) < reach, abs(foes[i].p.y - hero.p.y) < reach else { continue }
            var foe = foes[i]
            moveFoe(&foe)
            foes[i] = foe
        }
    }

    private mutating func moveFoe(_ f: inout Foe) {
        f.timer = max(0, f.timer - dt)
        let t = time, toHero = hero.p.x - f.p.x
        switch f.kind {
        case .walker: patrol(&f, speed: 1.7)
        case .prickly: patrol(&f, speed: 1.1)
        case .roller:
            if f.state == .dazed { if f.timer == 0 { f.state = .calm } } else { patrol(&f, speed: 4.4) }
        case .flyer:
            glide(&f, x: 3.4 * wave(t / 5.2 + f.phase), y: 0.35 * wave(t / 1.7))
        case .bobber:
            glide(&f, x: 0, y: 1.9 * wave(t / 3.0 + f.phase))
            f.facing = toHero < 0 ? -1 : 1
        case .jelly:
            glide(&f, x: 0.3 * wave(t / 5 + f.phase), y: 1.5 * wave(t / 4.2 + f.phase))
        case .puffer:
            glide(&f, x: 2.4 * wave(t / 6.5 + f.phase), y: 0.2 * wave(t / 2.3))
            let near = (hero.p - f.p).length < 3.2
            f.size = approach(f.size, near ? 1 : 0, dt * (near ? 3 : 1))
        case .hopper: hop(&f, toHero)
        case .goose: guardPost(&f, toHero)
        case .spitter:
            f.facing = toHero < 0 ? -1 : 1
            if f.state == .calm {
                if f.timer == 0, abs(toHero) < 10, abs(hero.p.y - f.p.y) < 7 { f.state = .alert; f.timer = 0.5 }
            } else if f.timer == 0 {
                f.state = .calm
                f.timer = 1.9
                let reach = min(8, max(3, abs(toHero)))
                shots.append(Shot(kind: .spit, p: Vec(x: f.p.x + f.facing * 0.45, y: f.p.y + 0.95),
                                  v: Vec(x: f.facing * reach * 1.05, y: 5.6)))
                events.append(.spit(f.p))
            }
        case .wisp:
            // In the lava for a moment, then a leap of about five tiles.
            let cycle = (t / 2.9 + f.phase).truncatingRemainder(dividingBy: 1) * 2.9
            let up = 1.35, wasHidden = f.state == .hidden
            f.state = cycle < up ? .calm : .hidden
            let k = cycle / up
            f.v.y = cycle < up ? 1 - 2 * k : 0
            f.p.y = f.home.y + (cycle < up ? 5.2 * 4 * k * (1 - k) : -1)
            if wasHidden && f.state == .calm { events.append(.sizzle(f.p)) }
        case .icicle: drip(&f, toHero)
        case .tumbler:
            if f.state == .hidden {
                if f.timer == 0 { f.state = .calm; f.p = f.home; f.v = Vec(); events.append(.tumble(f.p)) }
            } else {
                f.v.x = f.facing * 5.2
                if walk(&f, stopAtEdge: false) || f.state == .gone {
                    if f.p.y > -2 { events.append(.crumble(f.p + Vec(y: 0.5))) }
                    f.state = .hidden
                    f.timer = 1.8
                }
            }
        }
    }

    private func glide(_ f: inout Foe, x: Double, y: Double) {
        let next = Vec(x: f.home.x + x, y: f.home.y + y)
        if next.x != f.p.x { f.facing = next.x < f.p.x ? -1 : 1 }
        f.v = (next - f.p) * (1 / dt)
        f.p = next
    }

    private func floor(_ x: Double, _ y: Double) -> Bool {
        let t = map.tile(cell(x), cell(y))
        return blocks(cell(x), cell(y)) || t == .plank || (t == .ladder && map.tile(cell(x), cell(y) + 1) != .ladder)
    }

    /// Moves a walking creature with its speed, and reports whether the way ahead is blocked.
    private func walk(_ f: inout Foe, stopAtEdge: Bool = true) -> Bool {
        f.v.y = max(f.v.y - Feel.fall * dt, -Feel.terminal)
        let ahead = f.p.x + f.v.x * dt + (f.v.x < 0 ? -1 : 1) * f.width / 2
        var blocked = false
        if f.v.x != 0 {
            let grounded = floor(f.p.x, f.p.y - 0.05)
            let wall = blocks(cell(ahead), cell(f.p.y + 0.1)) || blocks(cell(ahead), cell(f.p.y + f.height - 0.1))
                || hazard(cell(ahead), cell(f.p.y + 0.1))
            blocked = wall || (stopAtEdge && grounded && !floor(ahead, f.p.y - 0.05))
            if !blocked { f.p.x += f.v.x * dt }
        }
        let y = f.p.y + f.v.y * dt
        if f.v.y <= 0, floor(f.p.x, y), Double(cell(y)) + 1 <= f.p.y + 0.02 {
            f.p.y = Double(cell(y)) + 1
            f.v.y = 0
        } else {
            f.p.y = y
            if y < -4 { f.state = .gone }
        }
        return blocked
    }

    private func hazard(_ x: Int, _ y: Int) -> Bool {
        let t = map.tile(x, y)
        return t == .spikes || t == .water || t == .lava
    }

    private func patrol(_ f: inout Foe, speed: Double) {
        f.v.x = f.facing * speed
        if walk(&f) { f.facing = -f.facing }
    }

    private mutating func hop(_ f: inout Foe, _ toHero: Double) {
        let grounded = f.v.y == 0 && floor(f.p.x, f.p.y - 0.05)
        if grounded {
            f.v.x = 0
            if f.timer == 0 {
                f.timer = 1.25
                if abs(toHero) < 9 { f.facing = toHero < 0 ? -1 : 1 }
                let landing = f.p.x + f.facing * 1.5
                if floor(landing, f.p.y - 0.05), !hazard(cell(landing), cell(f.p.y + 0.1)) { f.v.x = f.facing * 3.0 }
                f.v.y = 11.5
                f.p.y += 0.01
            }
        }
        if walk(&f, stopAtEdge: false) { f.v.x = 0 }
    }

    private mutating func guardPost(_ f: inout Foe, _ toHero: Double) {
        switch f.state {
        case .calm:
            patrol(&f, speed: 1.3)
            if abs(hero.p.y - f.p.y) < 1.3, abs(toHero) < 7, hero.playing, clear(f.p.x, hero.p.x, f.p.y + 0.6) {
                f.state = .alert
                f.timer = 0.5
                f.facing = toHero < 0 ? -1 : 1
                events.append(.honk(f.p))
            }
        case .alert:
            f.v.x = 0
            _ = walk(&f)
            if f.timer == 0 { f.state = .rush; f.timer = 1.5 }
        case .rush:
            f.v.x = f.facing * 8
            if walk(&f) || f.timer == 0 { f.state = .dazed; f.timer = 1.3 }
        default:
            f.v.x = 0
            _ = walk(&f)
            if f.timer == 0 { f.state = .calm }
        }
    }

    private mutating func drip(_ f: inout Foe, _ toHero: Double) {
        switch f.state {
        case .calm:
            if abs(toHero) < 1.5, hero.p.y < f.p.y, f.p.y - hero.p.y < 9 { f.state = .alert; f.timer = 0.35 }
        case .alert:
            if f.timer == 0 { f.state = .fall; f.v.y = 0 }
        case .fall:
            f.v.y = max(f.v.y - 42 * dt, -18)
            f.p.y += f.v.y * dt
            if floor(f.p.x, f.p.y) || map.tile(cell(f.p.x), cell(f.p.y)) == .water || f.p.y < -2 {
                events.append(.shatter(f.p))
                f.state = .hidden
                f.timer = 3
                f.p = f.home
            }
        default:
            if f.timer == 0 { f.state = .calm }
        }
    }

    /// True when no wall stands between two columns at a height.
    private func clear(_ a: Double, _ b: Double, _ y: Double) -> Bool {
        for x in cell(min(a, b))...cell(max(a, b)) where blocks(x, cell(y)) { return false }
        return true
    }

    mutating func moveShots() {
        var i = 0
        while i < shots.count {
            shots[i].life -= dt
            if !shots[i].stuck {
                shots[i].v.y -= (shots[i].kind == .spit ? 15 : 5) * dt
                shots[i].p = shots[i].p + shots[i].v * dt
                let p = shots[i].p
                if blocks(cell(p.x), cell(p.y)) {
                    if shots[i].kind == .spit { events.append(.splat(p)); shots[i].life = 0 }
                    else { shots[i].stuck = true; shots[i].life = 0.8 }
                }
                if hero.playing, hero.box.hits(shots[i].box) {
                    if hurt(from: p.x) { shots[i].life = 0 }
                }
            }
            if shots[i].life <= 0 || shots[i].p.y < -3 { shots.remove(at: i) } else { i += 1 }
        }
    }
}
