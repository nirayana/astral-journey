// Houses in two layers that are never added together. Bala, how strongly a house can deliver:
// Raman's Bhava Bala (Graha and Bhava Balas, ch. IX), the lord's full Shadbala plus Bhava Dig
// Bala plus Bhava Drishti Bala on the Sripati bhava madhya. Phala, what kind of delivery: the
// Ashtakavarga bindus, who sits in and aspects the house by sign, where its lord sits from it,
// and each planet's functional role. A strong 12th is a 12th whose matters come through
// strongly, not a good 12th. Swift only: there is no Python counterpart to match.

public struct HouseStrength: Codable, Sendable, Hashable {
    /// A planet touching a house, by occupying it or by aspect (drishti).
    public struct Influence: Codable, Sendable, Hashable {
        public var planet: String
        /// 0 for occupying; otherwise the aspect counted from the planet, such as 7 or 4.
        public var aspect: Int
        /// What is true of this planet here, each fact on its own: own lord, natural nature (with
        /// the reason for the Moon and Mercury), role for the Ascendant. Deliberately no net sign.
        public var facts: [String]
        public var note: String
    }
    public struct House: Codable, Sendable, Hashable, Identifiable {
        public var house: Int
        public var sign: String
        public var signIndex: Int
        public var lord: String
        public var lordHouse: Int
        /// Where the lord sits counted from this house (bhavat bhavam); 6, 8 and 12 strain it.
        public var lordFromHouse: Int
        public var bindus: Int
        /// Delivery: planets in and aspecting the house by sign. Not part of the Bala.
        public var influences: [Influence]
        /// Delivery facts about the house itself: bindus, where its lord sits from it, strong
        /// malefics 3rd, 6th or 11th from it (Phaladeepika XV.7). Never summed.
        public var facts: [String]
        /// Bala: Bhavadhipati, Dig and Drishti, in virupas.
        public var components: [Strength.Component]
        /// Bhava Bala in rupas.
        public var rupas: Double
        public var rank: Int
        public var themes: String
        public var id: Int { house }
    }
    public struct Role: Codable, Sendable, Hashable, Identifiable {
        public var planet: String
        /// "Lagna lord", "Yogakaraka", "Functional benefic", "Functional malefic" or "Neutral".
        public var role: String
        public var owns: [Int]
        /// Lord of the 2nd or 7th house.
        public var maraka: Bool
        public var id: String { planet }
    }
    public var method: String
    public var houses: [House]
    public var roles: [Role]
}

public enum HouseTables {
    public static let themes = [
        "self, body and direction", "wealth, speech and family", "courage, effort and siblings",
        "home, mother and inner peace", "children, creativity and intellect", "health, work and rivals",
        "partnership, contracts and dealings with others", "change, depth and shared resources",
        "fortune, teachers and belief", "career and standing", "gains, friends and networks",
        "expense, loss, retreat, sleep and foreign lands",
    ]
    static let grahas = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu"]
    static let naturalMalefics: Set<String> = ["Sun", "Mars", "Saturn", "Rahu", "Ketu"]
    /// Aspects beyond the 7th, counted from the planet's own house.
    static let specialAspects = ["Mars": [4, 8], "Jupiter": [5, 9], "Saturn": [3, 10], "Rahu": [5, 9]]
    /// Whole-sign display/delivery convention, distinct from numerical sputa Drishti Bala.
    /// Count forward in zodiac order with the occupied sign as 1. Node traditions differ:
    /// this app shows Rahu's 5th, 7th and 9th aspects and does not assign aspects to Ketu.
    public static func signAspectOffsets(_ planet: String) -> [Int] {
        guard grahas.contains(planet), planet != "Ketu" else { return [] }
        return ([7] + (specialAspects[planet] ?? [])).sorted()
    }
    static let kendras: Set<Int> = [1, 4, 7, 10]
    static let trikonas: Set<Int> = [1, 5, 9]
    static let dusthanas: Set<Int> = [6, 8, 12]
    /// Counted from a house, where strong malefics advance it (Phaladeepika XV.7).
    static let advancing: Set<Int> = [3, 6, 11]
    static let ordinals = [0: "", 3: "3rd", 4: "4th", 5: "5th", 7: "7th", 8: "8th", 9: "9th", 10: "10th"]

    /// The house in which a sign's nature is at home (Bhava Dig Bala): human signs in the 1st,
    /// water signs in the 4th, Scorpio in the 7th, four-footed signs in the 10th. Sagittarius
    /// and Capricorn change nature at 15 degrees.
    static func strongHouse(sign: Int, degree: Double) -> Int {
        switch sign {
        case 2, 5, 6, 10: return 1
        case 3, 11: return 4
        case 7: return 7
        case 8: return degree < 15 ? 1 : 10
        case 9: return degree < 15 ? 10 : 4
        default: return 10
        }
    }
}

/// Natural nature as BPHS defines it (3.10-11): Jupiter, Venus, the waxing Moon and Mercury are
/// benefics; the Sun, Mars, Saturn, Rahu, Ketu and the waning Moon are malefics, and Mercury turns
/// malefic when it shares a sign with any of them.
func naturalBenefic(_ planet: String, in k: Kundli) -> Bool {
    switch planet {
    case "Jupiter", "Venus": return true
    case "Moon": return pyMod(k.planet("Moon").longitude - k.planet("Sun").longitude, 360) < 180
    case "Mercury":
        let sign = k.planet("Mercury").signIndex
        return !["Sun", "Mars", "Saturn", "Rahu", "Ketu"].contains { k.planets[$0]?.signIndex == sign }
    default: return false
    }
}

/// The Moon's distance from the Sun either way, 0 to 180 degrees.
func moonSunDistance(_ k: Kundli) -> Double {
    let e = pyMod(k.planet("Moon").longitude - k.planet("Sun").longitude, 360)
    return min(e, 360 - e)
}

/// A kshina (weak) Moon: within 72 degrees of the Sun, either side, roughly from the 10th tithi of
/// the dark half to the 6th of the bright half. Parashari practice counts it a malefic (BPHS 3.10-11
/// with its commentators; DECISIONS 2026-12-17). Used for what the reading and the house view say
/// about the Moon; Shadbala and Bhava Bala keep the waxing/waning convention they were verified with.
func moonIsKshina(_ k: Kundli) -> Bool { moonSunDistance(k) < 72 }

/// Natural nature for what is said about a planet: as `naturalBenefic`, except that the Moon is a
/// benefic only when it is not kshina.
func statedBenefic(_ planet: String, in k: Kundli) -> Bool {
    planet == "Moon" ? !moonIsKshina(k) : naturalBenefic(planet, in: k)
}

func computeHouseStrength(_ k: Kundli, shadbala: Shadbala) -> HouseStrength {
    let asc = k.ascendant.signIndex
    let planets = k.planets
    func houseOf(_ name: String) -> Int { planets[name]?.house ?? 0 }

    // Functional roles, by the houses each planet rules from this Ascendant.
    var owned: [String: [Int]] = [:]
    for h in 1...12 { owned[Zodiac.lords[(asc + h - 1) % 12], default: []].append(h) }
    let roles: [HouseStrength.Role] = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn"].map { p in
        let h = Set(owned[p] ?? [])
        let role: String
        if h.contains(1) {
            role = "Lagna lord"
        } else if !h.isDisjoint(with: [4, 7, 10]) && !h.isDisjoint(with: [5, 9]) {
            role = "Yogakaraka"
        } else if !h.isDisjoint(with: [5, 9]) {
            role = "Functional benefic"
        } else if !h.isDisjoint(with: [3, 6, 11]) || (h.contains(8) && p != "Sun" && p != "Moon") {
            role = "Functional malefic"
        } else {
            role = "Neutral"
        }
        return .init(planet: p, role: role, owns: (owned[p] ?? []).sorted(), maraka: !h.isDisjoint(with: [2, 7]))
    }
    let roleOf = Dictionary(uniqueKeysWithValues: roles.map { ($0.planet, $0.role) })

    func benefic(_ planet: String) -> Bool { statedBenefic(planet, in: k) }
    /// The facts about a planet touching a house, kept apart rather than netted into a sign.
    func facts(_ p: String, lord: String) -> [String] {
        var out: [String] = []
        if p == lord { out.append("its own lord") }
        let nature = benefic(p) ? "benefic" : "malefic"
        switch p {
        case "Moon":
            out.append((moonIsKshina(k) ? "kshina, " : "bright, ") + nature)
        case "Mercury" where nature == "malefic": out.append("malefic, joined by a malefic")
        case "Rahu", "Ketu": out.append("node, malefic")
        default: out.append(nature)
        }
        if let role = roleOf[p], role != "Neutral" {
            let rules = (owned[p] ?? []).sorted().map(ordinalHouse).joined(separator: " and ")
            out.append(role == "Lagna lord" || role == "Yogakaraka" ? "your \(role.lowercased())" : "\(role.lowercased()), rules the \(rules)")
        }
        if let r = roles.first(where: { $0.planet == p }), r.maraka, roleOf[p] != "Lagna lord" { out.append("maraka") }
        return out
    }

    // Bhava Drishti natures (Raman): Mercury counts as a full benefic here, and Jupiter's and
    // Mercury's aspects count in full where the others count a quarter.
    let waxing = pyMod(k.planet("Moon").longitude - k.planet("Sun").longitude, 360) < 180
    func drishtiSign(_ p: String) -> Double {
        switch p {
        case "Jupiter", "Venus", "Mercury": 1
        case "Moon": waxing ? 1 : -1
        default: -1
        }
    }
    let bhavas = Dictionary(uniqueKeysWithValues: k.chalit.bhavas.map { ($0.house, $0) })

    var houses: [HouseStrength.House] = (1...12).map { (h: Int) -> HouseStrength.House in
        let sign = (asc + h - 1) % 12
        let lord = Zodiac.lords[sign]
        let lordHouse = houseOf(lord)

        var influences: [HouseStrength.Influence] = []
        for p in HouseTables.grahas {
            let from = houseOf(p)
            guard from > 0 else { continue }
            let count = pyMod(h - from, 12) + 1           // this house, counted from the planet
            let kind: Int? = count == 1 ? 0 : HouseTables.signAspectOffsets(p).first { $0 == count }
            guard let kind else { continue }
            let said = facts(p, lord: lord)
            let how = kind == 0 ? "in it" : "\(HouseTables.ordinals[kind]!) aspect"
            influences.append(.init(planet: p, aspect: kind, facts: said, note: "\(p), \(how): \(said.joined(separator: ", "))"))
        }
        var houseFacts: [String] = []
        let fromHouse = pyMod(lordHouse - h, 12) + 1
        houseFacts.append(fromHouse == 1 ? "\(lord), its lord, is in it"
            : "\(lord), its lord, sits \(ordinal(fromHouse)) from here" + ([6, 8, 12].contains(fromHouse) ? " (a 6-8-12 placement)" : ""))
        for p in ShadbalaTables.planets where !benefic(p) && (shadbala.planet(p)?.ratio ?? 0) >= 1 {
            let n = pyMod(houseOf(p) - h, 12) + 1
            if HouseTables.advancing.contains(n) {
                houseFacts.append("\(p), a strong malefic, \(ordinal(n)) from here (Phaladeepika XV.7)")
            }
        }

        // Bala, on the Sripati bhava madhya.
        let madhya = bhavas[h]!.midDeg
        let madhyaSign = Int(pyMod(madhya, 360) / 30)
        let madhyaLord = Zodiac.lords[madhyaSign]
        let pinda = shadbala.planet(madhyaLord)?.total ?? 0
        let distance = abs(pyMod(h - HouseTables.strongHouse(sign: madhyaSign, degree: pyMod(madhya, 30)) + 6, 12) - 6)
        let dig = Double(60 - 10 * distance)
        var rays: [(String, Double)] = []
        for p in ShadbalaTables.planets {
            let raw = ShadbalaTables.aspect(pyMod(madhya - k.planet(p).longitude, 360), from: p)
            let coefficient = p == "Jupiter" || p == "Mercury" ? 1.0 : 0.25
            if raw > 0 { rays.append((p, drishtiSign(p) * coefficient * raw)) }
        }
        let drishti = rays.reduce(0) { $0 + $1.1 }
        let comps: [Strength.Component] = [
            .init(key: "lord", label: "Lord", value: pyRound(pinda, 2), weight: 0, points: pyRound(pinda, 1),
                  note: String(format: "%@'s Shadbala, %.2f rupas", madhyaLord, pinda / 60)),
            .init(key: "dig", label: "Direction", value: dig, weight: 0, points: dig,
                  note: distance == 0 ? "\(Zodiac.signs[madhyaSign]) is at home here"
                      : "\(Zodiac.signs[madhyaSign]) is \(distance) house\(distance == 1 ? "" : "s") from where it is at home"),
            .init(key: "drishti", label: "Aspects", value: pyRound(drishti, 2), weight: 0, points: pyRound(drishti, 1),
                  note: rays.filter { abs($0.1) >= 1 }.sorted { abs($0.1) > abs($1.1) }
                      .map { String(format: "%@ %+.0f", $0.0, $0.1) }.joined(separator: " · ")),
        ]

        let bindus = k.ashtakavarga.sarvashtakavarga.byHouse.first { $0.house == h }?.points ?? 28
        houseFacts.insert("\(bindus) bindus (28 is average)", at: 0)
        return .init(house: h, sign: Zodiac.signs[sign], signIndex: sign, lord: lord, lordHouse: lordHouse,
                     lordFromHouse: fromHouse, bindus: bindus, influences: influences, facts: houseFacts,
                     components: comps, rupas: pyRound((pinda + dig + drishti) / 60, 2), rank: 0,
                     themes: HouseTables.themes[h - 1])
    }
    let order = houses.indices.sorted { houses[$0].rupas > houses[$1].rupas }
    for (rank, i) in order.enumerated() { houses[i].rank = rank + 1 }

    return HouseStrength(
        method: """
            Bhava Bala per Raman (Graha and Bhava Balas, ch. IX): the Shadbala of the lord of the sign \
            holding the Sripati bhava madhya, plus Bhava Dig Bala (60 less 10 per house from where the \
            sign's nature is strongest), plus Bhava Drishti Bala (sputa drishti on the madhya with \
            special aspects; Jupiter and Mercury in full, the rest a quarter; benefics add, malefics \
            subtract). In rupas, ranked within the chart. Bindus, sign-based occupants and aspects, and \
            the lord's place from the house describe delivery and are never added in. Sign-based node convention: \
            Rahu's 5th, 7th and 9th aspects counted forward; Ketu aspects are not assigned. Traditions differ.
            """,
        houses: houses, roles: roles)
}

private func ordinalHouse(_ n: Int) -> String { ordinal(n) }

private func ordinal(_ n: Int) -> String {
    let suffix = (n % 100 >= 11 && n % 100 <= 13) ? "th" : (n % 10 == 1 ? "st" : n % 10 == 2 ? "nd" : n % 10 == 3 ? "rd" : "th")
    return "\(n)\(suffix)"
}
