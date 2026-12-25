// Writes the levels down for the web version, and plays them so that it can compare its own rules with the game's.
//
//     rules levels <file>                          every level, already parsed
//     rules trace <folder of runs> <folder>        plays what the test bot played (Tools/bot.sh --out), a lot of rough play,
//                                                  and rough play in levels that are a jumble of everything. Notes the
//                                                  buttons and, after every step, a mark of everything there is
//     rules state <trace> <part> <step>            everything at one moment, to see what differs
//
// Tools/web.sh builds it, web/test/rules.ts compares.
import Foundation

// MARK: The levels

struct Sheet: Encodable {
    struct Drawing: Encodable { var width, height: Int, tall, icy: Bool, tiles, spawns: String }
    var realm, name, mood: String, dark: Bool, cards: [String], map: Drawing

    init(_ l: Level) {
        let m = l.map, marks = Array(".#=-H~L^VwcM%DABT")
        for (i, c) in marks.enumerated() { precondition(Tile(c)?.rawValue == UInt8(i)) }
        (realm, name, mood, dark, cards) = ("\(l.realm)", l.name, "\(l.mood)", l.dark, l.cards)
        map = Drawing(width: m.width, height: m.height, tall: m.tall, icy: m.icy, tiles: String(m.tiles.map { marks[Int($0.rawValue)] }),
                      spawns: m.spawns.map { "\($0.kind)\($0.x),\($0.y)" + ($0.length > 0 ? ",\($0.length)" : "") }.joined(separator: " "))
    }
}

// MARK: Levels nobody would draw

/// Everything next to everything else, so that things get tried which never meet in the real levels.
func jumble(_ id: Int) -> Level {
    var dice = Dice(id)
    let wide = 30 + dice.pick(40), high = 14 + dice.pick(16)
    var rows = [[Character]](repeating: Array(repeating: ".", count: wide), count: high)
    func some(_ from: String, _ dice: inout Dice) -> Character { Array(from)[dice.pick(from.count)] }
    rows[high - 1] = Array(repeating: some("###~L=", &dice), count: wide)
    for _ in 0..<(wide * high / 14) {
        let c = some("######==TT----HHH~~~~~~Lcccww%DAABBM^V.", &dice), x = dice.pick(wide), y = dice.pick(high)
        // Boards are flat, ladders narrow and ponds deep.
        let size = switch c {
        case "-", "c", "^", "V": (x: 1 + dice.pick(8), y: 1)
        case "H", "w": (x: 1 + dice.pick(2), y: 2 + dice.pick(8))
        case "~": (x: 2 + dice.pick(12), y: 1 + dice.pick(6))
        case "M": (x: 1, y: 1)
        default: (x: 1 + dice.pick(7), y: 1 + dice.pick(3))
        }
        for i in y..<min(high, y + size.y) { for j in x..<min(wide, x + size.x) { rows[i][j] = c } }
    }
    for _ in 0..<(wide * high / 16) { rows[dice.pick(high)][dice.pick(wide)] = some("abdghjkprstfiiabdghjkprstf123456RRooo*+KFO?W", &dice) }
    for i in 1..<high { for j in 0..<wide where "R|".contains(rows[i - 1][j]) && rows[i][j] == "." && dice.pick(6) > 0 { rows[i][j] = "|" } }
    for c in "SE" + (dice.pick(4) == 0 ? "P" : "") { rows[dice.pick(high)][dice.pick(wide)] = c }
    return Level(id: id, realm: .coral, name: "Jumble", mood: .day, dark: false,
                 map: LevelMap([rows.map { String($0) }.joined(separator: "\n")], tall: dice.pick(3) == 0, icy: dice.pick(3) == 0), cards: [])
}

let jumbles = (100..<130).map(jumble)

// MARK: Taking notes

/// Names travel as numbers.
func code(_ name: String) -> Double { Double(name.unicodeScalars.reduce(7) { ($0 * 31 + $1.value) & 0xffffff }) }
func codes<T>(_ make: (UInt8) -> T?) -> [Double] { (0...UInt8.max).lazy.map(make).prefix { $0 != nil }.map { code("\($0!)") } }

let modes = codes(Hero.Mode.init), foeStates = codes(Foe.State.init), foeKinds = Foe.Kind.allCases.map { code("\($0)") }
let shotKinds = codes(Shot.Kind.init), ledgeStates = codes(Ledge.State.init), pavoStates = codes(Pavo.State.init)

struct Notes {
    var values: [Double] = []
    /// Only for people.
    var names: [String]?
    private var topic = ""

    init(named: Bool = false) { names = named ? [] : nil }

    mutating func clear() { values.removeAll(keepingCapacity: true); topic = "" }
    mutating func about(_ what: StaticString, _ i: Int = -1) { if names != nil { topic = "\(what) " + (i < 0 ? "" : "\(i) ") } }
    mutating func add(_ name: StaticString, _ v: Double, _ part: StaticString = "") { values.append(v); names?.append("\(topic)\(name)\(part)") }
    mutating func add(_ name: StaticString, _ v: Int) { add(name, Double(v)) }
    mutating func add(_ name: StaticString, _ v: Bool) { add(name, v ? 1.0 : 0) }
    mutating func add(_ name: StaticString, _ v: Vec) { add(name, v.x, ".x"); add(name, v.y, ".y") }
    mutating func add(_ name: StaticString, _ b: Box) { add(name, b.x0, ".x0"); add(name, b.y0, ".y0"); add(name, b.x1, ".x1"); add(name, b.y1, ".y1") }

    /// Two different sums over the exact bits of all the numbers.
    var mark: [UInt32] {
        var a: UInt32 = 1, b: UInt32 = 2
        func turned(_ v: UInt32, _ by: UInt32) -> UInt32 { v << by | v >> (32 - by) }
        func mix(_ w: UInt32) {
            a = turned(a &+ w &* 0x85ebca77, 13) &* 0x9e3779b1
            b = turned(b ^ w, 11) &* 0xc2b2ae3d &+ 0x27d4eb2f
        }
        for v in values { mix(UInt32(truncatingIfNeeded: v.bitPattern)); mix(UInt32(v.bitPattern >> 32)) }
        return [a, b]
    }

    /// Everything that can change, in the same order as in web/test/rules.ts.
    mutating func take(_ s: Stage, _ turners: [(x: Int, y: Int)]) {
        clear()
        add("tick", s.tick); add("unlocked", s.unlocked); add("flag", s.flag)
        for t in s.taken { add("taken", t) }
        for t in turners { add("whole", s.whole(t.x, t.y)) }

        let h = s.hero
        about("hero")
        add("p", h.p); add("v", h.v); add("facing", h.facing); add("mode", modes[Int(h.mode.rawValue)]); add("grounded", h.grounded)
        add("surface", Int(h.surface.rawValue)); add("lift", h.lift); add("rope", h.rope); add("carry", h.carry); add("grip", h.grip)
        add("airJump", h.airJump); add("coyote", h.coyote); add("buffer", h.buffer); add("rising", h.rising); add("heldJump", h.heldJump)
        add("stun", h.stun); add("shield", h.shield); add("grabPause", h.grabPause); add("timer", h.timer); add("hearts", h.hearts)
        add("air", h.air); add("underwater", h.underwater); add("fainted", h.fainted); add("safe", h.safe)

        about("foes"); add("count", s.foes.count)
        for (i, f) in s.foes.enumerated() {
            about("foe", i)
            add("kind", foeKinds[Foe.Kind.allCases.firstIndex(of: f.kind)!]); add("home", f.home); add("p", f.p); add("v", f.v); add("facing", f.facing)
            add("state", foeStates[Int(f.state.rawValue)]); add("timer", f.timer); add("phase", f.phase); add("hits", f.hits); add("size", f.size)
        }
        about("lifts"); add("count", s.lifts.count)
        for (i, l) in s.lifts.enumerated() {
            about("lift", i)
            add("home", l.home); add("p", l.p); add("moved", l.moved); add("speed", l.speed); add("idle", l.idle)
            switch l.way {
            case .line(let travel, let period): add("line", travel); add("line", period)
            case .wheel(let hub, let phase): add("wheel", hub); add("wheel", phase)
            case .ride(let until): add("ride", until)
            }
        }
        about("ropes"); add("count", s.ropes.count)
        for (i, r) in s.ropes.enumerated() { about("rope", i); add("anchor", r.anchor); add("length", r.length); add("phase", r.phase); add("angle", r.angle); add("turning", r.turning) }
        about("ledges"); add("count", s.ledges.count)
        for (i, l) in s.ledges.enumerated() where l.state != .whole || l.timer != 0 { about("ledge", i); add("i", i); add("state", ledgeStates[Int(l.state.rawValue)]); add("timer", l.timer) }
        about("shots"); add("count", s.shots.count)
        for (i, shot) in s.shots.enumerated() { about("shot", i); add("kind", shotKinds[Int(shot.kind.rawValue)]); add("p", shot.p); add("v", shot.v); add("life", shot.life); add("stuck", shot.stuck) }
        about("boss"); add("there", s.boss != nil)
        if let b = s.boss {
            add("home", b.home); add("p", b.p); add("v", b.v); add("facing", b.facing); add("state", pavoStates[Int(b.state.rawValue)])
            add("timer", b.timer); add("hits", b.hits); add("next", b.next); add("drop", b.drop)
        }
        about("chase"); add("there", s.chase != nil)
        if let c = s.chase { add("from", c.from); add("to", c.to); add("upward", c.upward); add("at", c.at); add("on", c.on); add("over", c.over) }

        about("events"); add("count", s.events.count)
        for (i, e) in s.events.enumerated() {
            about("event", i)
            guard let c = Mirror(reflecting: e).children.first else { add("kind", code("\(e)")); continue }
            add("kind", code(c.label!))
            switch c.value {
            case let p as Vec: add("p", p)
            case let (p, v) as (Vec, Double): add("p", p); add("v", v)
            case let (p, left) as (Vec, Int): add("p", p); add("left", left)
            default: fatalError("an event with something new in it")
            }
        }
        if s.tick % 32 == 0 { takeRest(s) }
    }

    /// What follows from the rest, now and then.
    private mutating func takeRest(_ s: Stage) {
        about("all")
        add("time", s.time); add("coins", s.coins); add("keys", s.count(.key)); add("postcard", s.postcard ?? -1)
        for star in s.stars { add("star", star) }
        add("hero box", s.hero.box); add("playing", s.hero.playing)
        for f in s.foes { add("foe box", f.box); add("harmful", f.harmful); add("stompable", f.stompable) }
        for shot in s.shots { add("shot box", shot.box) }
        for l in s.lifts { add("place", l.place(s.time)) }
        for r in s.ropes { add("point", r.point(2)); add("speed", r.speed(2)); add("period", r.period) }
        if let b = s.boss { add("boss box", b.box); add("harmful", b.harmful); add("anger", b.anger); for p in b.pattern { add("pattern", pavoStates[Int(p.rawValue)]) } }
        if let c = s.chase { add("start", c.start); add("lead", c.lead); add("pace", c.pace) }
    }

    /// What stays as it is while a level is played.
    mutating func take(_ l: Level, _ s: Stage) {
        let m = l.map
        clear()
        add("id", l.id); add("dark", l.dark); add("width", m.width); add("height", m.height); add("tall", m.tall); add("icy", m.icy); add("tiles", m.tiles.count)
        for word in ["\(l.realm)", l.name, "\(l.mood)"] + l.cards { add("word", code(word)) }
        for y in -3..<(m.height + 3) { for x in -2..<(m.width + 2) { add("tile", Int(m.tile(x, y).rawValue)) } }
        for y in 0..<m.height { for x in 0..<m.width { add("ledge", m.ledge(x, y)) } }
        func at(_ x: Int, _ y: Int) -> Vec { Vec(x: Double(x), y: Double(y)) }
        for c in m.ledgeCells { add("ledge", at(c.x, c.y)) }
        for g in m.gates { add("gate", at(g.x, g.y)); add("gate", g.high) }
        for spawn in m.spawns { add("spawn", code("\(spawn.kind)")); add("spawn", at(spawn.x, spawn.y)); add("spawn", spawn.length) }
        for p in m.pickups { add("pickup", code("\(p.kind)")); add("pickup", p.p) }
        for kind in "SEZPFK6O?W" as String { add("first", m.first(kind)?.x ?? -1); add("all", m.all(kind).count) }
        for places in [s.flags, s.bubbles, s.postcards, s.hubs, s.exit.map { [$0] } ?? []] { add("places", places.count); for p in places { add("place", p) } }
        add("keys", s.keys); add("turning", s.turning)
    }
}

/// The small pieces by themselves, also where no level takes them.
func pieces() -> [Double] {
    var v: [Double] = []
    for seed in -20...200 {
        var dice = Dice(seed * 7919)
        for n in 1...20 { v += [dice.roll(), dice.roll(-3, Double(n)), Double(dice.pick(n))] }
    }
    for k in -640...640 { let x = Double(k); v += [wave(x / 64), wave(x / 7), Double(cell(x / 8)), approach(x / 8, 3, 0.7), approach(x / 8, 0, 0.125)] }
    for k in 0..<50 {
        let a = Vec(x: wave(Double(k) / 9), y: Double(k) - 20.3), b = Vec(x: 1.7, y: -0.6), box = Box(center: a.x, bottom: a.y, width: 2, height: 21)
        for r in [a + b, a - b, a * 0.37] { v += [r.x, r.y, r.length] }
        v += [box.x0, box.y0, box.x1, box.y1, box.hits(Box(x0: 0, y0: 0, x1: 1, y1: 1)) ? 1 : 0]
    }
    for bits in 0..<32 as Range<UInt8> { let p = Pad(bits: bits); v += [Double(p.bits), p.direction, Double((p | Pad(left: true, down: true)).bits)] }
    for a in [0.0, -0.0, 1] { for b in [0.0, -0.0, 1] { v += [min(a, b), max(a, b)] } }
    return v
}

// MARK: Rough play

/// Somebody who does not know the way. Every finger does as it likes, for a moment or for a while.
struct Rascal {
    typealias Habit = (does: [(buttons: UInt8, often: Double)], shortest: Double, longest: Double)
    static let none: UInt8 = 0, left: UInt8 = 1, right: UInt8 = 2, up: UInt8 = 4, down: UInt8 = 8, jump: UInt8 = 16
    /// Feet, paws and jumping of people in a hurry, with a twitch, who climb, who dawdle and who dive.
    static let habits: [[Habit]] = [
        [([(right, 0.7), (left, 0.15), (none, 0.15)], 0.15, 1.6), ([(none, 0.85), (up, 0.08), (down, 0.07)], 0.1, 0.8), ([(jump, 0.5), (none, 0.5)], 0.04, 0.6)],
        [([(right, 0.4), (left, 0.4), (none, 0.2)], 0.03, 0.35), ([(none, 0.6), (up, 0.2), (down, 0.2)], 0.05, 0.4), ([(jump, 0.4), (none, 0.6)], 0.03, 0.25)],
        [([(none, 0.4), (right, 0.35), (left, 0.25)], 0.1, 0.7), ([(up, 0.5), (down, 0.25), (none, 0.25)], 0.2, 1.5), ([(jump, 0.2), (none, 0.8)], 0.06, 0.8)],
        [([(none, 0.6), (right, 0.25), (left, 0.15)], 0.3, 2.5), ([(none, 0.8), (down, 0.2)], 0.2, 1.2), ([(jump, 0.15), (none, 0.85)], 0.05, 1.5)],
        [([(none, 0.7), (right, 0.15), (left, 0.15)], 0.2, 1.5), ([(down, 1)], 1, 1), ([(none, 1)], 1, 1)],
    ]

    static func play(_ habits: [Habit], _ steps: Int, _ dice: inout Dice) -> [UInt8] {
        var pads = [UInt8](repeating: 0, count: steps)
        for habit in habits {
            var i = 0
            while i < steps {
                var luck = dice.roll()
                let buttons = habit.does.first { luck -= $0.often; return luck < 0 }?.buttons ?? 0
                // Short more often than long.
                let r = dice.roll(), hold = habit.shortest + (habit.longest - habit.shortest) * r * r
                for _ in 0..<max(1, Int(hold / dt)) where i < steps { pads[i] |= buttons; i += 1 }
            }
        }
        return pads
    }

    /// Follows the bot, but hesitates or hurries now and then.
    static func follow(_ run: ArraySlice<UInt8>, _ steps: Int, _ dice: inout Dice) -> [UInt8] {
        var pads: [UInt8] = [], i = run.startIndex
        while pads.count < steps {
            for _ in 0..<(20 + dice.pick(100)) { pads.append(i < run.endIndex ? run[i] : 0); i += 1 }
            let slip = dice.pick(25) - 12
            if slip > 0 { i += slip } else { pads += Array(repeating: pads.last!, count: -slip) }
        }
        return Array(pads[..<steps])
    }
}

/// Some buttons, pressed from a certain step of the bot's run on.
struct Part { var start: Int; var pads: [UInt8] }

func parts(_ l: Level, _ run: [UInt8]) -> [Part] {
    var dice = Dice(l.id + 1931)
    // The way through, and a little more once he has arrived.
    var parts = [Part(start: 0, pads: run + Rascal.play(Rascal.habits[1], 360, &dice))]
    let tries = 30, seconds = { (s: Double) in Int(s / dt) }
    for k in 0..<tries {
        let start = run.count * k / tries + dice.pick(max(1, run.count / tries)), mood = k % 5
        parts.append(Part(start: start, pads: mood == 4 ? Rascal.follow(run[start...], seconds(10), &dice) : Rascal.play(Rascal.habits[mood], seconds(10), &dice)))
    }
    // Long enough to lose every heart, or all the air.
    for k in 0..<4 { parts.append(Part(start: dice.pick(max(1, run.count)), pads: Rascal.play(Rascal.habits[[0, 1, 3, 4][k]], seconds(60), &dice))) }
    return parts
}

// MARK: Reading and writing

/// The recorded buttons of a level, one entry per step.
func recorded(_ path: String) throws -> [UInt8] {
    let hex = Array(try String(contentsOfFile: path, encoding: .utf8).utf8), v = { (i: Int) in UInt8(String(decoding: hex[i..<(i + 2)], as: UTF8.self), radix: 16)! }
    return stride(from: 0, to: hex.count - 3, by: 4).flatMap { Array(repeating: v($0), count: Int(v($0 + 2))) }
}

func turners(_ m: LevelMap) -> [(x: Int, y: Int)] { m.tiles.indices.filter { [.beatA, .beatB].contains(m.tiles[$0]) }.map { ($0 % m.width, $0 / m.width) } }

/// A mark of the level, the number of parts, and for each: where it starts, how long it is, the buttons, and the marks
/// from before the first step to after the last.
func trace(_ l: Level, _ run: [UInt8]) -> Data {
    var out = Data(), notes = Notes()
    func write(_ v: [UInt32]) { v.withUnsafeBytes { out.append(contentsOf: $0) } }
    let parts = parts(l, run), turners = turners(l.map)
    var stage = Stage(l.map), at: [Int: Stage] = [0: stage]
    notes.take(l, stage)
    write(notes.mark + [UInt32(parts.count)])
    let starts = Set(parts.map(\.start))
    for (i, bits) in run.enumerated() {
        stage.step(Pad(bits: bits))
        if starts.contains(i + 1) { at[i + 1] = stage }
    }
    for part in parts {
        write([UInt32(part.start), UInt32(part.pads.count)])
        out.append(contentsOf: part.pads)
        stage = at[part.start]!
        notes.take(stage, turners)
        var marks = notes.mark
        for bits in part.pads {
            stage.step(Pad(bits: bits))
            notes.take(stage, turners)
            marks += notes.mark
        }
        write(marks)
    }
    return out
}

/// Plays a part of a trace up to a step.
func state(_ path: String, _ part: Int, _ step: Int) throws -> Notes {
    let id = Int(URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent), file = try Data(contentsOf: URL(fileURLWithPath: path))
    let l = (Atlas.levels + jumbles).first { $0.id == id }!
    var stage = Stage(l.map), notes = Notes(named: true), run: Data.SubSequence = file[0..<0]
    if part < 0 { notes.take(l, stage); return notes }
    func number(_ i: Int) -> Int { Int(file[i]) | Int(file[i + 1]) << 8 | Int(file[i + 2]) << 16 | Int(file[i + 3]) << 24 }
    var i = 12
    for p in 0...part {
        let start = number(i), count = number(i + 4), pads = file[(i + 8)..<(i + 8 + count)]
        if p == 0 { run = pads }
        if p == part { for bits in run.prefix(start) + pads.prefix(step) { stage.step(Pad(bits: bits)) } }
        i += 8 + count + (count + 1) * 8
    }
    notes.take(stage, turners(l.map))
    return notes
}

func write(_ levels: [Level], _ path: String) throws {
    let coder = JSONEncoder()
    coder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    let lines = try levels.map { String(decoding: try coder.encode(Sheet($0)), as: UTF8.self) }
    try "[\n\(lines.joined(separator: ",\n"))\n]\n".write(toFile: path, atomically: true, encoding: .utf8)
}

let words = CommandLine.arguments
switch words.dropFirst().first {
case "levels": try write(Atlas.levels, words[2])
case "trace":
    let runs = words[2], folder = words[3]
    try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
    try pieces().withUnsafeBytes { try Data($0).write(to: URL(fileURLWithPath: "\(folder)/pieces.trace")) }
    try write(jumbles, "\(folder)/jumbles.json")
    for l in Atlas.levels { try trace(l, recorded("\(runs)/\(l.id).run")).write(to: URL(fileURLWithPath: "\(folder)/\(l.id).trace")) }
    for l in jumbles { try trace(l, []).write(to: URL(fileURLWithPath: "\(folder)/\(l.id).trace")) }
case "state":
    let notes = try state(words[2], Int(words[3])!, Int(words[4])!)
    for (name, v) in zip(notes.names!, notes.values) { print(name, String(v.bitPattern, radix: 16), separator: "\t") }
default: print("see the top of Tools/WebRules/main.swift")
}
