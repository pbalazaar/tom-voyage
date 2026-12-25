import AVFoundation

/// Every sound effect. All of them were recorded from real instruments and things: `Tools/sound.sh` mixes them, and
/// `Takes` holds the result.
enum Effect: String, CaseIterable {
    case jump, airJump, stomp, spring, grab, hurt, lost
    case landSand, landStone, landLeaf, landSnow, landIce, landWood
    case coin, star, heart, flag, key, win, ray
    case splash, stroke, breath, crack, iceCrack, crumble, shatter, sizzle, rumble
    case honk, spit, clang, turn, depart, gate
    case fan, rise, slam, hit
    case tick, select, stamp, shine

    /// Most effects have several takes, so that nothing sounds like a machine.
    func takes() -> [AVAudioPCMBuffer] {
        var all: [AVAudioPCMBuffer] = []
        while let url = Bundle.main.url(forResource: "\(rawValue)-\(all.count + 1)", withExtension: "m4a"), let f = try? AVAudioFile(forReading: url),
              let b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length)), (try? f.read(into: b)) != nil { all.append(b) }
        return all
    }

    /// The take to play now. Coins in a row climb a scale; everything else is left to chance, but no take comes twice running.
    func next(of n: Int, after last: (at: Date, take: Int)?, now: Date) -> Int {
        guard n > 1 else { return 0 }
        guard let last else { return self == .coin ? 0 : .random(in: 0..<n) }
        if self == .coin { return now.timeIntervalSince(last.at) > 1.2 ? 0 : last.take + 1 < n ? last.take + 1 : n - 3 }
        return (last.take + .random(in: 1..<n)) % n
    }
}
