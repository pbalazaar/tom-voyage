/// Emperor Pavo. Five stomps while his beak is stuck in the floor, and the sun is whole again.
struct Pavo {
    enum State: UInt8 { case waiting, arrive, strut, tell, fan, rise, hover, rain, shake, dive, stuck, reel, beaten }

    var home: Vec
    var p: Vec
    var v = Vec()
    var facing = -1.0
    var state = State.waiting
    var timer = 1.2
    var hits = 5
    var next = 0            // position in the current pattern
    var drop = 0.0

    init(home: Vec) {
        self.home = home
        p = home + Vec(y: 11)
    }

    var box: Box { Box(center: p.x, bottom: p.y, width: 1.3, height: 2.0) }
    var harmful: Bool { state == .strut || state == .dive || state == .rain || state == .hover || state == .shake }
    var anger: Double { Double(5 - hits) }
    /// What he does before each dive. He adds to it as he loses feathers.
    var pattern: [State] {
        switch hits {
        case 5: [.fan]
        case 4: [.fan, .fan]
        case 3: [.rain]
        case 2: [.fan, .rain]
        default: [.rain, .fan, .fan]
        }
    }
}

extension Stage {
    mutating func moveBoss() {
        guard var b = boss else { return }
        defer { boss = b }
        b.timer = max(0, b.timer - dt)
        let done = b.timer == 0, height = 6.2
        if b.state == .strut || b.state == .hover { b.facing = hero.p.x < b.p.x ? -1 : 1 }

        switch b.state {
        case .waiting:
            if done { b.state = .arrive; b.timer = 1.5; events.append(.bossRise(b.p)) }
        case .arrive:
            b.p.y = approach(b.p.y, b.home.y, 9 * dt)
            if b.p.y == b.home.y, done { events.append(.bossLand(b.p)); begin(&b) }
        case .strut:
            b.p.x = clampX(b.p.x + b.facing * (2.3 + 0.35 * b.anger) * dt)
            if done {
                let plan = b.pattern
                if b.next < plan.count, plan[b.next] == .fan {
                    b.state = .tell; b.timer = 0.65
                } else { lift(&b) }
            }
        case .tell:
            if done {
                b.state = .fan
                b.timer = 0.55
                b.next += 1
                let n = 4 + Int(b.anger)
                for i in 0..<n {
                    // From nearly flat on one side, over the top, to nearly flat on the other.
                    let turn = 0.04 + 0.42 * Double(i) / Double(n - 1)
                    shots.append(Shot(kind: .feather, p: b.p + Vec(y: 1.4), v: Vec(x: 8 * wave(turn + 0.25), y: 8 * wave(turn))))
                }
                events.append(.bossFan(b.p))
            }
        case .fan:
            if done { b.state = .strut; b.timer = 0.7 }
        case .rise:
            b.p.y = approach(b.p.y, b.home.y + height, 9 * dt)
            if b.p.y == b.home.y + height {
                if b.next < b.pattern.count, b.pattern[b.next] == .rain {
                    b.state = .rain
                    b.facing = b.p.x < Double(map.width) / 2 ? 1 : -1
                    b.drop = 0.2
                    b.next += 1
                } else { b.state = .hover; b.timer = 1.25 - 0.1 * b.anger }
            }
        case .rain:
            b.p.x += b.facing * 7 * dt
            b.drop -= dt
            if b.drop <= 0 {
                b.drop = 0.36 - 0.02 * b.anger
                shots.append(Shot(kind: .feather, p: b.p, v: Vec(x: 0, y: -2.5)))
                events.append(.spit(b.p))
            }
            if clampX(b.p.x) != b.p.x {
                b.p.x = clampX(b.p.x)
                if b.next < b.pattern.count { b.state = .dive; b.v.y = -6 } else { b.state = .hover; b.timer = 1.1 }
            }
        case .hover:
            b.p.x = clampX(approach(b.p.x, hero.p.x, (5.5 + 0.5 * b.anger) * dt))
            if done { b.state = .shake; b.timer = 0.4 }
        case .shake:
            if done { b.state = .dive; b.v.y = -10 }
        case .dive:
            b.v.y = max(b.v.y - 60 * dt, -22)
            b.p.y += b.v.y * dt
            if b.p.y <= b.home.y {
                b.p.y = b.home.y
                b.v = Vec()
                events.append(.bossLand(b.p))
                if b.next < b.pattern.count { b.state = .strut; b.timer = 0.6 } else {
                    b.state = .stuck
                    b.timer = 2.4 - 0.15 * b.anger
                    if b.hits <= 3 {
                        for side in [-1.0, 1] {
                            shots.append(Shot(kind: .feather, p: b.p + Vec(x: side, y: 0.35), v: Vec(x: side * 7.5, y: 1.6)))
                        }
                    }
                }
            }
        case .stuck:
            if done { begin(&b) }
        case .reel:
            b.v.y -= 30 * dt
            b.p.x = clampX(b.p.x + b.v.x * dt)
            b.p.y = max(b.home.y, b.p.y + b.v.y * dt)
            if done, b.p.y == b.home.y { begin(&b) }
        case .beaten:
            b.v.y -= 30 * dt
            b.p.y = max(b.home.y, b.p.y + b.v.y * dt)
            if done, hero.playing { hero.mode = .won; hero.shield = 0; events.append(.won(hero.p)) }
        }

        guard hero.playing, b.state != .beaten, b.state != .reel, b.state != .waiting, hero.box.hits(b.box) else { return }
        let above = hero.p.y > b.p.y + 1.35 && hero.v.y < 0 && hero.mode == .foot
        if above, b.state == .stuck {
            b.hits -= 1
            bounce(15)
            shots.removeAll()
            events.append(.bossHit(b.p + Vec(y: 1.6), b.hits))
            b.state = b.hits == 0 ? .beaten : .reel
            b.timer = b.hits == 0 ? 3.2 : 1.1
            b.v = Vec(x: b.p.x < Double(map.width) / 2 ? 7 : -7, y: 13)
            if b.hits == 0 { events.append(.bossBeaten(b.p)) }
        } else if above {
            bounce(14)
            events.append(.clang(b.p + Vec(y: 2)))
        } else if b.harmful { _ = hurt(from: b.p.x) }
    }

    private func begin(_ b: inout Pavo) {
        b.state = .strut
        b.timer = 1.1 - 0.1 * b.anger
        b.next = 0
    }

    private mutating func lift(_ b: inout Pavo) {
        b.state = .rise
        events.append(.bossRise(b.p))
    }

    private func clampX(_ x: Double) -> Double { min(max(x, 2.2), Double(map.width) - 2.2) }
}
