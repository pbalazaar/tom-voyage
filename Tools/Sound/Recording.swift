import AVFoundation
import Accelerate

let rate = 44_100.0
let shelf = NSString(string: "~/Library/Caches/tom-voyage/recordings").expandingTildeInPath

func decibel(_ v: Double) -> Double { pow(10, v / 20) }
func note(_ n: Double) -> Double { 440 * pow(2, (n - 69) / 12) }

/// One recording of a real instrument or thing, from the moment it begins to sound.
final class Recording {
    let l: [Float], r: [Float], rate: Double
    /// The loudest tenth of a second, so that instruments recorded near and far can be brought to one level.
    let loud: Double
    /// How much silence there was before, in seconds.
    let begun: Double
    /// How long it takes until the sound is there: half of its first fullness.
    let rise: Double
    /// How far the recording is out of tune, in semitones. Set by the instrument it belongs to.
    var off = 0.0

    var seconds: Double { Double(l.count) / rate }

    /// - Parameter quiet: how far below its peak a sound counts as begun, in decibels
    init(_ path: String, quiet: Double = -34, lead: Double = 0.002) {
        guard let f = try? AVAudioFile(forReading: URL(fileURLWithPath: path)),
              let b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length)), (try? f.read(into: b)) != nil, let d = b.floatChannelData
        else { fatalError("cannot read \(path)") }
        let n = Int(b.frameLength), two = f.processingFormat.channelCount > 1
        var left = [Float](UnsafeBufferPointer(start: d[0], count: n)), right = two ? [Float](UnsafeBufferPointer(start: d[1], count: n)) : left
        rate = f.processingFormat.sampleRate
        // A constant offset would click at both ends.
        for c in 0..<2 {
            let mean = (c == 0 ? left : right).reduce(0, +) / Float(max(1, n))
            if c == 0 { vDSP.add(-mean, left, result: &left) } else { vDSP.add(-mean, right, result: &right) }
        }
        let peak = max(vDSP.maximumMagnitude(left), vDSP.maximumMagnitude(right)), edge = peak * Float(decibel(quiet))
        let begin = max(0, (left.indices.first { abs(left[$0]) > edge || abs(right[$0]) > edge } ?? 0) - Int(lead * rate))
        l = Array(left[begin...]); r = Array(right[begin...]); begun = Double(begin) / rate
        let w = max(1, Int(0.1 * rate))
        var sum = 0.0, best = 0.0
        for i in 0..<l.count {
            sum += Double(l[i] * l[i] + r[i] * r[i])
            if i >= w { sum -= Double(l[i - w] * l[i - w] + r[i - w] * r[i - w]) }
            best = max(best, sum)
        }
        loud = max(1e-6, sqrt(best / Double(2 * w)))
        let hop = max(1, Int(0.005 * rate))
        var steps: [Float] = []
        for i in stride(from: 0, to: min(l.count, Int(0.5 * rate)) - 4 * hop, by: hop) {
            var sum: Float = 0
            for j in i..<i + 4 * hop { sum += l[j] * l[j] + r[j] * r[j] }
            steps.append(sum)
        }
        let full = steps.max() ?? 0
        rise = Double((steps.firstIndex { $0 > full / 4 } ?? 0) * hop) / rate
    }

    /// The tones in the recording: notes with their strength, 1 for the strongest.
    func tones(from: Double = 0.04, for seconds: Double = 0.8) -> [(note: Double, strength: Double)] {
        let log = vDSP_Length(16), size = 1 << 16, start = min(Int(from * rate), l.count / 4), n = min(size, l.count - start, Int(seconds * rate))
        guard n > 1000, let setup = vDSP_create_fftsetup(log, FFTRadix(kFFTRadix2)) else { return [] }
        defer { vDSP_destroy_fftsetup(setup) }
        var x = [Float](repeating: 0, count: size), re = [Float](repeating: 0, count: size / 2), im = re
        for i in 0..<n { x[i] = (l[start + i] + r[start + i]) * Float(0.5 - 0.5 * cos(2 * .pi * Double(i) / Double(n))) }
        var power = [Double](repeating: 0, count: size / 2)
        re.withUnsafeMutableBufferPointer { a in im.withUnsafeMutableBufferPointer { b in
            var c = DSPSplitComplex(realp: a.baseAddress!, imagp: b.baseAddress!)
            x.withUnsafeBytes { vDSP_ctoz($0.bindMemory(to: DSPComplex.self).baseAddress!, 2, &c, 1, vDSP_Length(size / 2)) }
            vDSP_fft_zrip(setup, &c, 1, log, FFTDirection(FFT_FORWARD))
            for i in 1..<size / 2 { power[i] = Double(a[i] * a[i] + b[i] * b[i]) + 1e-20 }
        } }
        let bin = rate / Double(size), gap = max(3, Int(9 / bin)), top = power.max()!
        var out: [(note: Double, strength: Double)] = []
        for i in Int(24 / bin)..<size / 2 - gap where power[i] > top * 1e-5 && power[i] >= power[(i - gap)...(i + gap)].max()! {
            let a = log10(power[i - 1]), b = log10(power[i]), c = log10(power[i + 1])
            out.append((69 + 12 * log2((Double(i) + 0.5 * (a - c) / (a - 2 * b + c)) * bin / 440), (power[i] / top).squareRoot()))
        }
        return out
    }

    /// How far the recording is from a note, in semitones, as all its overtones agree; nil when they do not.
    /// - Parameter overtones: 1 for bars and bells, whose upper tones follow no rule
    func distance(from midi: Double, overtones: Int = 6) -> Double? {
        let found = tones()
        var votes: [(d: Double, weight: Double, h: Int)] = []
        for h in 1...overtones { for t in found { let d = t.note - midi - 12 * log2(Double(h)); if abs(d) < 1.2 { votes.append((d, t.strength.squareRoot(), h)) } } }
        var best = 0.0, mean: Double?
        for v in votes {
            var sum = 0.0, all = 0.0
            for h in 1...overtones { if let w = votes.filter({ $0.h == h && abs($0.d - v.d) < 0.09 }).max(by: { $0.weight < $1.weight }) { sum += w.weight; all += w.weight * w.d } }
            if sum > best { best = sum; mean = all / sum }
        }
        return best > 0.12 ? mean : nil
    }
}

/// Recordings are read once.
final class Shelf: @unchecked Sendable {
    static let shared = Shelf()
    private var read: [String: Recording] = [:]
    private let lock = NSLock()
    private(set) var used: Set<String> = []
    lazy var all: [String] = {
        let base = URL(fileURLWithPath: shelf)
        return (FileManager.default.enumerator(at: base, includingPropertiesForKeys: nil)?.allObjects as? [URL] ?? [])
            .map(\.path).filter { ["wav", "flac"].contains(($0 as NSString).pathExtension.lowercased()) }.map { String($0.dropFirst(shelf.count + 1)) }.sorted()
    }()

    func take(_ path: String, quiet: Double = -34) -> Recording {
        lock.lock()
        used.insert(path)
        if let r = read[path] { lock.unlock(); return r }
        lock.unlock()
        let r = Recording(shelf + "/" + path, quiet: quiet)
        lock.lock(); defer { lock.unlock() }
        if let other = read[path] { return other }
        read[path] = r
        return r
    }

    /// All recordings whose path contains the given words, in order.
    func find(_ words: String...) -> [String] { all.filter { p in words.allSatisfy { p.contains($0) } } }
}
