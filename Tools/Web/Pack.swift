import CoreGraphics
import Foundation
import ImageIO

/// A picture without its empty margins, and where it lies in the full one. In pixels, from the top left.
struct Cut {
    var image: CGImage, x: Int, y: Int, width: Int, height: Int

    init(_ whole: CGImage, trimmed: Bool = true) {
        (image, x, y, width, height) = (whole, 0, 0, whole.width, whole.height)
        guard trimmed else { return }
        let data = whole.dataProvider!.data! as Data, row = whole.bytesPerRow
        var x0 = width, x1 = -1, y0 = height, y1 = -1
        data.withUnsafeBytes { p in
            for y in 0..<height {
                let line = UnsafeRawBufferPointer(rebasing: p[(y * row)..<(y * row + width * 4)]).bindMemory(to: UInt32.self)
                for x in 0..<width where line[x] != 0 { x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) }
            }
        }
        if x1 < 0 { (x0, x1, y0, y1) = (0, 0, 0, 0) }
        guard x1 - x0 + 1 < width || y1 - y0 + 1 < height else { return }
        (x, y) = (x0, y0)
        image = whole.cropping(to: CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1))!
    }
}

/// The same picture with fewer in-between shades. A picture is made of a few flat colours, but more than half of its data are the
/// countless mixtures along the edges. The ones that are nearly the same become the same, which nobody can see.
func plainer(_ image: CGImage) -> CGImage {
    let w = image.width, h = image.height, near = 12
    let g = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
    g.interpolationQuality = .none
    g.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    let px = UnsafeMutableBufferPointer(start: g.data!.assumingMemoryBound(to: UInt32.self), count: w * h)
    var count: [UInt32: Int] = [:], i = 0
    while i < px.count { let from = i, c = px[i]; while i < px.count, px[i] == c { i += 1 }; count[c, default: 0] += i - from }
    let common = count.filter { $0.value > px.count / 20000 }.sorted { ($0.value, $0.key) > ($1.value, $1.key) }.prefix(200).map(\.key), known = Set(common)
    func part(_ c: UInt32, _ k: UInt32) -> Int { Int(c >> k & 255) }
    func far(_ a: UInt32, _ b: UInt32) -> Int { max(abs(part(a, 0) - part(b, 0)), abs(part(a, 8) - part(b, 8)), abs(part(a, 16) - part(b, 16)), abs(part(a, 24) - part(b, 24))) }
    var instead: [UInt32: UInt32] = [:]
    for c in count.keys where !known.contains(c) {
        if let best = common.min(by: { far($0, c) < far($1, c) }), far(best, c) <= near { instead[c] = best; continue }
        // Too far from all of them: rounded, and never more colour than there is paint.
        let a = min(255, (part(c, 24) + near / 2) / near * near)
        instead[c] = [0, 8, 16].reduce(UInt32(a) << 24) { $0 | UInt32(min(a, (part(c, $1) + near / 2) / near * near)) << $1 }
    }
    for i in px.indices { if let other = instead[px[i]] { px[i] = other } }
    return g.makeImage()!
}

/// One file for the web: a list of what is inside, and then the sheets of pictures one after the other.
final class Pack {
    private struct Sheet { var image: CGImage, tiled: Bool }
    private var sheets: [Sheet] = []
    private var small: [(key: String, cut: Cut)] = []
    /// Sheet, place on it, and place in the full picture.
    private var pictures: [String: [Int]] = [:]
    var data: [String: Any] = [:]

    private static let side = 2048, gap = 2

    /// Pictures that are laid side by side need a sheet of their own, and so do large ones.
    func add(_ key: String, _ image: CGImage, tiled: Bool = false, alone: Bool = false) {
        let cut = Cut(image, trimmed: !tiled)
        guard !tiled, !alone, cut.image.width <= 700, cut.image.height <= 700 else {
            sheets.append(Sheet(image: cut.image, tiled: tiled))
            pictures[key] = [sheets.count - 1, 0, 0, cut.image.width, cut.image.height, cut.x, cut.y, cut.width, cut.height]
            return
        }
        small.append((key, cut))
    }

    /// A sheet that is found by its number instead of a name.
    func add(_ image: CGImage) -> Int { sheets.append(Sheet(image: image, tiled: false)); return sheets.count - 1 }

    /// Lays the small ones out in rows, the tallest first.
    private func layOut() {
        let side = Pack.side, gap = Pack.gap
        var page: [(Cut, Int, Int)] = [], x = gap, y = gap, high = 0, number = sheets.count
        func finish() {
            guard !page.isEmpty else { return }
            let wide = page.map { $0.1 + $0.0.image.width }.max()! + gap, tall = y + high + gap
            let g = CGContext(data: nil, width: wide, height: tall, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                              bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
            g.interpolationQuality = .none
            for (c, x, y) in page { g.draw(c.image, in: CGRect(x: x, y: tall - y - c.image.height, width: c.image.width, height: c.image.height)) }
            sheets.append(Sheet(image: g.makeImage()!, tiled: false))
            (page, x, y, high) = ([], gap, gap, 0)
            number = sheets.count
        }
        for (key, cut) in small.sorted(by: { ($0.cut.image.height, $0.key) > ($1.cut.image.height, $1.key) }) {
            let w = cut.image.width, h = cut.image.height
            if x + w + gap > side { x = gap; y += high + gap; high = 0 }
            if y + h + gap > side { finish() }
            page.append((cut, x, y))
            pictures[key] = [number, x, y, w, h, cut.x, cut.y, cut.width, cut.height]
            x += w + gap
            high = max(high, h)
        }
        finish()
        small = []
    }

    /// Returns the size of the file.
    @discardableResult
    func write(_ path: String) -> Int {
        layOut()
        var parts = [Data](repeating: Data(), count: sheets.count)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: sheets.count) { i in
            let d = webp(sheets[i].image)
            lock.withLock { parts[i] = d }
        }
        var at = 0
        let list = zip(sheets, parts).map { s, d in
            defer { at += d.count }
            return [at, d.count, s.image.width, s.image.height, s.tiled ? 1 : 0]
        }
        var head = data
        head["sheets"] = list
        head["pictures"] = pictures
        let text = try! JSONSerialization.data(withJSONObject: head, options: [.sortedKeys, .withoutEscapingSlashes])
        var out = Data()
        withUnsafeBytes(of: UInt32(text.count).littleEndian) { out.append(contentsOf: $0) }
        out.append(text)
        parts.forEach { out.append($0) }
        try! out.write(to: URL(fileURLWithPath: path))
        return out.count
    }
}

private let bench = DispatchSemaphore(value: 8)
private let shelf = NSTemporaryDirectory() + "tom-voyage-web-\(getpid())"

/// Without any loss: flat colours and speckles are smaller that way than as a photograph.
func webp(_ image: CGImage) -> Data {
    bench.wait()
    defer { bench.signal() }
    try? FileManager.default.createDirectory(atPath: shelf, withIntermediateDirectories: true)
    let name = "\(shelf)/\(UUID().uuidString)", from = URL(fileURLWithPath: name + ".png"), to = URL(fileURLWithPath: name + ".webp")
    let png = CGImageDestinationCreateWithURL(from as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(png, image, nil)
    CGImageDestinationFinalize(png)
    let p = Process()
    p.executableURL = URL(fileURLWithPath: ["/opt/homebrew/bin/cwebp", "/usr/local/bin/cwebp"].first { FileManager.default.isExecutableFile(atPath: $0) }!)
    p.arguments = ["-quiet", "-lossless", "-m", "5", "-q", "75", from.path, "-o", to.path]
    try! p.run()
    p.waitUntilExit()
    let d = try! Data(contentsOf: to)
    try? FileManager.default.removeItem(at: from)
    try? FileManager.default.removeItem(at: to)
    return d
}
