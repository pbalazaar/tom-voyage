import CoreGraphics
import Foundation

/// Outlines are written like SVG paths (M L Q C Z, y pointing down) because that is easy to sketch, and turned the right
/// way up here.
func P(_ d: String) -> CGPath {
    let path = CGMutablePath()
    var numbers: [Double] = [], command: Character = "M", word = ""

    func take() {
        if let v = Double(word) { numbers.append(v) }
        word = ""
        let need = ["M": 2, "L": 2, "Q": 4, "C": 6][command] ?? 0
        guard need > 0, numbers.count == need else { return }
        let p = stride(from: 0, to: need, by: 2).map { CGPoint(x: numbers[$0], y: -numbers[$0 + 1]) }
        switch command {
        case "M": path.move(to: p[0]); command = "L"
        case "L": path.addLine(to: p[0])
        case "Q": path.addQuadCurve(to: p[1], control: p[0])
        default: path.addCurve(to: p[2], control1: p[0], control2: p[1])
        }
        numbers = []
    }

    for c in d {
        if c.isLetter {
            take()
            if c == "Z" { path.closeSubpath() }
            command = c
        } else if c == " " || c == "," { take() } else {
            if c == "-", !word.isEmpty { take() }
            word.append(c)
        }
    }
    take()
    return path
}

func ellipse(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double? = nil, turn: Double = 0) -> CGPath {
    let ry = ry ?? rx
    var t = CGAffineTransform(translationX: x, y: y).rotated(by: turn)
    return CGPath(ellipseIn: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2), transform: &t)
}

func polygon(_ points: [(Double, Double)]) -> CGPath {
    let p = CGMutablePath()
    p.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
    p.closeSubpath()
    return p
}

func stroke(_ points: [(Double, Double)]) -> CGPath {
    let p = CGMutablePath()
    p.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
    return p
}

func rounded(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) -> CGPath {
    let r = min(r, w / 2, h / 2)
    return CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil)
}

/// A limb, tail or branch: a smooth line through the points whose width follows `widths` (half the thickness).
func limb(_ points: [(Double, Double)], _ widths: [Double]) -> CGPath {
    var q: [(x: Double, y: Double, w: Double)] = []
    let n = points.count - 1
    for i in 0..<n {
        for k in 0..<12 {
            let t = Double(k) / 12
            q.append((points[i].0 + (points[i + 1].0 - points[i].0) * t, points[i].1 + (points[i + 1].1 - points[i].1) * t,
                      widths[i] + (widths[i + 1] - widths[i]) * t))
        }
    }
    q.append((points[n].0, points[n].1, widths[n]))
    for _ in 0..<9 {
        for i in 1..<(q.count - 1) {
            q[i].x = (q[i - 1].x + q[i].x * 2 + q[i + 1].x) / 4
            q[i].y = (q[i - 1].y + q[i].y * 2 + q[i + 1].y) / 4
        }
    }
    var left: [CGPoint] = [], right: [CGPoint] = []
    for i in q.indices {
        let a = q[max(0, i - 1)], b = q[min(q.count - 1, i + 1)]
        let m = max(hypot(b.x - a.x, b.y - a.y), 1e-6), dx = (b.x - a.x) / m, dy = (b.y - a.y) / m
        left.append(CGPoint(x: q[i].x - dy * q[i].w, y: q[i].y + dx * q[i].w))
        right.append(CGPoint(x: q[i].x + dy * q[i].w, y: q[i].y - dx * q[i].w))
    }
    let p = CGMutablePath(), end = q[q.count - 1], start = q[0]
    let out = atan2(end.y - q[q.count - 2].y, end.x - q[q.count - 2].x), back = atan2(q[1].y - start.y, q[1].x - start.x)
    p.addLines(between: right)
    p.addArc(center: CGPoint(x: end.x, y: end.y), radius: end.w, startAngle: out - .pi / 2, endAngle: out + .pi / 2, clockwise: false)
    for point in left.reversed() { p.addLine(to: point) }
    p.addArc(center: CGPoint(x: start.x, y: start.y), radius: start.w, startAngle: back + .pi / 2, endAngle: back + .pi * 1.5, clockwise: false)
    p.closeSubpath()
    return p
}

/// A character or an object: parts painted one over the other. Light stays where it is when the figure turns round.
struct Figure {
    private enum Part {
        case form(CGPath, Tone, Double)
        case flat(CGPath, Ink)
        case line(CGPath, Ink, Double)
    }
    private var parts: [Part] = []

    mutating func form(_ p: CGPath, _ t: Tone, _ depth: Double = 2.4) { parts.append(.form(p, t, depth)) }
    mutating func flat(_ p: CGPath, _ c: Ink) { parts.append(.flat(p, c)) }
    mutating func line(_ p: CGPath, _ c: Ink, _ width: Double) { parts.append(.line(p, c, width)) }

    func paint(on c: Canvas, at x: Double = 0, _ y: Double = 0, size k: Double = 1, facing: Double = 1, turn: Double = 0, squash: Double = 1) {
        func place(_ d: CGPath) -> CGPath {
            var t = CGAffineTransform(translationX: x, y: y).rotated(by: turn).scaledBy(x: k * facing * (2 - squash), y: k * squash)
            return d.copy(using: &t) ?? d
        }
        for part in parts {
            switch part {
            case .form(let d, let tone, let depth): c.form(place(d), tone, depth * k, depth * k * 0.8)
            case .flat(let d, let ink): c.fill(place(d), ink)
            case .line(let d, let ink, let w): c.line(place(d), ink, w * k)
            }
        }
    }

    /// On a sheet of its own. `feet` is where 0, 0 lies.
    func image(_ width: Double, _ height: Double, feet: CGPoint, scale: Double, facing: Double = 1, turn: Double = 0, squash: Double = 1) -> CGImage {
        let c = Canvas(width, height, scale: scale, origin: feet)
        paint(on: c, facing: facing, turn: turn, squash: squash)
        return c.image
    }
}

extension CGPath {
    func moved(_ dx: Double, _ dy: Double) -> CGPath { placed(dx, dy) }

    /// Scaled and turned about 0, 0 and then moved. A negative `flip` mirrors it left to right first.
    func placed(_ x: Double, _ y: Double, _ k: Double = 1, turn: Double = 0, flip: Double = 1) -> CGPath {
        var t = CGAffineTransform(translationX: x, y: y).rotated(by: turn).scaledBy(x: k * flip, y: k)
        return copy(using: &t) ?? self
    }

    func joined(_ others: CGPath...) -> CGPath {
        let p = CGMutablePath()
        p.addPath(self)
        for o in others { p.addPath(o) }
        return p
    }
}

/// Shapes that turn up in more than one place.
enum Motif {
    static let star: CGPath = polygon((0..<10).map { i in
        let a = Double.pi / 2 + Double(i) * .pi / 5, r = i % 2 == 0 ? 22.0 : 9.8
        return (cos(a) * r, sin(a) * r)
    })
    static let heart = P("M0 9 C-14 -1 -12 -12 -5 -12 C-2 -12 0 -10 0 -7 C0 -10 2 -12 5 -12 C12 -12 14 -1 0 9 Z")

    /// A sunburst of `n` rays between two radii.
    static func rays(_ n: Int, _ x: Double, _ y: Double, from inner: Double, to outer: Double, width: Double = 0.46, turn: Double = 0.05) -> CGPath {
        let p = CGMutablePath()
        for i in 0..<n {
            let a = Double(i) / Double(n) * 2 * .pi + turn, b = a + 2 * .pi / Double(n) * width
            p.move(to: CGPoint(x: x + cos(a) * inner, y: y + sin(a) * inner))
            p.addLine(to: CGPoint(x: x + cos(a) * outer, y: y + sin(a) * outer))
            p.addLine(to: CGPoint(x: x + cos(b) * outer, y: y + sin(b) * outer))
            p.addLine(to: CGPoint(x: x + cos(b) * inner, y: y + sin(b) * inner))
            p.closeSubpath()
        }
        return p
    }

    /// One palm frond, stem at 0, 0.
    static func frond(_ angle: Double, _ length: Double, droop: Double, leaf: Double) -> CGPath {
        let p1 = (cos(angle) * length * 0.5, sin(angle) * length * 0.7), p2 = (cos(angle) * length, sin(angle) * length * 0.5 - droop)
        func at(_ t: Double) -> (Double, Double) {
            let u = 1 - t
            return (2 * u * t * p1.0 + t * t * p2.0, 2 * u * t * p1.1 + t * t * p2.1)
        }
        let out = CGMutablePath()
        var top: [(Double, Double)] = [], bottom: [(Double, Double)] = []
        for i in 0...20 {
            let p = at(Double(i) / 20), w = length * 0.016 * (1.15 - Double(i) / 20)
            top.append((p.0, p.1 + w))
            bottom.append((p.0, p.1 - w))
        }
        out.addPath(polygon(top + bottom.reversed()))
        let n = Int(length / 11)
        for i in 1...n {
            let t = 0.06 + 0.94 * Double(i) / Double(n), p = at(t), q = at(max(0, t - 0.02))
            let m = max(hypot(p.0 - q.0, p.1 - q.1), 1e-6), tx = (p.0 - q.0) / m, ty = (p.1 - q.1) / m
            var dx = tx * 0.62, dy = ty * 0.62 - 0.86
            let k = hypot(dx, dy)
            dx /= k; dy /= k
            let l = leaf * 1.18 * pow(sin(.pi * min(1, 0.14 + t * 0.78)), 0.7), h = length * 0.026
            out.addPath(polygon([(p.0 - tx * h, p.1 - ty * h), (p.0 + tx * h, p.1 + ty * h), (p.0 + dx * l * 0.6 + tx * h * 0.8, p.1 + dy * l * 0.55),
                                 (p.0 + dx * l, p.1 + dy * l), (p.0 + dx * l * 0.5 - tx * h * 0.9, p.1 + dy * l * 0.55)]))
        }
        return out
    }
}
