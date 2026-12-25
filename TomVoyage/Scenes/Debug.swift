import SpriteKit

/// For development only: starts in a certain place, lets the test bot's runs play, and keeps pictures of what it sees.
///
///     -scene play 3      -run <file written by Tools/bot.sh --out>      -shots <folder> 2.5 8 20      -speed 4
///     -keys 124 3 5 49 4 4.2       (Mac: holds a key from one second to another, by its key code)
///     -tour <folder of runs> [<folder for pictures>]      plays the whole game from the title, one level after the other
@MainActor
enum Debug {
    #if DEBUG
    private static let words = ProcessInfo.processInfo.arguments
    private static func after(_ flag: String) -> [String] {
        guard let i = words.firstIndex(of: flag) else { return [] }
        return Array(words[(i + 1)...].prefix { !$0.hasPrefix("-") })
    }

    static func firstScene() -> PosterScene? {
        let w = after("-scene")
        switch w.first {
        case "play": return PlayScene(Atlas.levels[Int(w[1])!])
        case "gallery": return GalleryScene()
        case "story": return StoryScene(ending: false)
        case "ending": return StoryScene(ending: true, page: Int(w.dropFirst().first ?? "0")!)
        default: return nil
        }
    }

    /// Presses real keys, to test the keyboard from end to end.
    static func typeKeys() {
        #if os(macOS)
        let w = after("-keys").compactMap(Double.init)
        for i in stride(from: 0, to: w.count - 2, by: 3) {
            for (type, at) in [(NSEvent.EventType.keyDown, w[i + 1]), (.keyUp, w[i + 2])] {
                DispatchQueue.main.asyncAfter(deadline: .now() + at) {
                    guard let e = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: NSApp.windows.first?.windowNumber ?? 0,
                                                   context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: UInt16(w[i])) else { return }
                    NSApp.postEvent(e, atStart: false)
                }
            }
        }
        #endif
    }

    /// Taking pictures: stay out of the way, and make no sound.
    static let quiet = !after("-shots").isEmpty || !after("-tour").isEmpty
    static var speed: Int { after("-speed").first.flatMap(Int.init) ?? 1 }

    /// The recorded buttons for a level, one entry per step.
    static func run(_ level: Int) -> [UInt8]? {
        guard let path = after("-run").first ?? touring.map({ "\($0)/\(level).run" }), let text = try? String(contentsOfFile: path, encoding: .utf8) else { return nil }
        let hex = Array(text.utf8), v = { (i: Int) in UInt8(String(decoding: hex[i..<(i + 2)], as: UTF8.self), radix: 16)! }
        return stride(from: 0, to: hex.count - 3, by: 4).flatMap { Array(repeating: v($0), count: Int(v($0 + 2))) }
    }

    private static let touring = after("-tour").first
    private static var pressed: [ObjectIdentifier: Int] = [:]
    /// On a tour nobody is there to press the buttons between the levels.
    static func tour() {
        guard touring != nil else { return }
        Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            MainActor.assumeIsolated {
                guard let scene = Director.shared.view?.scene as? PosterScene, !scene.buttons.isEmpty, !((scene as? PlayScene)?.busy ?? false) else { return }
                let last = Atlas.levels.count - 1
                if scene is TitleScene, Progress.shared.done(last) {
                    for l in Atlas.levels { print("\(l.id + 1) \(l.name): \(Progress.shared.stars([l])) stars, \(Progress.shared.done(l.id) ? "finished" : "NOT FINISHED")") }
                    print("home again with \(Progress.shared.stars(Atlas.levels)) stars and \(Realm.allCases.filter { Progress.shared.ray($0) }.count - 1) rays")
                    exit(0)
                }
                pressed[ObjectIdentifier(scene), default: 0] += 1
                if pressed[ObjectIdentifier(scene)]! % 4 == 0 { scene.key(.confirm) }
            }
        }
    }

    private static var played: [Effect: Int] = [:]
    /// On a tour: counts the effects, though nobody hears them.
    static func heard(_ e: Effect) {
        guard touring != nil else { return }
        played[e, default: 0] += 1
        if played.values.reduce(0, +) % 500 == 0 { print("heard: " + Effect.allCases.map { "\($0) \(played[$0] ?? 0)" }.joined(separator: ", ")) }
    }

    private static var frames: [Double] = []
    /// Remembers how long every frame took.
    static func frame(_ dt: Double, _ at: Double) {
        guard quiet else { return }
        frames.append(dt * 1000)
        if dt > 0.034 { print(String(format: "%.0f ms at %.2f s", dt * 1000, at)) }
    }

    /// On a tour: four pictures of every level.
    static func album(_ scene: SKScene, _ level: Int, _ played: Int, of all: Int) {
        guard let folder = after("-tour").dropFirst().first, all > 0, played * 5 / all > (taken[level] ?? 0), taken[level] ?? 0 < 4 else { return }
        taken[level, default: 0] += 1
        keep(scene, "\(folder)/\(level)-\(taken[level]!).png")
    }
    private static var taken: [Int: Int] = [:]

    private static func keep(_ scene: SKScene, _ path: String) {
        guard let image = scene.view?.texture(from: scene, crop: scene.frame)?.cgImage(),
              let to = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, "public.png" as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(to, image, nil)
        CGImageDestinationFinalize(to)
    }

    private static var due: [Double] = after("-shots").dropFirst().compactMap(Double.init)

    /// Called with the time a scene has been running.
    static func snap(_ scene: SKScene, _ time: Double) {
        guard let next = due.first, time >= next, let folder = after("-shots").first else { return }
        due.removeFirst()
        keep(scene, folder + String(format: "/shot-%05.1f.png", next))
        if due.isEmpty {
            let all = frames.dropFirst(5).sorted()
            if all.count > 20 {
                print(String(format: "frames %d, typical %.1f ms, 99 of 100 under %.1f ms, longest %.1f ms", all.count, all[all.count / 2], all[all.count * 99 / 100], all.last!))
            }
            exit(0)
        }
    }
    #else
    static func heard(_ e: Effect) {}
    static func firstScene() -> PosterScene? { nil }
    static let speed = 1
    static let quiet = false
    static func typeKeys() {}
    static func run(_ level: Int) -> [UInt8]? { nil }
    static func tour() {}
    static func album(_ scene: SKScene, _ level: Int, _ played: Int, of all: Int) {}
    static func snap(_ scene: SKScene, _ time: Double) {}
    static func frame(_ dt: Double, _ at: Double) {}
    #endif
}
