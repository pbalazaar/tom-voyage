/// Everything the game says outside of the postcards. The title lives here and in project.yml.
enum Text {
    static let title = ("TOM", "VOYAGE")
    static let motto = "THE GRAND TOUR"
    static let start = "SET OFF", carryOn = "TRAVEL ON"
    static let map = "ALL DESTINATIONS", next = "NEXT STOP", again = "ONCE MORE", resume = "CARRY ON"
    static let paused = "A SHORT STOP", arrived = "ARRIVED!", music = "MUSIC", sound = "SOUND", haptics = "TOUCH FEEDBACK"
    static let ray = "A RAY OF THE SUN!"
    static let locked = "Not on your ticket yet"
    static let palaceLocked = "Opens when all five rays are yours"
    static let opening = [
        "Emperor Pavo has plucked the five golden rays from the sun. He says they suit him.",
        "He keeps one in every land, guarded by geese. Somebody should fetch them.",
        "Your ticket is enclosed. Wear a scarf.   Aunt Olive",
    ]
    static let ending = [
        "The five rays went back where they belong, and the sun came up on time.",
        "Emperor Pavo now sells postcards at the station. They are quite good.",
        "Come home soon, or don't. There is always another train.   Aunt Olive",
    ]
    static let bonVoyage = "BON VOYAGE!"

    /// Fills in how to move and jump with whatever the player is holding.
    static func card(_ text: String, _ device: Controls.Device) -> String {
        let (move, jump, up, down, drop) = switch device {
        case .touch: ("the arrows", "the big button", "up", "down", "the down arrow")
        case .keys: ("the arrow keys", "space", "the up arrow", "the down arrow", "the down arrow with space")
        case .pad: ("the stick", "A", "up", "down", "down with A")
        }
        return text.replacingOccurrences(of: "{move}", with: move).replacingOccurrences(of: "{jump}", with: jump)
            .replacingOccurrences(of: "{up}", with: up).replacingOccurrences(of: "{down}", with: down).replacingOccurrences(of: "{drop}", with: drop).sentences
    }
}

import Foundation

extension String {
    /// Every sentence begins with a capital, also when a button's name comes first.
    var sentences: String {
        var out = "", start = true
        for c in self {
            out += start && c.isLetter ? c.uppercased() : String(c)
            if c.isLetter || c.isNumber { start = false } else if ".!?".contains(c) { start = true }
        }
        return out
    }
}
