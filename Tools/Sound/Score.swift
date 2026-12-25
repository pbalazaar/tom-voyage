import Foundation

/// The notes of a printed score, read from a MIDI file.
struct Score {
    struct Note { var at: Double, long: Double, pitch: Int, strength: Double, staff: Int }     // in quarter notes; strength 0 … 1
    var notes: [Note] = [], staves: [String] = []
    var tempo: [(Double, Double)] = []      // from this quarter on, so many quarters a minute
    var meter: [(Double, Int, Int)] = []
    var length: Double { notes.map { $0.at + $0.long }.max() ?? 0 }

    init(_ path: String) {
        let d = [UInt8](try! Data(contentsOf: URL(fileURLWithPath: path)))
        func number(_ at: Int, _ n: Int) -> Int { (0..<n).reduce(0) { $0 << 8 | Int(d[at + $1]) } }
        precondition(d.starts(with: Array("MThd".utf8)), "not a score: \(path)")
        let tracks = number(10, 2), division = Double(number(12, 2))
        var p = 8 + number(4, 4)
        for _ in 0..<tracks {
            let end = p + 8 + number(p + 4, 4)
            p += 8
            var tick = 0, status = 0, open: [Int: [(Int, Int)]] = [:], name = ""
            let staff = staves.count, before = notes.count
            func variable() -> Int { var v = 0; while true { let b = Int(d[p]); p += 1; v = v << 7 | b & 127; if b < 128 { return v } } }
            while p < end {
                tick += variable()
                if d[p] >= 128 { status = Int(d[p]); p += 1 }
                switch status {
                case 0xff:
                    let kind = d[p], n = { p += 1; return variable() }(), at = Double(tick) / division
                    if kind == 3 { name = String(decoding: d[p..<p + n], as: UTF8.self) }
                    if kind == 0x51 { tempo.append((at, 60_000_000 / Double(number(p, 3)))) }
                    if kind == 0x58 { meter.append((at, Int(d[p]), 1 << Int(d[p + 1]))) }
                    p += n
                case 0xf0, 0xf7: let n = variable(); p += n
                default:
                    let a = Int(d[p]), channel = status & 15
                    switch status >> 4 {
                    case 8, 9:
                        let v = Int(d[p + 1]), key = channel << 8 | a
                        if status >> 4 == 9 && v > 0 { open[key, default: []].append((tick, v)) }
                        else if var list = open[key], !list.isEmpty {
                            let (t, s) = list.removeFirst()
                            open[key] = list
                            notes.append(Note(at: Double(t) / division, long: Double(tick - t) / division, pitch: a, strength: Double(s) / 127, staff: staff))
                        }
                        p += 2
                    case 12, 13: p += 1
                    default: p += 2
                    }
                }
            }
            p = end
            if notes.count > before { staves.append(name) }
        }
        notes.sort { ($0.at, $0.pitch) < ($1.at, $1.pitch) }
    }
}
