// Makes the game's sounds from recordings of real instruments and things. See Tools/sound.sh.
//
//     sound <folder> effects [names]     writes every take of the effects as a wave file
//     sound <folder> tunes [names]       writes the tunes
import Foundation

let folder = CommandLine.arguments[1], words = Array(CommandLine.arguments[2...])

func wave(_ m: Mix, _ path: String) {
    var d = Data()
    func put<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
    let n = m.l.count
    d.append(contentsOf: "RIFF".utf8); put(UInt32(36 + n * 4)); d.append(contentsOf: "WAVEfmt ".utf8); put(UInt32(16)); put(UInt16(1)); put(UInt16(2))
    put(UInt32(rate)); put(UInt32(rate * 4)); put(UInt16(4)); put(UInt16(16)); d.append(contentsOf: "data".utf8); put(UInt32(n * 4))
    // A trace of noise hides the steps of 16 bits.
    var dice = Dice(1)
    for i in 0..<n { for v in [m.l[i], m.r[i]] { put(Int16(max(-32768, min(32767, (Double(v) * 32767 + dice.even() - dice.even()).rounded())))) } }
    try! d.write(to: URL(fileURLWithPath: path))
}

try! FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
if words.first == "effects" {
    let drummer = Drummer(), only = words.dropFirst()
    let jobs = drummer.cues.filter { only.isEmpty || only.contains($0.name) }.flatMap { c in c.takes.indices.map { (c, $0) } }
    // The instruments are set up one after another, the takes recorded side by side.
    var lines = [String](repeating: "", count: jobs.count)
    for (i, (c, k)) in jobs.enumerated() {
        let m = drummer.record(c, k)
        wave(m, "\(folder)/\(c.name)-\(k + 1).wav")
        lines[i] = String(format: "%@ %.2f s, loudest %.1f, peak %.1f", "\(c.name)-\(k + 1)", m.seconds, m.loudest(), 20 * log10(m.peak))
    }
    print(lines.joined(separator: "\n"))
}
if words.first == "tunes" {
    let band = Band(), only = words.dropFirst()
    for t in Library().tunes where only.isEmpty || only.contains(t.name) {
        let m = band.record(t)
        // A quarter of a second more at both ends, so that the seam of the loop lies in the middle of music.
        let edge = Int(rate / 4)
        var file = Mix(0)
        file.l = m.l.suffix(edge) + m.l + m.l.prefix(edge); file.r = m.r.suffix(edge) + m.r + m.r.prefix(edge)
        wave(file, "\(folder)/tune-\(t.name).wav")
        print(String(format: "%@ %.1f s, %.1f LUFS, peak %.1f, loudest %.1f", t.name, m.seconds, m.overall(), 20 * log10(m.peak), m.loudest(0.4)))
    }
}
if words.first == "pack" {
    // All effects in one file: the length of the list, the list, then one take after another.
    func files(_ part: String, _ kind: String) -> [String] { (try! FileManager.default.contentsOfDirectory(atPath: "\(folder)/\(part)")).filter { $0.hasSuffix(kind) }.sorted { $0.compare($1, options: .numeric) == .orderedAscending } }
    var places: [String: [[Int]]] = [:], long: [String: Double] = [:], body = Data()
    for f in files("mp3", ".mp3") {
        let d = try! Data(contentsOf: URL(fileURLWithPath: "\(folder)/mp3/\(f)"))
        places[String(f[..<f.lastIndex(of: "-")!]), default: []].append([body.count, d.count])
        body.append(d)
    }
    for f in files("tunes", ".wav") {
        let bytes = try! FileManager.default.attributesOfItem(atPath: "\(folder)/tunes/\(f)")[.size] as! Int
        long[String(f.dropFirst(5).dropLast(4))] = Double((bytes - 44) / 4 - 2 * Int(rate / 4)) / rate
    }
    let head = try! JSONSerialization.data(withJSONObject: ["effects": places, "tunes": long] as [String: Any], options: [.sortedKeys])
    var out = Data()
    withUnsafeBytes(of: UInt32(head.count).littleEndian) { out.append(contentsOf: $0) }
    out.append(head); out.append(body)
    try! out.write(to: URL(fileURLWithPath: words[1]))
    print("\(places.count) effects with \(places.values.reduce(0) { $0 + $1.count }) takes, \(long.count) tunes")
} else {
    // What was needed from the shelf.
    let used = Shelf.shared.used.sorted().joined(separator: "\n") + "\n"
    try! used.write(toFile: "\(folder)/used.txt", atomically: true, encoding: .utf8)
}
