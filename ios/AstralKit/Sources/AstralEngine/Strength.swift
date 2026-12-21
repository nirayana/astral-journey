// Port of backend/engine/strength.py: a transparent 0-100 strength index.

public struct Strength: Codable, Sendable, Hashable {
    public struct Component: Codable, Sendable, Hashable {
        public var key: String
        public var label: String
        public var value: Double
        public var weight: Int
        public var points: Double
        public var note: String
    }
    public struct Ranked: Codable, Sendable, Hashable, Identifiable {
        public var planet: String
        public var score: Double
        public var sign: String
        public var house: Int
        public var themes: String
        public var components: [Component]
        public var rank: Int
        public var best: [String]
        public var worst: [String]
        public var id: String { planet }
    }
    public struct Summary: Codable, Sendable, Hashable {
        public var planet: String
        public var score: Double
        public var why: [String]
        public var themes: String
    }
    public var method: String
    public var ranking: [Ranked]
    public var strongest: Summary
    public var weakest: Summary
}

public enum StrengthTables {
    static let weights = ["dignity": 30, "house": 15, "direction": 15, "bindus": 15,
                          "navamsha": 10, "motion": 10, "avastha": 5]
    static let combustPenalty = 10.0
    static let dignityScores: [(String, Double)] = [
        ("Exalted", 1.0), ("Moolatrikona", 0.85), ("Own Sign", 0.75), ("Great Friend", 0.65), ("Friend", 0.55),
        ("Neutral", 0.45), ("Great Enemy", 0.2), ("Enemy", 0.3), ("Debilitated", 0.05),
    ]
    static let houseScores: [Int: Double] = [1: 1.0, 4: 1.0, 7: 1.0, 10: 1.0, 5: 0.85, 9: 0.85,
                                             2: 0.65, 11: 0.65, 3: 0.5, 6: 0.2, 8: 0.2, 12: 0.2]
    static let avasthaScores = ["Bala": 0.25, "Kumara": 0.5, "Yuva": 1.0, "Vriddha": 0.5, "Mrita": 0.1]
    static let directionStrong = ["Jupiter": "asc", "Mercury": "asc", "Sun": "mc", "Mars": "mc",
                                  "Saturn": "desc", "Moon": "ic", "Venus": "ic"]
    static let directionNames = ["asc": "the Ascendant (east)", "mc": "the Midheaven (south)",
                                 "desc": "the Descendant (west)", "ic": "the Nadir (north)"]
    public static let themes = [
        "Sun": "vitality, confidence, authority and the father",
        "Moon": "the mind, emotions, comfort and the mother",
        "Mars": "energy, courage, drive and siblings",
        "Mercury": "intellect, speech, learning and trade",
        "Jupiter": "wisdom, teachers, children and good fortune",
        "Venus": "love, beauty, art and comfort",
        "Saturn": "discipline, work, endurance and time",
    ]
    static let houseKinds: [Int: String] = [
        1: "a kendra (angle)", 4: "a kendra (angle)", 7: "a kendra (angle)", 10: "a kendra (angle)",
        5: "a trikona (trine)", 9: "a trikona (trine)", 2: "a wealth house", 11: "a house of gains",
        3: "an upachaya (growth) house", 6: "a dusthana (difficult) house",
        8: "a dusthana (difficult) house", 12: "a dusthana (difficult) house",
    ]
}

/// Shortest angular distance between two longitudes.
func arcDistance(_ a: Double, _ b: Double) -> Double {
    let d = abs(pyMod(a - b, 360))
    return d > 180 ? 360 - d : d
}

func computeStrength(planets: [String: Planet], ascendant: Ascendant, mcLongitude: Double,
                     vargas: [String: VargaChart], ashtakavarga: Ashtakavarga) -> Strength {
    let asc = ascendant.longitude
    let cusps = ["asc": asc, "desc": pyMod(asc + 180, 360), "mc": pyMod(mcLongitude, 360),
                 "ic": pyMod(mcLongitude + 180, 360)]
    let d9 = vargas["D9"]?.placements ?? [:]
    let sunLon = planets["Sun"]!.longitude

    struct Scored { var planet: String; var score: Double; var sign: String; var house: Int; var components: [Strength.Component] }
    var results: [Scored] = []
    for name in Zodiac.classical {
        let p = planets[name]!
        var comps: [Strength.Component] = []
        func add(_ key: String, _ label: String, _ value: Double, _ note: String) {
            let w = StrengthTables.weights[key]!
            comps.append(.init(key: key, label: label, value: pyRound(value, 3), weight: w,
                               points: pyRound(value * Double(w), 1), note: note))
        }
        add("dignity", "Sign dignity",
            StrengthTables.dignityScores.first { p.dignity.hasPrefix($0.0) }?.1 ?? 0.45, p.dignity)
        add("house", "House placement", StrengthTables.houseScores[p.house]!,
            "\(p.house)\([1: "st", 2: "nd", 3: "rd"][p.house] ?? "th") house, \(StrengthTables.houseKinds[p.house]!)")

        let strongKey = StrengthTables.directionStrong[name]!
        let powerless = pyMod(cusps[strongKey]! + 180, 360)
        let direction = arcDistance(p.longitude, powerless) / 180
        add("direction", "Directional strength", direction,
            "\(pyRound(direction * 100))% of full Dig Bala; strongest near \(StrengthTables.directionNames[strongKey]!)")

        let bindus = ashtakavarga.bhinnashtakavarga[name]?.bySign[p.signIndex] ?? 4
        add("bindus", "Ashtakavarga bindus", Double(bindus) / 8, "\(bindus) of 8 bindus in \(p.sign)")

        let d9Sign = d9[name]?.signIndex ?? p.signIndex
        let nav: (Double, String)
        if d9Sign == Int(Dignity.exaltation[name]! / 30) {
            nav = (1.0, "exalted in the Navamsha")
        } else if d9Sign == p.signIndex {
            nav = (0.9, "vargottama (same sign in D1 and D9)")
        } else if Dignity.ownSigns[name]?.contains(d9Sign) == true {
            nav = (0.8, "own sign in the Navamsha")
        } else if d9Sign == Int(Dignity.debilitation[name]! / 30) {
            nav = (0.1, "debilitated in the Navamsha")
        } else {
            nav = (0.5, "an ordinary Navamsha")
        }
        add("navamsha", "Navamsha dignity", nav.0, nav.1)

        if name == "Moon" {
            let elong = pyMod(p.longitude - sunLon, 360)
            let light = elong <= 180 ? elong / 180 : (360 - elong) / 180
            add("motion", "Motion & light", light, "\(pyRound(light * 100))% lunar brightness (Paksha Bala)")
        } else if name == "Sun" {
            add("motion", "Motion & light", 0.6, "the Sun is always direct")
        } else if p.isRetrograde {
            add("motion", "Motion & light", 1.0, "retrograde, closest to Earth and brightest (Chesta Bala)")
        } else {
            add("motion", "Motion & light", 0.5, "direct motion")
        }

        let stage = String(p.avastha.split(separator: " ").first ?? "")
        add("avastha", "Age state", StrengthTables.avasthaScores[stage] ?? 0.5, p.avastha)

        var score = comps.reduce(0.0) { $0 + $1.points }
        if p.isCombust {
            score -= StrengthTables.combustPenalty
            comps.append(.init(key: "combust", label: "Combustion", value: 0, weight: 0,
                               points: -StrengthTables.combustPenalty,
                               note: "within the Sun's rays (\(pyFloatString(pyRound(arcDistance(p.longitude, sunLon), 1)))° away)"))
        }
        results.append(Scored(planet: name, score: pyRound(max(0, min(100, score)), 1), sign: p.sign, house: p.house,
                              components: comps))
    }

    let sorted = stableSorted(results, reverse: true) { $0.score }
    let ranking = sorted.enumerated().map { i, r -> Strength.Ranked in
        let ordered = stableSorted(r.components.filter { $0.key != "combust" }, reverse: true) { $0.value }
        let worst = Array(ordered.suffix(2).reversed()).map(\.note)
            + r.components.filter { $0.key == "combust" }.map(\.note)
        return .init(planet: r.planet, score: r.score, sign: r.sign, house: r.house,
                     themes: StrengthTables.themes[r.planet]!, components: r.components, rank: i + 1,
                     best: ordered.prefix(2).map(\.note), worst: worst)
    }
    let strongest = ranking.first!, weakest = ranking.last!
    return Strength(
        method: "Composite strength index (0-100) from dignity, house, Dig Bala, Ashtakavarga, Navamsha, motion and avastha. A readable proxy, not full Shadbala.",
        ranking: ranking,
        strongest: .init(planet: strongest.planet, score: strongest.score, why: strongest.best, themes: strongest.themes),
        weakest: .init(planet: weakest.planet, score: weakest.score, why: weakest.worst, themes: weakest.themes))
}
