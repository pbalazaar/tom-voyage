import Foundation

/// What the player has done so far, kept on the device.
final class Progress {
    static let shared = Progress()
    private let store = UserDefaults.standard

    private struct Record {
        /// Which of the three stars have been found, one bit each.
        var stars = 0
        var best = 0.0
        var done: Bool { best > 0 }
    }
    private var log: [Record]
    private(set) var coins: Int

    private init() {
        // Written down by name, so that the order of the journey can change.
        let kept = store.dictionary(forKey: "levels") as? [String: [Double]] ?? [:]
        log = Atlas.levels.map { l in kept[l.name].map { Record(stars: Int($0[0]), best: $0[1]) } ?? Record() }
        coins = store.integer(forKey: "coins")
    }

    func finish(_ level: Int, stars found: [Bool], coins more: Int, time: Double) {
        for (i, got) in found.enumerated() where got { log[level].stars |= 1 << i }
        log[level].best = log[level].done ? min(log[level].best, time) : max(time, 0.01)
        coins += more
        var kept = store.dictionary(forKey: "levels") ?? [:]
        kept[Atlas.levels[level].name] = [Double(log[level].stars), log[level].best]
        store.set(kept, forKey: "levels")
        store.set(coins, forKey: "coins")
    }

    func done(_ level: Int) -> Bool { log[level].done }
    func has(_ level: Int, star: Int) -> Bool { log[level].stars >> star & 1 == 1 }
    func stars(_ levels: [Level]) -> Int { levels.reduce(0) { $0 + log[$1.id].stars.nonzeroBitCount } }

    /// A level opens when the one before it is finished.
    func open(_ level: Int) -> Bool { level == 0 || done(level - 1) || done(level) || everything }

    /// A ticket for every train, to look at levels without playing up to them. Five taps on the star count switch it.
    var everything: Bool { get { store.bool(forKey: "everything") } set { store.set(newValue, forKey: "everything") } }

    /// The first level that still has to be finished.
    var latest: Int { Atlas.levels.indices.first { !done($0) } ?? 0 }
    var started: Bool { log.contains { $0.done } }

    /// A land's ray is won in its last level.
    func ray(_ realm: Realm) -> Bool { realm.levels.last.map { done($0.id) } ?? false }

    func setting(_ key: String) -> Bool { store.object(forKey: key) as? Bool ?? true }
    func set(_ key: String, _ on: Bool) { store.set(on, forKey: key) }
}
