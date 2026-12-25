import Accelerate
import Foundation

/// How a recording is played.
struct Stroke {
    var at = 0.0, gain = 0.0            // seconds, decibels
    var pitch = 0.0                     // semitones
    var bend: [(Double, Double)] = []   // semitones on top, as points in time
    var from = 0.0, length = 99.0       // seconds of the recording; how long until it is let go
    var attack = 0.0008, release = 0.06
    var pan = 0.0, width = 1.0
    var low = 0.0, high = 0.0           // cuts everything below and above, in Hz; 0 = nothing
}

/// A windowed sinc: moves a recording to another pitch without adding anything.
private final class Kernel: @unchecked Sendable {
    static let phases = 256
    let half: Int, table: [Float]
    init(cutoff: Double) {
        half = Int((12 / cutoff).rounded(.up))
        var t = [Float](repeating: 0, count: (Kernel.phases + 1) * 2 * half)
        for p in 0...Kernel.phases {
            var sum = 0.0
            for k in 0..<2 * half {
                let x = Double(k - half + 1) - Double(p) / Double(Kernel.phases), u = x / Double(half)
                let window = abs(u) < 1 ? 0.42 + 0.5 * cos(.pi * u) + 0.08 * cos(2 * .pi * u) : 0
                let v = (abs(x) < 1e-9 ? cutoff : sin(.pi * cutoff * x) / (.pi * x)) * window
                t[p * 2 * half + k] = Float(v); sum += v
            }
            for k in 0..<2 * half { t[p * 2 * half + k] /= Float(sum) }
        }
        table = t
    }
    nonisolated(unsafe) private static var made: [Int: Kernel] = [:]
    private static let lock = NSLock()
    static func at(_ ratio: Double) -> Kernel {
        let key = ratio <= 1 ? 20 : max(3, Int(20 / ratio))
        lock.lock(); defer { lock.unlock() }
        if let k = made[key] { return k }
        let k = Kernel(cutoff: Double(key) / 20 * 0.97)
        made[key] = k
        return k
    }
}

/// Two channels to put recordings into.
struct Mix {
    var l: [Float], r: [Float]
    init(_ seconds: Double) { l = [Float](repeating: 0, count: Int(seconds * rate)); r = l }
    var seconds: Double { Double(l.count) / rate }

    mutating func add(_ rec: Recording, _ s: Stroke) {
        let first = Int((s.at * rate).rounded()), step = rec.rate / rate
        func ratio(_ t: Double) -> Double {
            var b = s.bend.last?.1 ?? 0
            if let i = s.bend.firstIndex(where: { $0.0 > t }) {
                if i == 0 { b = s.bend[0].1 } else {
                    let (a, z) = (s.bend[i - 1], s.bend[i]), u = (t - a.0) / (z.0 - a.0)
                    b = a.1 + (z.1 - a.1) * (0.5 - 0.5 * cos(.pi * u))
                }
            }
            return step * pow(2, (s.pitch + b - rec.off) / 12)
        }
        let top = max(ratio(0), s.bend.map { ratio($0.0 + 1e-6) }.max() ?? 0), kernel = Kernel.at(top), half = kernel.half
        let gain = Float(decibel(s.gain)), n = rec.l.count
        let wide = Float(s.width), left = Float(cos((s.pan + 1) * .pi / 4) * 2.squareRoot()), right = Float(sin((s.pan + 1) * .pi / 4) * 2.squareRoot())
        var low = s.low > 0 ? Filter.pair { .low(cut: s.low) } : nil, high = s.high > 0 ? Filter.pair { .high(cut: s.high) } : nil
        var at = s.from * rec.rate, i = 0, move = ratio(0)
        let end = Int((s.length + s.release) * rate), up = max(1, s.attack * rate), down = s.release * rate, hold = Int(s.length * rate)
        kernel.table.withUnsafeBufferPointer { t in rec.l.withUnsafeBufferPointer { a in rec.r.withUnsafeBufferPointer { b in
            while i < end, first + i < l.count {
                let k = Int(at)
                if k >= n { break }
                if !s.bend.isEmpty, i % 16 == 0 { move = ratio(Double(i) / rate) }
                let row = Int((at - Double(k)) * Double(Kernel.phases) + 0.5) * 2 * half
                var x: Float = 0, y: Float = 0
                for j in max(0, half - 1 - k)..<min(2 * half, n - k + half - 1) {
                    let w = t[row + j], q = k + j - half + 1
                    x += a[q] * w; y += b[q] * w
                }
                var e = gain
                if Double(i) < up { e *= Float(0.5 - 0.5 * cos(.pi * Double(i) / up)) }
                if i > hold { let u = 1 - Double(i - hold) / down; e *= Float(u * u) }
                if low != nil { x = low!.0.run(x); y = low!.1.run(y) }
                if high != nil { x = high!.0.run(x); y = high!.1.run(y) }
                let m = (x + y) / 2, side = (x - y) / 2 * wide
                if first + i >= 0 { l[first + i] += (m + side) * left * e; r[first + i] += (m - side) * right * e }
                at += move; i += 1
            }
        } } }
    }

    mutating func add(_ m: Mix, at: Double = 0, _ gain: Double = 0) {
        let o = Int(at * rate), g = Float(decibel(gain))
        for i in 0..<m.l.count where i + o < l.count && i + o >= 0 { l[i + o] += m.l[i] * g; r[i + o] += m.r[i] * g }
    }
    mutating func scale(_ db: Double) { let g = Float(decibel(db)); vDSP.multiply(g, l, result: &l); vDSP.multiply(g, r, result: &r) }
    mutating func filter(_ make: () -> Filter) {
        var a = make(), b = make()
        for i in l.indices { l[i] = a.run(l[i]); r[i] = b.run(r[i]) }
    }
    var peak: Double { Double(max(vDSP.maximumMagnitude(l), vDSP.maximumMagnitude(r))) }

    /// The loudest fifth of a second as an ear weighs it, in LUFS.
    func loudest(_ window: Double = 0.2) -> Double {
        let e = weighed(), w = min(e.count, Int(window * rate))
        var sum = 0.0, best = 0.0
        for i in e.indices { sum += e[i]; if i >= w { sum -= e[i - w] }; best = max(best, sum) }
        return -0.691 + 10 * log10(max(1e-12, best / Double(Int(window * rate))))
    }
    /// The whole length as an ear weighs it, without the pauses, in LUFS (BS.1770).
    func overall() -> Double {
        let e = weighed(), w = Int(0.4 * rate), hop = w / 4
        var blocks: [Double] = []
        for i in stride(from: 0, to: max(1, e.count - w), by: hop) { blocks.append(vDSP.sum(e[i..<min(e.count, i + w)]) / Double(w)) }
        func level(_ v: Double) -> Double { -0.691 + 10 * log10(max(1e-12, v)) }
        let loud = blocks.filter { level($0) > -70 }, gate = level(loud.reduce(0, +) / Double(max(1, loud.count))) - 10, heard = loud.filter { level($0) > gate }
        return level(heard.reduce(0, +) / Double(max(1, heard.count)))
    }
    private func weighed() -> [Double] {
        var a = (Filter.shelf(1681.97, 3.9998, 0.7072), Filter.low(cut: 38.135, 0.5003)), b = a
        return l.indices.map { i in
            let x = Double(a.1.run(a.0.run(l[i]))), y = Double(b.1.run(b.0.run(r[i])))
            return x * x + y * y
        }
    }

    /// Takes the top off peaks that would not fit, with a moment of foresight, so that nothing crackles.
    mutating func limit(_ ceiling: Double = -1.2) {
        let c = Float(decibel(ceiling)), ahead = Int(0.003 * rate), n = l.count
        guard peak > Double(c) else { return }
        var need = [Float](repeating: 1, count: n)
        for i in 0..<n { let p = max(abs(l[i]), abs(r[i])); if p > c { need[i] = c / p } }
        var low = need
        for i in 0..<n where need[i] < 1 { for j in max(0, i - ahead)...min(n - 1, i + ahead) { low[j] = min(low[j], need[i]) } }
        var g: Float = 1
        let back = Float(1 - exp(-1 / (0.06 * rate)))
        var held = [Float](repeating: 1, count: n)
        for i in 0..<n { g = low[i] < g ? low[i] : g + (low[i] - g) * back; held[i] = g }
        // Smooths the way down as well.
        var sum: Float = Float(ahead), run = [Float](repeating: 1, count: n)
        for i in 0..<n { sum += held[min(n - 1, i + ahead / 2)] - (i >= ahead ? held[max(0, min(n - 1, i + ahead / 2 - ahead))] : 1); run[i] = min(held[i], sum / Float(ahead)) }
        for i in 0..<n { l[i] = max(-c, min(c, l[i] * run[i])); r[i] = max(-c, min(c, r[i] * run[i])) }
    }

    /// Ends where nothing is left to hear, and fades out the last bit.
    mutating func trim(_ floor: Double = -62, fade: Double = 0.03) {
        let edge = Float(decibel(floor)), last = (l.indices.last { abs(l[$0]) > edge || abs(r[$0]) > edge } ?? 0) + 1, n = min(last, Int(fade * rate))
        l.removeLast(l.count - last); r.removeLast(r.count - last)
        for i in 0..<n { let u = Float(i) / Float(n); l[last - 1 - i] *= u; r[last - 1 - i] *= u }
    }
}

/// A filter of the second order.
struct Filter {
    var b0 = 1.0, b1 = 0.0, b2 = 0.0, a1 = 0.0, a2 = 0.0
    private var x1 = 0.0, x2 = 0.0
    private init(_ b: (Double, Double, Double), _ a: (Double, Double, Double)) { b0 = b.0 / a.0; b1 = b.1 / a.0; b2 = b.2 / a.0; a1 = a.1 / a.0; a2 = a.2 / a.0 }
    @inline(__always) mutating func run(_ x: Float) -> Float {
        let v = Double(x), y = b0 * v + x1
        x1 = b1 * v - a1 * y + x2; x2 = b2 * v - a2 * y
        return Float(y)
    }
    static func pair(_ make: () -> Filter) -> (Filter, Filter)? { (make(), make()) }
    /// Lets through what is above.
    static func low(cut f: Double, _ q: Double = 0.7071) -> Filter {
        let w = 2 * .pi * f / rate, c = cos(w), a = sin(w) / (2 * q)
        return Filter(((1 + c) / 2, -(1 + c), (1 + c) / 2), (1 + a, -2 * c, 1 - a))
    }
    /// Lets through what is below.
    static func high(cut f: Double, _ q: Double = 0.7071) -> Filter {
        let w = 2 * .pi * min(f, rate * 0.49) / rate, c = cos(w), a = sin(w) / (2 * q)
        return Filter(((1 - c) / 2, 1 - c, (1 - c) / 2), (1 + a, -2 * c, 1 - a))
    }
    static func bell(_ f: Double, _ db: Double, _ q: Double = 1) -> Filter {
        let g = pow(10, db / 40), w = 2 * .pi * f / rate, c = cos(w), a = sin(w) / (2 * q)
        return Filter((1 + a * g, -2 * c, 1 - a * g), (1 + a / g, -2 * c, 1 - a / g))
    }
    static func shelf(_ f: Double, _ db: Double, _ q: Double = 0.7071) -> Filter {
        let g = pow(10, db / 40), w = 2 * .pi * f / rate, c = cos(w), a = sin(w) / (2 * q), s = 2 * g.squareRoot() * a
        return Filter((g * ((g + 1) + (g - 1) * c + s), -2 * g * ((g - 1) + (g + 1) * c), g * ((g + 1) + (g - 1) * c - s)),
                      ((g + 1) - (g - 1) * c + s, 2 * ((g - 1) - (g + 1) * c), (g + 1) - (g - 1) * c - s))
    }
}

/// A small theatre: the first echoes from its walls, then a short, soft tail.
struct Room {
    private let l: [Float], r: [Float]

    init(size: (Double, Double, Double) = (11, 8, 5), tail: Double = 0.7, seed: UInt64 = 7) {
        var dice = Dice(seed)
        let n = Int(tail * 1.3 * rate), v = 343.0
        var ears = [[Float]](repeating: [Float](repeating: 0, count: n), count: 2)
        let source = (size.0 * 0.46, size.1 * 0.3, 1.2), middle = (size.0 * 0.52, size.1 * 0.74, 1.4)
        for ear in 0..<2 {
            let m = (middle.0 + (ear == 0 ? -0.12 : 0.12), middle.1, middle.2)
            let straight = sqrt(pow(source.0 - m.0, 2) + pow(source.1 - m.1, 2) + pow(source.2 - m.2, 2))
            for x in -2...2 { for y in -2...2 { for z in -1...1 where (x, y, z) != (0, 0, 0) {
                func image(_ k: Int, _ size: Double, _ s: Double) -> Double { k % 2 == 0 ? Double(k) * size + s : Double(k) * size + size - s }
                let d = sqrt(pow(image(x, size.0, source.0) - m.0, 2) + pow(image(y, size.1, source.1) - m.1, 2) + pow(image(z, size.2, source.2) - m.2, 2))
                let bounces = abs(x) + abs(y) + abs(z), at = Int((d - straight) / v * rate) + dice.below(24)
                guard at > 0, at < n - 40 else { continue }
                // Curtains and people swallow the high tones: each echo is a small soft bump.
                let g = Float(straight / d * pow(0.62, Double(bounces))) * (dice.below(2) == 0 ? 1 : -1), w = 3 + bounces * 4
                for k in 0..<w { ears[ear][at + k] += g * Float(0.5 - 0.5 * cos(2 * .pi * Double(k + 1) / Double(w + 1))) * 2 / Float(w + 1) }
            } } }
            // The tail loses its high tones first.
            var soft = 0.0, dark = 0.0
            for i in Int(0.018 * rate)..<n {
                let t = Double(i) / rate, white = dice.even() * 2 - 1
                soft += (white - soft) * 0.5; dark += (white - dark) * 0.13
                let rise = min(1, (t - 0.018) / 0.03)
                ears[ear][i] += Float((soft * exp(-6.9 * t / (tail * 0.55)) + dark * 1.5 * exp(-6.9 * t / tail)) * 0.05 * rise)
            }
        }
        l = ears[0]; r = ears[1]
    }

    /// Only what the room adds.
    func echo(_ m: Mix) -> Mix {
        var out = m
        out.l = Room.convolve(m.l, l); out.r = Room.convolve(m.r, r)
        return out
    }

    private static func convolve(_ x: [Float], _ h: [Float]) -> [Float] {
        let log = vDSP_Length(max(16, Int(ceil(log2(Double(2 * h.count)))))), size = 1 << Int(log), block = size - h.count
        guard let setup = vDSP_create_fftsetup(log, FFTRadix(kFFTRadix2)) else { return x }
        defer { vDSP_destroy_fftsetup(setup) }
        func forward(_ s: ArraySlice<Float>) -> ([Float], [Float]) {
            var padded = [Float](repeating: 0, count: size); padded.replaceSubrange(0..<s.count, with: s)
            var re = [Float](repeating: 0, count: size / 2), im = re
            re.withUnsafeMutableBufferPointer { a in im.withUnsafeMutableBufferPointer { b in
                var c = DSPSplitComplex(realp: a.baseAddress!, imagp: b.baseAddress!)
                padded.withUnsafeBytes { vDSP_ctoz($0.bindMemory(to: DSPComplex.self).baseAddress!, 2, &c, 1, vDSP_Length(size / 2)) }
                vDSP_fft_zrip(setup, &c, 1, log, FFTDirection(FFT_FORWARD))
            } }
            return (re, im)
        }
        let (hr, hi) = forward(h[...])
        var out = [Float](repeating: 0, count: x.count + size)
        for at in stride(from: 0, to: x.count, by: block) {
            var (a, b) = forward(x[at..<min(x.count, at + block)])
            let dc = a[0] * hr[0], top = b[0] * hi[0]
            for i in 0..<size / 2 { let p = a[i], q = b[i]; a[i] = p * hr[i] - q * hi[i]; b[i] = p * hi[i] + q * hr[i] }
            a[0] = dc; b[0] = top
            var back = [Float](repeating: 0, count: size)
            a.withUnsafeMutableBufferPointer { u in b.withUnsafeMutableBufferPointer { w in
                var c = DSPSplitComplex(realp: u.baseAddress!, imagp: w.baseAddress!)
                vDSP_fft_zrip(setup, &c, 1, log, FFTDirection(FFT_INVERSE))
                back.withUnsafeMutableBytes { vDSP_ztoc(&c, 1, $0.bindMemory(to: DSPComplex.self).baseAddress!, 2, vDSP_Length(size / 2)) }
            } }
            let g = 1 / Float(4 * size)
            for i in 0..<size { out[at + i] += back[i] * g }
        }
        return Array(out[..<x.count])
    }
}

/// Dice that always fall the same way, so that every run gives the same sounds.
struct Dice {
    private var s: UInt64
    init(_ seed: UInt64) { s = seed &* 0x9E37_79B9_7F4A_7C15 | 1 }
    mutating func next() -> UInt64 { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return s }
    mutating func even() -> Double { Double(next() >> 11) / Double(1 << 53) }
    mutating func below(_ n: Int) -> Int { Int(next() >> 33) % n }
    /// Around zero, seldom far away.
    mutating func bell() -> Double { (even() + even() + even() + even() - 2) / 1.0 }
}
