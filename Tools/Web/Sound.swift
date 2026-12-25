/// Nobody needs to hear anything while the pictures for the web are made.
@MainActor
final class Sound {
    static let shared = Sound()
    func play(_ e: Effect, _ volume: Double = 1, take: Int? = nil) {}
    func music(_ realm: Realm?, _ mood: Mood = .day) {}
    func settingsChanged() {}
}
