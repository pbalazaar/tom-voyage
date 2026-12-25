import AVFoundation

/// The band's programme: famous old pieces, played by a small theatre band of the 1930s. `Tools/sound.sh` makes the files.
enum Tune: String, CaseIterable {
    case entertainer, solace, bethena, maple, pineapple     // Scott Joplin
    case arabesque, clair                                   // Claude Debussy
    case gymnopedie1 = "gymnopedie-1", gymnopedie3 = "gymnopedie-3"     // Erik Satie
    case january, soldiers                                  // Pyotr Tchaikovsky
    case anitra, trolls, king                               // Edvard Grieg
    case polka                                              // Johann Strauss

    init(_ realm: Realm, _ mood: Mood) {
        self = switch (realm, mood) {
        case (.coral, .day): .entertainer
        case (.coral, .dusk): .solace
        case (.coral, .night): .bethena             // for the big wheel
        case (.coral, .cave), (.mist, .cave): .gymnopedie1
        case (.ember, .cave): .trolls
        case (.ember, .dusk): .pineapple
        case (.ember, _): .maple
        case (.mist, .dusk): .gymnopedie3
        case (.mist, .night), (.hush, .night), (.sol, .night): .clair
        case (.mist, _): .arabesque
        case (.hush, .cave): .soldiers
        case (.hush, .dusk): .january
        case (.hush, _): .polka
        case (.sol, .cave), (.palace, _): .king
        case (.sol, _): .anitra
        }
    }

    /// Every file goes round a little further at both ends, so that the seam of the loop lies in the middle of music.
    static let edge: AVAudioFramePosition = 11_025

    var file: AVAudioFile? { Bundle.main.url(forResource: "tune-\(rawValue)", withExtension: "m4a").flatMap { try? AVAudioFile(forReading: $0) } }
}
