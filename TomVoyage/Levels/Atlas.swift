/// The places Tom visits. Each has its own posters, creatures and music.
enum Realm: Int, CaseIterable {
    case coral, ember, mist, hush, sol, palace

    var name: String {
        switch self {
        case .coral: "Coral Bay"
        case .ember: "Ember Canyon"
        case .mist: "Mistwood"
        case .hush: "Mount Hush"
        case .sol: "Sands of Sol"
        case .palace: "Peacock Palace"
        }
    }

    var levels: [Level] { Atlas.levels.filter { $0.realm == self } }
}

/// How a level looks, apart from its realm: the time of day, or a place under a roof.
enum Mood { case day, dusk, cave, night }

struct Level {
    let id: Int
    let realm: Realm
    let name: String
    let mood: Mood
    /// Only what is close to Tom can be seen.
    let dark: Bool
    let map: LevelMap
    /// Aunt Olive's postcards, in the order their ? signs appear: from left to right, and in a tall level from below.
    let cards: [String]
}

/// Every level, in the order Tom travels: ten in each land, then the palace. Each is drawn in its own file.
enum Atlas {
    static let levels: [Level] = {
        let all = [
            lowTide, promenade, longPier, shipwreck, harbourLights, lagoon, bigWheel, smugglers, regatta,
            lighthouse,
            dustRoad, armadilloFlats, vulturePass, oldMine, highMesa, geysers, bellFoundry, rollingStones, chimney,
            furnace,
            aboveClouds, toadHollow, capToCap, canopy, fireflyNight, oldMill, brambleWind, lanternWalk, greatPine,
            blueGrotto,
            thinIce, snowballSlope, cableCar, frozenFalls, crystalCave, iceFishers, gooseBarracks, toboggan,
            avalanche, nightClimb,
            caravanRoad, bazaar, oasis, flyingCarpet, sunStairs, hallOfKeys, sundial, moonlitDunes, sandstorm,
            buriedCourt,
            peacockPalace,
        ]
        return all.enumerated().map { i, l in
            Level(id: i, realm: l.realm, name: l.name, mood: l.mood, dark: l.dark, map: l.map, cards: l.cards)
        }
    }()

    static func level(_ realm: Realm, _ name: String, _ mood: Mood = .day, tall: Bool = false, dark: Bool = false,
                      cards: [String], _ screens: [String]) -> Level {
        Level(id: 0, realm: realm, name: name, mood: mood, dark: dark,
              map: LevelMap(screens, tall: tall, icy: realm == .hush, beyond: tall || realm == .palace ? 0 : 9), cards: cards)
    }
}
