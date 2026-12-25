// Plays every level with the game's own rules and proves that each star and the exit can be reached unharmed.
//
//     Tools/bot.sh                 all levels, several at a time
//     Tools/bot.sh 0 3             some levels
//     Tools/bot.sh --map 0         draws a level as text
//     Tools/bot.sh --hands         also tells how many hearts somebody with unsteady hands would lose, and where
import Foundation

struct Move { var pad: UInt8; var steps: Int }

/// How far a goal is for a cat: counted along footholds that lie within a jump of each other, not as the crow flies.
struct Route {
    static let none = 1e6
    private let map: LevelMap
    private var left: [Double]
    /// Which footholds lead straight to which others.
    private var onward: [Int: [Int]] = [:]

    init(_ stage: Stage, to p: Vec) {
        let map = stage.map, goal = (x: cell(p.x), y: cell(p.y)), shut = !stage.unlocked
        self.map = map
        let wide = map.width, high = map.height
        func open(_ x: Int, _ y: Int) -> Bool {
            guard x >= 0, x < wide, y >= 0 else { return false }
            let t = map.tile(x, y)
            return ![.ground, .ice, .spring, .crumble, .timber].contains(t) && !(t == .gate && shut)
        }
        // How high Tom gets from a tile, or 0 where he cannot stay.
        var power = [Double](repeating: 0, count: wide * high)
        for y in 0..<high { for x in 0..<wide where open(x, y) {
            let here = map.tile(x, y), below = y == 0 ? .air : map.tile(x, y - 1)
            let up: Double = switch here {
            case .spikes, .lava: 0
            case .ladder: 4.2
            case .water: 4.6
            case .wind: 5
            default: switch below {
                case .ground, .ice, .crumble, .plank, .ladder, .beatA, .beatB, .timber: 5.2
                case .spring: 9
                default: 0
                }
            }
            power[y * wide + x] = up
        } }
        func raise(_ x: Double, _ y: Double, _ up: Double) {
            let i = cell(x), j = cell(y)
            if open(i, j), j < high { power[j * wide + i] = max(power[j * wide + i], up) }
        }
        for lift in stage.lifts {
            var stops: [Vec] = []
            switch lift.way {
            case .line(let travel, _): stops = (0...14).map { lift.home + travel * (Double($0) / 14) }
            case .wheel: stops = (0..<24).map { lift.place(Lift.turn * Double($0) / 24) }
            case .ride(let until): stops = stride(from: lift.home.x, through: until, by: 1).map { Vec(x: $0, y: lift.home.y) }
            }
            for p in stops { for part in [0.5, 1.5, 2.5] { raise(p.x + part, p.y + 0.1, 5.2) } }
        }
        for rope in stage.ropes { for k in -4...4 { for grip in stride(from: 1.5, through: rope.length, by: 1) {
            var r = rope
            r.angle = 0.74 * Double(k) / 4
            raise(r.point(grip).x, r.point(grip).y - Feel.reach, 3.9)
        } } }
        for foe in stage.foes where [.flyer, .bobber].contains(foe.kind) { for k in -3...3 { raise(foe.p.x + Double(foe.kind == .flyer ? k : 0), foe.p.y + 0.6, 4.5) } }
        for foe in stage.foes where [.walker, .hopper].contains(foe.kind) { for k in -4...4 { raise(foe.p.x + Double(k), foe.p.y + 0.1, 6.3) } }
        for foe in stage.foes where foe.kind == .roller { for k in -5...5 { raise(foe.p.x + Double(k), foe.p.y + 0.1, 7.3) } }

        // Up, across, and down again, at any height the jump allows.
        func clear(_ a: (x: Int, y: Int), _ b: (x: Int, y: Int), _ up: Double) -> Bool {
            let top = max(a.y, b.y)
            for h in top...max(top, a.y + Int(up)) {
                if (a.y...h).allSatisfy({ open(a.x, $0) }), (min(a.x, b.x)...max(a.x, b.x)).allSatisfy({ open($0, h) }),
                   (b.y...h).allSatisfy({ open(b.x, $0) }) { return true }
            }
            // Down beside something, and in from the side.
            guard b.y < a.y, a.x != b.x else { return false }
            let way = b.x > a.x ? 1 : -1
            return stride(from: a.x + way, to: b.x, by: way).contains { c in
                abs(b.x - c) < 5 && (b.y...a.y).allSatisfy { open(c, $0) } && (min(a.x, c)...max(a.x, c)).allSatisfy { open($0, a.y) }
                    && (min(c, b.x)...max(c, b.x)).allSatisfy { open($0, b.y) }
            }
        }
        let holds = power.indices.filter { power[$0] > 0 }
        var into: [[(Int, Double)]] = Array(repeating: [], count: wide * high)
        for s in holds {
            let a = (x: s % wide, y: s / wide), up = power[s]
            // What he wants is within reach of his paws a little earlier than a foothold would be.
            for dy in -12...(Int(up) + 1) { for dx in -11...11 where dx != 0 || dy != 0 {
                let b = (x: a.x + dx, y: a.y + dy)
                guard b.x >= 0, b.x < wide, b.y >= 0, b.y < high else { continue }
                let t = b.y * wide + b.x, target = b == goal
                guard target || dy <= Int(up) else { continue }
                guard target || power[t] > 0, Double(abs(dx)) <= 8.4 - max(0, Double(dy) + 5.2 - max(up, 5.2)) * 0.5 + max(0, Double(-dy)) * 0.3, clear(a, b, up) else { continue }
                into[t].append((s, Double(abs(dx) + abs(dy)) + (abs(dx) > 1 || dy != 0 ? 1.5 : 0)))
            } }
        }
        for t in into.indices { for (s, _) in into[t] { onward[s, default: []].append(t) } }
        left = Array(repeating: Route.none, count: wide * high)
        var heap = Heap()
        left[goal.y * wide + goal.x] = 0
        heap.push(goal.y * wide + goal.x, 0)
        while let t = heap.pop() {
            for (s, step) in into[t] where left[t] + step < left[s] {
                left[s] = left[t] + step
                heap.push(s, left[s])
            }
        }
        // In mid-air, what counts is where he can still come down.
        let known = left
        for y in 0..<high { for x in 0..<wide where open(x, y) && power[y * wide + x] == 0 && (x, y) != goal {
            for dx in -4...4 where (min(x, x + dx)...max(x, x + dx)).allSatisfy({ open($0, y) }) {
                var j = y
                while j >= 0, open(x + dx, j) {
                    let there = known[j * wide + x + dx]
                    if power[j * wide + x + dx] > 0 || (x + dx, j) == goal {
                        left[y * wide + x] = min(left[y * wide + x], there + Double(abs(dx)) + 0.4 * Double(y - j))
                    }
                    j -= 1
                }
            }
        } }
    }

    /// When there is no way: the two footholds closest to each other, one that Tom can get to and one that leads on.
    func broken(from p: Vec) -> String {
        func at(_ i: Int) -> Vec { Vec(x: Double(i % map.width), y: Double(i / map.width)) }
        let holds = onward.keys.sorted()
        guard let start = holds.min(by: { (at($0) - p).length < (at($1) - p).length }) else { return "" }
        var seen: Set<Int> = [start], queue = [start]
        while let i = queue.popLast() { for t in onward[i] ?? [] where seen.insert(t).inserted { queue.append(t) } }
        var best = (Double.infinity, start, start)
        for b in left.indices where left[b] < Route.none { for a in seen { let d = (at(a) - at(b)).length; if d < best.0 { best = (d, a, b) } } }
        return ", the way breaks off between \(best.1 % map.width), \(best.1 / map.width) and \(best.2 % map.width), \(best.2 / map.width)"
    }

    /// From where Tom is now. Leaping ahead of his carriage does not bring him any closer, unless he can swim.
    func callAsFunction(_ s: Stage) -> Double {
        let h = s.hero, far = self(h.p)
        if h.grounded && h.lift < 0 { return far }
        for l in s.lifts { if case .ride(let until) = l.way, h.p.x > l.home.x, h.p.x < until + 3, abs(h.p.y - l.p.y) < 8, h.p.x > l.p.x + 2.5,
                                 map.tile(cell(h.p.x), max(0, cell(l.p.y) - 3)) != .water { return max(far, self(Vec(x: l.p.x + 2.5, y: l.p.y))) } }
        return far
    }

    func callAsFunction(_ p: Vec) -> Double {
        let x = min(max(cell(p.x), 0), map.width - 1), y = min(max(cell(p.y + 0.1), 0), map.height - 1)
        return left[y * map.width + x]
    }
}

struct Node { var parent: Int32; var move: Move; var stage: Stage?; var ticks: Int32; var fear = 0.0 }

/// The buttons worth trying: up and down only matter on ladders, ropes and in water.
func choices(_ s: Stage) -> [UInt8] {
    let x = cell(s.hero.p.x)
    let near = s.hero.mode != .foot || s.map.tile(x, cell(s.hero.p.y + 0.5)) == .ladder || s.map.tile(x, cell(s.hero.p.y - 0.1)) == .ladder
    return near ? [2, 18, 1, 17, 0, 16, 4, 8, 6, 5, 10, 9] : [2, 18, 1, 17, 0, 16]
}

/// Holds some buttons for nine steps. Nothing comes back if that costs a heart.
func play(_ stage: Stage, _ pad: UInt8, hearts: Int, _ done: (Stage) -> Bool) -> (Stage, won: Bool)? {
    var next = stage
    for _ in 0..<9 {
        next.step(Pad(bits: pad))
        if next.hero.hearts < hearts || next.hero.mode == .lost { return nil }
        if done(next) { return (next, true) }
    }
    return (next, false)
}

/// States this alike count as the same.
func key(_ s: Stage) -> UInt64 {
    let h = s.hero
    var key = UInt64(bitPattern: Int64((h.p.x * 3).rounded())) & 0xFFF
    key = key << 10 | UInt64(bitPattern: Int64((h.p.y * 3).rounded())) & 0x3FF
    key = key << 5 | UInt64(bitPattern: Int64((h.v.x / 2.6).rounded())) & 0x1F
    key = key << 5 | UInt64(bitPattern: Int64((h.v.y / 3.6).rounded())) & 0x1F
    key = key << 3 | UInt64(h.mode.rawValue)
    key = key << 2 | (h.airJump ? 1 : 0) | (h.heldJump ? 2 : 0)
    key = key << 5 | UInt64(s.tick / 45 % 24)
    // It matters where a carriage is, once it has set off.
    for l in s.lifts { if case .ride = l.way, l.p.x > l.home.x { key ^= UInt64(l.p.x * 0.8) &* 0x9E3779B97F4A7C15 } }
    return key
}

/// Plays a path again, to see exactly where it ends and to trim the last move.
func replay(_ start: Stage, _ path: [Move], _ done: (Stage) -> Bool) -> (Stage, [Move]) {
    var end = start, path = path
    for k in path.indices {
        for s in 0..<path[k].steps {
            end.step(Pad(bits: path[k].pad))
            if k == path.count - 1, done(end) { path[k].steps = s + 1; return (end, path) }
        }
    }
    return (end, path)
}

/// How close a failed search came, to show where a level is too hard.
typealias Closest = (left: Double, at: Vec)

/// How uneasy a moment is: something sharp or hungry close by, nothing below, or the very edge of something.
func risk(_ s: Stage) -> Double {
    let b = s.hero.box, wide = Box(x0: b.x0 - 0.5, y0: b.y0 - 0.3, x1: b.x1 + 0.5, y1: b.y1 + 0.3)
    var r = 0.0
    for f in s.foes where f.harmful && abs(f.p.x - s.hero.p.x) < 3 && wide.hits(f.box) { r += 1 }
    for shot in s.shots where wide.hits(shot.box) { r += 1 }
    for (x, y) in [(b.x0 - 0.3, b.y0 + 0.2), (b.x1 + 0.3, b.y0 + 0.2), (s.hero.p.x, b.y0 - 0.5), (s.hero.p.x, b.y1 + 0.4)] where [.spikes, .fangs].contains(s.map.tile(cell(x), cell(y))) { r += 0.5 }
    let h = s.hero
    if h.grounded {
        if h.lift >= 0 { if abs(h.p.x - s.lifts[h.lift].p.x - Lift.width / 2) > 1.1 { r += 0.25 } }
        else if !s.blocks(cell(h.p.x), cell(h.p.y - 0.1)), s.map.tile(cell(h.p.x), cell(h.p.y - 0.1)) != .plank { r += 0.15 }
        // A block that is about to go.
        let t = s.map.tile(cell(h.p.x), cell(h.p.y - 0.1)), sun = s.tick / Stage.turn % 2 == 0
        if t == .beatA && !sun || t == .beatB && sun { r += 0.3 }
    } else if h.mode == .foot {
        let x = cell(h.p.x), top = cell(h.p.y)
        let below = stride(from: top, to: max(-1, top - 10), by: -1).contains { y in s.blocks(x, y) || [.plank, .water, .ladder].contains(s.map.tile(x, y)) }
        if !below { r += s.lifts.contains { h.p.x > $0.p.x - 0.2 && h.p.x < $0.p.x + Lift.width + 0.2 && $0.p.y < h.p.y } ? 0.04 : 0.14 }
    }
    return r
}

/// Weighted best-first search over the real simulation. A patient player gives up time for safety.
func search(from start: Stage, limit: Int, patient: Bool = false, _ closest: inout Closest, estimate: (Stage) -> Double, done: (Stage) -> Bool) -> (Stage, [Move])? {
    var nodes = [Node(parent: -1, move: Move(pad: 0, steps: 0), stage: start, ticks: 0)]
    var heap = Heap(), seen = Set<UInt64>()
    heap.push(0, estimate(start))
    var expanded = 0
    closest.left = .infinity
    while let i = heap.pop(), expanded < limit {
        guard let stage = nodes[i].stage else { continue }
        nodes[i].stage = nil
        expanded += 1
        let left = estimate(stage)
        if left < closest.left { closest = (left, stage.hero.p) }
        for pad in choices(stage) {
            guard let (next, won) = play(stage, pad, hearts: stage.hero.hearts, done),
                  won || seen.insert(key(next)).inserted else { continue }
            // He does not hop about for nothing.
            let ticks = nodes[i].ticks + 9, fear = nodes[i].fear + risk(next) + (pad & 16 != 0 && !stage.hero.heldJump ? 0.3 : 0)
            nodes.append(Node(parent: Int32(i), move: Move(pad: pad, steps: 9), stage: next, ticks: ticks, fear: fear))
            if won {
                var path: [Move] = [], at = nodes.count - 1
                while at > 0 { path.append(nodes[at].move); at = Int(nodes[at].parent) }
                return replay(start, path.reversed(), done)
            }
            heap.push(nodes.count - 1, Double(ticks) * dt * (patient ? 1.6 : 6) + fear * (patient ? 5 : 1.2) + estimate(next) * 2.2)
        }
    }
    return nil
}

/// Keeps a crowd of different fights going at once and moves them all forward together, until one lands the hit.
func fight(from start: Stage, seconds: Double) -> (Stage, [Move])? {
    guard let hits = start.boss?.hits else { return nil }
    var crowd: [(stage: Stage, trail: Int)] = [(start, -1)]
    var trail: [(parent: Int, pad: UInt8)] = []
    var dice = Dice(7)
    for _ in 0..<Int(seconds / dt / 9) {
        var next: [(stage: Stage, trail: Int, score: Double)] = [], seen = Set<Int>()
        for one in crowd {
            for pad in [2, 18, 1, 17, 0, 16] as [UInt8] {
                var s = one.stage, alive = true
                for _ in 0..<9 {
                    s.step(Pad(bits: pad))
                    if s.hero.hearts < start.hero.hearts || s.hero.mode == .lost { alive = false; break }
                }
                guard alive, let b = s.boss else { continue }
                let h = s.hero, key = Int((h.p.x * 2).rounded()) * 4000 + Int((h.p.y * 2).rounded()) * 40 + Int((h.v.y / 5).rounded()) + 10
                guard b.hits < hits || seen.insert(key * 4 + (h.airJump ? 1 : 0) + (h.heldJump ? 2 : 0)).inserted else { continue }
                trail.append((one.trail, pad))
                if b.hits < hits {
                    var run: [Move] = [], k = trail.count - 1
                    while k >= 0 { run.append(Move(pad: trail[k].pad, steps: 9)); k = trail[k].parent }
                    return (s, run.reversed())
                }
                let away = abs(b.p.x - h.p.x)
                let score = b.state == .stuck ? away + (h.p.y > b.p.y + 2 ? 0 : 3) : abs(away - 5) + dice.roll() * 6
                next.append((s, trail.count - 1, score))
            }
        }
        crowd = next.sorted { $0.score < $1.score }.prefix(240).map { ($0.stage, $0.trail) }
        if crowd.isEmpty { return nil }
    }
    return nil
}

struct Heap {
    private var items: [(Int, Double)] = []
    mutating func push(_ i: Int, _ f: Double) {
        items.append((i, f))
        var c = items.count - 1
        while c > 0, items[(c - 1) / 2].1 > items[c].1 { items.swapAt(c, (c - 1) / 2); c = (c - 1) / 2 }
    }
    mutating func pop() -> Int? {
        guard let first = items.first else { return nil }
        let last = items.removeLast()
        if !items.isEmpty {
            items[0] = last
            var p = 0
            while true {
                var c = 2 * p + 1
                guard c < items.count else { break }
                if c + 1 < items.count, items[c + 1].1 < items[c].1 { c += 1 }
                guard items[c].1 < items[p].1 else { break }
                items.swapAt(p, c); p = c
            }
        }
        return first.0
    }
}

/// Not in mid-air or out of breath, where a star could be the last thing Tom ever takes.
func settled(_ s: Stage) -> Bool { s.hero.grounded || [.climb, .rope].contains(s.hero.mode) || s.hero.mode == .swim && s.hero.air > 0.35 }

/// Whether there is any way to stay unharmed for the next moments.
func survives(_ s: Stage, _ depth: Int = 6) -> Bool {
    depth == 0 || choices(s).contains { pad in play(s, pad, hearts: s.hero.hearts, { _ in false }).map { survives($0.0, depth - 1) } ?? false }
}

/// Reaches every star, nearest first, and then the exit. Returns the whole run.
func solve(_ level: Level, limit: Int) -> (moves: [Move], problems: [String]) {
    let map = level.map
    var stage = Stage(map), run: [Move] = [], problems: [String] = [], closest: Closest = (.infinity, Vec())

    func go(_ name: String, _ found: (Stage, [Move])?) {
        if let (end, moves) = found { stage = end; run += moves } else {
            problems.append(String(format: "cannot reach \(name), closest at %.1f, %.1f", closest.at.x, closest.at.y))
        }
    }

    if stage.boss != nil {
        while let hits = stage.boss?.hits, hits > 0, problems.isEmpty { go("hit \(6 - hits)", fight(from: stage, seconds: 40)) }
        if problems.isEmpty { go("the end", replay(stage, [Move(pad: 0, steps: 900)]) { $0.hero.mode == .won }) }
        return (run, problems)
    }

    let stars = stage.stars.count
    if stars != 3 { problems.append("has \(stars) stars") }
    if map.all("?").count != level.cards.count { problems.append("has \(map.all("?").count) signs for \(level.cards.count) postcards") }
    if map.tiles.contains(.gate) != (stage.keys > 0) { problems.append("has gates without keys, or keys without gates") }
    // Whatever is nearest comes next. The flags break the way into stretches.
    var goals = map.pickups.enumerated().filter { [.star, .key].contains($0.element.kind) }
        .map { i, item in (name: "the \(item.kind)", at: item.p, done: { (s: Stage) in s.taken[i] }) }
    goals += stage.flags.enumerated().map { i, p in (name: "the flag", at: p, done: { (s: Stage) in s.flag >= i }) }
    while !goals.isEmpty {
        goals.removeAll { $0.done(stage) }
        let routes = goals.map { Route(stage, to: $0.at) }
        guard let n = goals.indices.min(by: { routes[$0](stage.hero.p) < routes[$1](stage.hero.p) }) else { break }
        let goal = goals.remove(at: n), route = routes[n], name = "\(goal.name) at \(Int(goal.at.x)), \(Int(goal.at.y))"
        guard route(stage.hero.p) < Route.none else { problems.append("no way to \(name)" + route.broken(from: stage.hero.p)); continue }
        go(name, search(from: stage, limit: limit, &closest, estimate: { goal.done($0) ? 0 : 10 + route($0) },
                        done: { goal.done($0) && settled($0) && survives($0) }))
    }
    guard let exit = stage.exit else { return (run, problems + ["has no exit"]) }
    let route = Route(stage, to: exit)
    guard route(stage.hero.p) < Route.none else { return (run, problems + ["no way to the exit" + route.broken(from: stage.hero.p)]) }
    go("the exit", search(from: stage, limit: limit, &closest, estimate: { route($0) }, done: { $0.hero.mode == .won }))
    return (run, problems)
}

/// Plays some moves the way a person would who knows what to do but not to the split second: jumps come up to a tenth of
/// a second early or late, and he steers towards where he meant to be with some delay. Returns how often that costs a
/// heart, and where.
func fumble(_ start: Stage, _ moves: [Move], _ dice: inout Dice, tries: Int = 24) -> (lost: Double, at: Vec) {
    let pads = moves.flatMap { Array(repeating: Pad(bits: $0.pad), count: $0.steps) }
    /// Where a carriage is that has set off.
    func carriage(_ s: Stage) -> Double? { s.lifts.first { if case .ride = $0.way { $0.p.x > $0.home.x + 0.01 } else { false } }?.p.x }
    var clean = start, plan: [Vec] = [], rolled: [Double?] = [], lost = 0, at = Vec()
    for pad in pads { clean.step(pad); plan.append(clean.hero.p); rolled.append(carriage(clean)) }
    // Three dice make a bell curve.
    func slip(_ most: Double) -> Int { Int(((dice.roll() + dice.roll() + dice.roll()) / 1.5 - 1) * most) }
    for _ in 0..<tries {
        // When each press of the jump button really comes, and when it ends.
        var jump = [Bool](repeating: false, count: pads.count), i = 0
        while i < pads.count {
            guard pads[i].jump else { i += 1; continue }
            var j = i
            while j < pads.count, pads[j].jump { j += 1 }
            let a = max(0, i + slip(12)), b = max(a + 3, j + slip(12))
            for q in a..<max(a, min(b, jump.count)) { jump[q] = true }
            i = j
        }
        var s = start, seen: [Double] = [], late = 0, step = 0
        while step - late < pads.count {
            // On a carriage he goes by where it is, not by the clock.
            let i = min(max(0, step - late), pads.count - 1)
            if let then = rolled[i], let now = carriage(s), abs(then - now) > 0.1, abs(then - now) < 4 { late = min(max(late + (then > now ? 1 : -1), -120), 240) }
            step += 1
            var pad = pads[i]
            pad.jump = jump[i]
            // How far off he is, as he saw it a tenth of a second ago.
            seen.append(plan[i].x - s.hero.p.x)
            let off = seen.count > 12 ? seen[seen.count - 12] : 0
            if s.hero.mode == .foot || s.hero.mode == .swim, abs(off) > 0.25 {
                pad.right = off > 0 && (pad.right || off > 0.5) || pad.right && off > -0.5 && s.hero.v.x < 3
                pad.left = off < 0 && (pad.left || off < -0.5) || pad.left && off < 0.5 && s.hero.v.x > -3
                if pad.left && pad.right { pad.left = off < 0; pad.right = off > 0 }
            }
            s.step(pad)
            if s.hero.hearts < start.hero.hearts || s.hero.mode == .lost { lost += 1; at = s.hero.p; break }
        }
    }
    return (Double(lost) / Double(tries), at)
}

/// The hearts such a player loses on the way through a level, and the worst places. Between two safe places he takes the
/// bot's way, or, where that often goes wrong, waits for a better moment.
func unsteady(_ level: Level, _ moves: [Move]) -> (hearts: Double, worst: [(at: Vec, lost: Double)]) {
    var stage = Stage(level.map), legs: [(start: Stage, moves: [Move])] = [(stage, [])], count = 0
    for m in moves { for _ in 0..<m.steps {
        stage.step(Pad(bits: m.pad))
        count += 1
        if legs[legs.count - 1].moves.last?.pad == m.pad { legs[legs.count - 1].moves[legs[legs.count - 1].moves.count - 1].steps += 1 } else { legs[legs.count - 1].moves.append(Move(pad: m.pad, steps: 1)) }
        let h = stage.hero
        if h.grounded, h.lift < 0, [.ground, .ice, .plank, .timber].contains(h.surface), h.safe == h.p, risk(stage) == 0, count > 40 { legs.append((stage, [])); count = 0 }
    } }
    var dice = Dice(level.id + 3), hearts = 0.0, worst: [(at: Vec, lost: Double)] = []
    for (k, leg) in legs.enumerated() where !leg.moves.isEmpty {
        var (lost, at) = fumble(leg.start, leg.moves, &dice)
        if lost > 0.2, k + 1 < legs.count {
            let goal = legs[k + 1].start, route = Route(leg.start, to: goal.hero.p + Vec(y: 0.1))
            let wanted = level.map.pickups.indices.filter { goal.taken[$0] && [.star, .key].contains(level.map.pickups[$0].kind) }
            for pause in stride(from: 0, through: 5, by: 1) where lost > 0.12 {
                var start = leg.start, nearest: Closest = (.infinity, Vec())
                for _ in 0..<(pause * 50) { start.step(Pad()) }
                guard start.hero.hearts == leg.start.hero.hearts, start.hero.playing, route(start.hero.p) < Route.none,
                      let (_, other) = search(from: start, limit: 70_000, patient: true, &nearest, estimate: { s in route(s) + 10 * Double(wanted.filter { !s.taken[$0] }.count) },
                                              done: { s in s.hero.grounded && (s.hero.p - goal.hero.p).length < 1.5 && wanted.allSatisfy { s.taken[$0] } }) else { continue }
                let (p, where_) = fumble(start, other, &dice)
                if p < lost { (lost, at) = (p, where_) }
            }
        }
        hearts += lost / max(0.1, 1 - lost)
        if lost > 0.3 { worst.append((at, lost)) }
    }
    return (hearts, worst.sorted { $0.lost > $1.lost })
}

setvbuf(stdout, nil, _IOLBF, 0)
var arguments = Array(CommandLine.arguments.dropFirst())
var out: String?
if let i = arguments.firstIndex(of: "--out") { out = arguments[i + 1]; arguments.removeSubrange(i...(i + 1)) }
var limit = 500_000
if let i = arguments.firstIndex(of: "--limit") { limit = Int(arguments[i + 1])!; arguments.removeSubrange(i...(i + 1)) }
let showMap = arguments.first == "--map", hands = arguments.contains("--hands")
let ids = arguments.compactMap(Int.init)
let chosen = Atlas.levels.filter { ids.isEmpty || ids.contains($0.id) }
if showMap {
    for level in chosen {
        for y in (0..<level.map.height).reversed() {
            print(String(format: "%3d ", y) + (0..<level.map.width).map { x -> String in
                if let s = level.map.spawns.first(where: { $0.x == x && $0.y == y }) { return String(s.kind) }
                return [".", "#", "=", "-", "H", "~", "L", "^", "V", "w", "c", "M", "%", "D", "A", "B", "T"][Int(level.map.tile(x, y).rawValue)]
            }.joined())
        }
    }
    exit(0)
}

func report(_ level: Level) -> (text: String, good: Bool) {
    let began = Date()
    let (moves, problems) = solve(level, limit: limit)
    // The proof: play the whole run once more from the start.
    var stage = Stage(level.map)
    for m in moves { for _ in 0..<m.steps { stage.step(Pad(bits: m.pad)) } }
    let stars = stage.stars.filter { $0 }.count, won = stage.hero.mode == .won
    let good = problems.isEmpty && won && (stars == 3 || level.realm == .palace) && stage.hero.hearts == Feel.hearts
    let coins = level.map.pickups.filter { $0.kind == .coin }.count
    var text = "\(good ? "ok  " : "FAIL") \(level.id) \(level.name): \(level.map.width)x\(level.map.height), \(stars) stars, "
        + "\(stage.coins)/\(coins) coins, \(level.map.all("F").count) flags, \(stage.foes.count) creatures, "
        + String(format: "run %.0f s, searched %.0f s", stage.time, -began.timeIntervalSinceNow)
    for p in problems { text += "\n       " + p }
    if !good { text += String(format: "\n       stopped at %.1f, %.1f", stage.hero.p.x, stage.hero.p.y) }
    if hands, good, level.realm != .palace {
        let (hearts, worst) = unsteady(level, moves)
        text += String(format: ", unsteady hands lose %.1f hearts", hearts) + worst.prefix(4).map { String(format: "\n       %.0f of 100 fail near %.0f, %.0f", $0.lost * 100, $0.at.x, $0.at.y) }.joined()
    }
    if let out {
        // Runs of the same buttons, as hexadecimal pairs of buttons and length.
        let hex = moves.map { String(format: "%02x%02x", $0.pad, $0.steps) }.joined()
        try! hex.write(toFile: "\(out)/\(level.id).run", atomically: true, encoding: .utf8)
    }
    return (text, good)
}

// Several levels at once, but some of the processor stays free for whoever is at the computer.
let lock = NSLock(), queue = OperationQueue()
var results: [Int: (text: String, good: Bool)] = [:], next = 0
queue.maxConcurrentOperationCount = max(1, ProcessInfo.processInfo.activeProcessorCount - 3)
for (i, level) in chosen.enumerated() {
    queue.addOperation {
        let r = report(level)
        lock.withLock {
            results[i] = r
            while let ready = results[next] { print(ready.text); next += 1 }
        }
    }
}
queue.waitUntilAllOperationsAreFinished()
exit(results.values.allSatisfy(\.good) ? 0 : 1)
