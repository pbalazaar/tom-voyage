import CoreGraphics
import Foundation

/// A flat poster colour.
struct Ink: Equatable {
    var r, g, b: Double
    var a = 1.0

    init(_ hex: UInt32, _ alpha: Double = 1) {
        r = Double(hex >> 16 & 255) / 255
        g = Double(hex >> 8 & 255) / 255
        b = Double(hex & 255) / 255
        a = alpha
    }

    func mixed(_ o: Ink, _ t: Double) -> Ink {
        var c = self
        c.r += (o.r - r) * t; c.g += (o.g - g) * t; c.b += (o.b - b) * t; c.a += (o.a - a) * t
        return c
    }

    func faded(_ alpha: Double) -> Ink { var c = self; c.a = alpha; return c }
    var cg: CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }
}

/// Shadow and light of one material. The whole game is painted in pairs like this.
struct Tone: Equatable {
    var dark: Ink, light: Ink
    init(_ dark: UInt32, _ light: UInt32) { self.dark = Ink(dark); self.light = Ink(light) }
    init(dark: Ink, light: Ink) { self.dark = dark; self.light = light }
    func mixed(_ o: Tone, _ t: Double) -> Tone { Tone(dark: dark.mixed(o.dark, t), light: light.mixed(o.light, t)) }
    func mixed(_ o: Ink, _ t: Double) -> Tone { Tone(dark: dark.mixed(o, t), light: light.mixed(o, t)) }
}

/// The speckle that turns flat colours into a lithograph: evenly scattered thresholds from 0 to 255.
enum Grain {
    static let side = 256

    static let thresholds: [UInt8] = {
        var dice = Dice(1931)
        let n = side
        var v = (0..<n * n).map { _ in Float(dice.roll()) }
        // Take away what neighbours have in common and rank again, a few times. Clumps and holes even out.
        let kernel: [Float] = [0.06, 0.24, 0.4, 0.24, 0.06]
        for _ in 0..<5 {
            var across = v, soft = v
            for y in 0..<n { for x in 0..<n {
                var s: Float = 0
                for k in -2...2 { s += kernel[k + 2] * v[y * n + (x + k) & (n - 1)] }
                across[y * n + x] = s
            } }
            for y in 0..<n { for x in 0..<n {
                var s: Float = 0
                for k in -2...2 { s += kernel[k + 2] * across[((y + k) & (n - 1)) * n + x] }
                soft[y * n + x] = s
            } }
            for i in v.indices { v[i] -= soft[i] }
            let order = v.indices.sorted { v[$0] < v[$1] }
            for (rank, i) in order.enumerated() { v[i] = Float(rank) / Float(n * n) }
        }
        return v.map { UInt8(min(255, $0 * 256)) }
    }()
}

/// Memory for pictures. Large pieces come straight from the system and go back to it at once; freed the ordinary way they
/// would stay with the game, and pictures are so large that this doubled what the whole game takes.
enum Pages {
    private static let large = 65536

    static func take(_ n: Int) -> UnsafeMutableRawPointer {
        guard n >= large else { return calloc(n, 1)! }
        let p = mmap(nil, n, PROT_READ | PROT_WRITE, MAP_ANON | MAP_PRIVATE, -1, 0)
        precondition(p != MAP_FAILED, "no memory left for a picture")
        return p!
    }

    static func give(_ p: UnsafeMutableRawPointer, _ n: Int) { if n >= large { munmap(p, n) } else { free(p) } }
}

/// A sheet to paint on. Coordinates are game units with y pointing up. Paths are transformed before painting, never
/// the sheet, so the grain always stays level.
final class Canvas {
    let g: CGContext
    let scale: Double
    let width: Double, height: Double
    private let origin: CGPoint
    /// Where this sheet lies within a larger picture, in pixels, so the grain runs on across the seams.
    private let grainAt: (x: Int, y: Int)
    private let speck: Int

    /// The pixels in a speck. The grain begins again after `Grain.side` specks.
    static func speck(_ scale: Double) -> Int { max(1, Int((scale * 0.85).rounded())) }

    /// `origin` is where 0, 0 lies on the sheet.
    init(_ width: Double, _ height: Double, scale: Double, origin: CGPoint = .zero, world: CGPoint = .zero, speck: Int? = nil) {
        self.scale = scale
        self.width = width
        self.height = height
        self.origin = origin
        self.speck = speck ?? Canvas.speck(scale)
        grainAt = (Int((world.x * scale).rounded()), Int((world.y * scale).rounded()))
        let info = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        let across = max(1, Int((width * scale).rounded(.up))), down = max(1, Int((height * scale).rounded(.up))), row = (across * 4 + 63) & ~63
        g = CGContext(data: Pages.take(row * down), width: across, height: down, bitsPerComponent: 8, bytesPerRow: row, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: info, releaseCallback: { n, p in Pages.give(p!, Int(bitPattern: n)) }, releaseInfo: UnsafeMutableRawPointer(bitPattern: row * down))!
        g.scaleBy(x: scale, y: scale)
        g.translateBy(x: origin.x, y: origin.y)
        g.setLineCap(.round)
        g.setLineJoin(.round)
    }

    /// The finished picture. It shares the memory of the sheet, so nothing may be painted any more once it is taken.
    var image: CGImage {
        let sheet = CGDataProvider(dataInfo: Unmanaged.passRetained(g).toOpaque(), data: g.data!, size: g.bytesPerRow * g.height) { g, _, _ in Unmanaged<CGContext>.fromOpaque(g!).release() }!
        return CGImage(width: g.width, height: g.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: g.bytesPerRow, space: g.colorSpace!, bitmapInfo: g.bitmapInfo,
                       provider: sheet, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
    }
    var bounds: CGRect { CGRect(x: -origin.x, y: -origin.y, width: width, height: height) }

    func fill(_ p: CGPath, _ c: Ink) {
        g.addPath(p)
        g.setFillColor(c.cg)
        g.fillPath()
    }

    func fill(_ r: CGRect, _ c: Ink) {
        g.setFillColor(c.cg)
        g.fill(r)
    }

    func line(_ p: CGPath, _ c: Ink, _ width: Double) {
        g.addPath(p)
        g.setStrokeColor(c.cg)
        g.setLineWidth(width)
        g.strokePath()
    }

    /// Paints only inside a path.
    func inside(_ p: CGPath, _ paint: () -> Void) {
        g.saveGState()
        g.addPath(p)
        g.clip()
        paint()
        g.restoreGState()
    }

    /// Speckles a path. `density` runs from 0, nothing, to 1, solid, and may change from place to place.
    func speckle(_ p: CGPath, _ c: Ink, _ density: (Double, Double) -> Double) {
        let area = p.boundingBoxOfPath.intersection(bounds)
        guard !area.isNull, area.width > 0, area.height > 0 else { return }
        let x0 = Int(((area.minX + origin.x) * scale).rounded(.down)), x1 = Int(((area.maxX + origin.x) * scale).rounded(.up))
        let y0 = Int(((area.minY + origin.y) * scale).rounded(.down)), y1 = Int(((area.maxY + origin.y) * scale).rounded(.up))
        let w = x1 - x0, h = y1 - y0, block = 4 * speck
        let mask = Pages.take(w * h), out = mask.assumingMemoryBound(to: UInt8.self)
        Grain.thresholds.withUnsafeBufferPointer { grain in
            let n = Grain.side - 1
            for by in stride(from: 0, to: h, by: block) {
                for bx in stride(from: 0, to: w, by: block) {
                    let x = (Double(x0 + bx) + Double(block) / 2) / scale - origin.x
                    let y = (Double(y0 + by) + Double(block) / 2) / scale - origin.y
                    let level = Int(min(max(density(x, y), 0), 1) * 256)
                    for j in by..<min(by + block, h) {
                        let row = (h - 1 - j) * w     // the first row of an image is its top
                        let gy = ((y0 + j + grainAt.y) / speck & n) * Grain.side
                        for i in bx..<min(bx + block, w) {
                            out[row + i] = Int(grain[gy + ((x0 + i + grainAt.x) / speck & n)]) < level ? 0 : 255
                        }
                    }
                }
            }
        }
        guard let provider = CGDataProvider(dataInfo: nil, data: mask, size: w * h, releaseData: { _, p, n in Pages.give(UnsafeMutableRawPointer(mutating: p), n) }),
              let stencil = CGImage(maskWidth: w, height: h, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: w,
                                    provider: provider, decode: nil, shouldInterpolate: false) else { return }
        inside(p) {
            g.interpolationQuality = .none
            g.setFillColor(c.cg)
            g.draw(stencil, in: CGRect(x: Double(x0) / scale - origin.x, y: Double(y0) / scale - origin.y,
                                       width: Double(w) / scale, height: Double(h) / scale))
        }
    }

    func speckle(_ p: CGPath, _ c: Ink, _ density: Double) { speckle(p, c) { _, _ in density } }

    /// The heart of the look. Light comes from the upper right: the lit side of a form slides towards it and leaves a
    /// speckled edge of shadow behind.
    func form(_ p: CGPath, _ t: Tone, _ dx: Double = 3, _ dy: Double = 2.4) {
        fill(p, t.dark)
        inside(p) {
            speckle(p.moved(dx * 0.5, dy * 0.5), t.light, 0.3)
            speckle(p.moved(dx * 0.78, dy * 0.78), t.light, 0.62)
            fill(p.moved(dx, dy), t.light)
        }
    }

    /// Speckles that thicken from one point to another.
    func shade(_ p: CGPath, _ c: Ink, from a: CGPoint, to b: CGPoint, peak: Double = 0.92, curve: Double = 1.25) {
        let dx = b.x - a.x, dy = b.y - a.y, l = dx * dx + dy * dy
        speckle(p, c) { x, y in
            let t = ((x - a.x) * dx + (y - a.y) * dy) / l
            return t <= 0 ? 0 : pow(min(1, t), curve) * peak
        }
    }

    /// Flat bands of colour, top first, each melting into the next.
    func bands(_ inks: [Ink], in r: CGRect, melt: Double = 0.62) {
        let h = r.height / Double(inks.count)
        for (i, ink) in inks.enumerated() {
            let top = r.maxY - Double(i) * h
            fill(CGRect(x: r.minX, y: top - h - 1, width: r.width, height: h + 1), ink)
            guard i < inks.count - 1 else { continue }
            let zone = CGRect(x: r.minX, y: top - h, width: r.width, height: h * melt)
            shade(CGPath(rect: zone, transform: nil), inks[i + 1], from: CGPoint(x: 0, y: zone.maxY), to: CGPoint(x: 0, y: zone.minY),
                  peak: 0.95, curve: 1.5)
        }
    }

    /// The paper itself, last of all.
    func paper(_ strength: Double = 1) {
        let all = CGPath(rect: bounds, transform: nil)
        g.saveGState()
        g.setBlendMode(.sourceAtop)
        speckle(all, Ink(0x5a3c28, 0.10 * strength), 0.3)
        speckle(all.moved(3, 5), Ink(0xfff5d7, 0.10 * strength), 0.18)
        g.restoreGState()
    }
}
