/// A level drawn in characters. Rows run top to bottom, one character per tile:
///
///     .  air (a space works too)      ~  water            S  start
///     #  ground                       L  lava             E  balloon, ends the level
///     T  timber: ships, stalls, forts
///     =  ice, slippery                ^  spikes           Z  golden ray, ends the level
///     -  plank, jump up through it    V  hanging spikes   F  flag, where Tom comes back
///     H  ladder                       w  updraft          ?  postcard with a hint
///     c  crumbling ledge              M  spring           o  coin    *  star    +  heart
///     %  false wall, hides a secret   R  swinging rope, with | below for its length
///     O  bubbles, fresh air           P  the emperor
///     1 2  lift going 4 or 7 right    3 4  lift going 4 or 7 up
///     5  carriage, sets off to the right when Tom steps on, as far as the way is clear
///     6  big wheel with four seats    A B  blocks that take turns
///     K  key                          D  gate, opens once every key in the level is found
///     W  from here on something comes after Tom: from the left, or from below in a tall level. A second W ends it
///     a…z  creatures, see Foe.Kind
///
/// A row ending in > repeats its last tile to the right edge of the screen. The row ending in < is the one that lines
/// up with the neighbouring screens. Above and below a screen, the ground, water or lava at its edge goes on.
enum Tile: UInt8 {
    case air, ground, ice, plank, ladder, water, lava, spikes, fangs, wind, crumble, spring, veil, gate, beatA, beatB, timber

    init?(_ c: Character) {
        switch c {
        case ".", " ", "|": self = .air
        case "#": self = .ground
        case "=": self = .ice
        case "-": self = .plank
        case "H": self = .ladder
        case "~": self = .water
        case "L": self = .lava
        case "^": self = .spikes
        case "V": self = .fangs
        case "w": self = .wind
        case "c": self = .crumble
        case "M": self = .spring
        case "%": self = .veil
        case "D": self = .gate
        case "T": self = .timber
        case "A": self = .beatA
        case "B": self = .beatB
        default: return nil
        }
    }
}

struct Spawn {
    var kind: Character
    var x: Int, y: Int
    /// Rope length in tiles, otherwise 0.
    var length = 0
}

/// Something Tom can collect.
struct Pickup {
    enum Kind: Character { case coin = "o", star = "*", heart = "+", key = "K" }
    var kind: Kind
    var p: Vec
}

final class LevelMap: Sendable {
    let width: Int, height: Int
    /// Made for climbing rather than running.
    let tall: Bool
    /// Row by row from the bottom.
    let tiles: [Tile]
    let spawns: [Spawn]
    let pickups: [Pickup]
    /// Crumbling ledges here are thin ice, so they are slippery too.
    let icy: Bool
    private let ledges: [Int32]
    let ledgeCells: [(x: Int, y: Int)]
    /// Gates, by their lowest tile.
    let gates: [(x: Int, y: Int, high: Int)]

    /// Screens are placed side by side, or on top of each other (the last one lowest) when `tall`. `beyond` is how far
    /// the land goes on after the last screen, so that the way out is not at the edge of the picture.
    init(_ screens: [String], tall: Bool = false, icy: Bool = false, beyond: Int = 0) {
        let parts = screens.map(Screen.init)
        var grid: [[Character]] = []
        if tall {
            grid = parts.flatMap(\.rows)
            let wide = grid.map(\.count).max() ?? 0
            grid = grid.map { $0 + Array(repeating: ".", count: wide - $0.count) }
        } else {
            let above = parts.map(\.line).max() ?? 0, below = parts.map { $0.rows.count - $0.line }.max() ?? 0
            for row in -above..<below {
                let line = parts.flatMap { $0.row(row) }, last = line.last ?? "."
                grid.append(line + Array(repeating: "#=~L".contains(last) ? last : ".", count: beyond))
            }
        }
        let height = grid.count, width = grid[0].count
        let at = { (x: Int, y: Int) in grid[height - 1 - y][x] }
        var tiles = [Tile](repeating: .air, count: width * height)
        var spawns: [Spawn] = []
        for y in 0..<height {
            for x in 0..<width {
                let c = at(x, y)
                if let tile = Tile(c) { tiles[y * width + x] = tile; continue }
                // A creature or coin stands in whatever fills the row on both sides of it.
                var sides: [Tile] = []
                for step in [-1, 1] {
                    var i = x + step
                    while i >= 0, i < width, Tile(at(i, y)) == nil { i += step }
                    if i >= 0, i < width, let t = Tile(at(i, y)) { sides.append(t) }
                }
                for fill in [Tile.water, .wind, .veil, .lava] where sides.contains(fill) && !sides.contains(.air) {
                    tiles[y * width + x] = fill
                }
                var spawn = Spawn(kind: c, x: x, y: y)
                if c == "R" { while y - spawn.length - 1 >= 0, at(x, y - spawn.length - 1) == "|" { spawn.length += 1 } }
                spawns.append(spawn)
            }
        }
        var ledges = [Int32](repeating: -1, count: tiles.count)
        var ledgeCells: [(x: Int, y: Int)] = []
        for i in tiles.indices where tiles[i] == .crumble {
            ledges[i] = Int32(ledgeCells.count)
            ledgeCells.append((i % width, i / width))
        }
        var gates: [(x: Int, y: Int, high: Int)] = []
        for x in 0..<width { for y in 0..<height where tiles[y * width + x] == .gate {
            if let last = gates.last, last.x == x, last.y + last.high == y { gates[gates.count - 1].high += 1 } else { gates.append((x, y, 1)) }
        } }
        self.gates = gates
        self.width = width
        self.height = height
        self.tall = tall
        self.icy = icy
        self.tiles = tiles
        self.ledges = ledges
        self.ledgeCells = ledgeCells
        self.spawns = spawns.sorted { ($0.x, $0.y) < ($1.x, $1.y) }
        pickups = self.spawns.compactMap { spawn in
            Pickup.Kind(rawValue: spawn.kind).map { Pickup(kind: $0, p: Vec(x: Double(spawn.x) + 0.5, y: Double(spawn.y) + 0.5)) }
        }
    }

    /// Which crumbling ledge fills a tile.
    @inline(__always) func ledge(_ x: Int, _ y: Int) -> Int { Int(ledges[y * width + x]) }

    /// The sides of a level are walls; above and below it there is only air.
    @inline(__always) func tile(_ x: Int, _ y: Int) -> Tile {
        if x < 0 || x >= width { return .ground }
        if y < 0 { return tiles[x] == .water ? .ground : .air }     // the sea has a bed
        if y >= height { return .air }
        return tiles[y * width + x]
    }

    func first(_ kind: Character) -> Spawn? { spawns.first { $0.kind == kind } }
    func all(_ kind: Character) -> [Spawn] { spawns.filter { $0.kind == kind } }
}

/// One screen of a drawn level, squared off.
private struct Screen {
    var rows: [[Character]]
    var line = 0

    init(_ drawing: String) {
        rows = drawing.split(separator: "\n", omittingEmptySubsequences: false).map(Array.init)
        for i in rows.indices where rows[i].last == "<" { rows[i].removeLast(); line = i }
        let wide = rows.map { $0.last == ">" ? $0.count - 1 : $0.count }.max() ?? 0
        for i in rows.indices {
            var fill: Character = "."
            if rows[i].last == ">" { rows[i].removeLast(); fill = rows[i].last ?? "." }
            rows[i] += Array(repeating: fill, count: wide - rows[i].count)
        }
    }

    /// A row counted from the one marked <, which is 0. Beyond the drawing only its bulk continues.
    func row(_ i: Int) -> [Character] {
        let at = line + i
        if rows.indices.contains(at) { return rows[at] }
        var last: Character = "."
        return rows[at < 0 ? 0 : rows.count - 1].map { c in
            if Tile(c) != nil { last = "#=~L".contains(c) && (at > 0 || c == "#") ? c : "." }
            return last
        }
    }
}
