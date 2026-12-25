import AVFoundation

/// Plays the effects and the band.
@MainActor
final class Sound {
    static let shared = Sound()

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = [], next = 0
    private var effects: [Effect: [AVAudioPCMBuffer]] = [:]
    private var last: [Effect: (at: Date, take: Int)] = [:]
    /// Two bands, so that one can fade out while the other begins.
    private let bands = [Loop(), Loop()]
    private var onStage = 0
    private var wanted: Tune?, playing: Tune?
    private var fading: Timer?

    private init() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        let stereo = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 2)
        players = (0..<12).map { _ in AVAudioPlayerNode() }
        for p in players + bands.map(\.player) {
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: stereo)
        }
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.restart() }
        }
        #if os(iOS)
        NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let ended = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.ended.rawValue
            MainActor.assumeIsolated { if ended { self?.restart() } }
        }
        #endif
        DispatchQueue.global(qos: .userInitiated).async {
            let all = Effect.allCases
            var read = [[AVAudioPCMBuffer]](repeating: [], count: all.count)
            let lock = NSLock()
            DispatchQueue.concurrentPerform(iterations: all.count) { i in
                let takes = all[i].takes()
                lock.withLock { read[i] = takes }
            }
            DispatchQueue.main.async { for (i, e) in all.enumerated() { self.effects[e] = read[i] } }
        }
        start()
    }

    private func start() {
        engine.mainMixerNode.outputVolume = Debug.quiet ? 0 : 0.9
        try? engine.start()
    }

    /// After a change of headphones, or a phone call.
    private func restart() {
        guard !engine.isRunning else { return }
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        start()
        playing = nil
        strikeUp()
    }

    // MARK: Effects

    /// - Parameter take: which take to play, counted from 0; without it, the effect chooses
    func play(_ e: Effect, _ volume: Double = 1, take: Int? = nil) {
        guard volume > 0.02, engine.isRunning, Progress.shared.setting("sound"), let takes = effects[e], !takes.isEmpty else { return }
        // The same sound twice within a moment is only louder, not better.
        let now = Date(), before = last[e]
        if let before, now.timeIntervalSince(before.at) < 0.035 { return }
        let k = take.map { max(0, min(takes.count - 1, $0)) } ?? e.next(of: takes.count, after: before, now: now)
        last[e] = (now, k)
        Debug.heard(e)
        let p = players[next]
        next = (next + 1) % players.count
        p.stop()
        p.volume = Float(volume)
        p.scheduleBuffer(takes[k])
        p.play()
    }

    // MARK: Music

    /// Changes the tune, or ends it.
    func music(_ realm: Realm?, _ mood: Mood = .day) {
        wanted = realm.map { Tune($0, mood) }
        strikeUp()
    }

    func settingsChanged() { strikeUp() }

    /// Fades to whatever should be playing now.
    private func strikeUp() {
        let on = Progress.shared.setting("music") ? wanted : nil
        guard on != playing, engine.isRunning else { return }
        playing = on
        let old = bands[onStage]
        guard let file = on?.file else { return fade(old, nil) }
        onStage = 1 - onStage
        bands[onStage].play(file)
        fade(old, bands[onStage])
    }

    private func fade(_ old: Loop, _ new: Loop?) {
        fading?.invalidate()
        var step = 0
        let from = old.player.volume
        fading = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { t in
            MainActor.assumeIsolated {
                step += 1
                let u = Float(step) / 20
                old.player.volume = from * max(0, 1 - u)
                new?.player.volume = min(1, u) * 0.45
                if step >= 20 { old.stop(); t.invalidate() }
            }
        }
    }
}

/// Plays a tune round and round, straight from its file.
@MainActor
final class Loop {
    let player = AVAudioPlayerNode()
    /// Counts the tunes, so that one that is over does not begin another round.
    private var tune = 0

    func play(_ file: AVAudioFile) {
        stop()
        player.volume = 0
        // One round is always waiting behind the one that is heard.
        for _ in 0..<2 { round(file, tune) }
        player.play()
    }

    func stop() {
        tune += 1
        player.stop()
    }

    private func round(_ file: AVAudioFile, _ tune: Int) {
        player.scheduleSegment(file, startingFrame: Tune.edge, frameCount: AVAudioFrameCount(file.length - 2 * Tune.edge), at: nil, completionCallbackType: .dataConsumed) { [weak self] _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { if let self, self.tune == tune { self.round(file, tune) } } }
        }
    }
}
