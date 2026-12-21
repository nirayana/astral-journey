// Port of backend/engine/ashtakavarga.py.

public struct Ashtakavarga: Codable, Sendable, Hashable {
    public struct HousePoints: Codable, Sendable, Hashable {
        public var house: Int
        public var sign: String
        public var signIndex: Int
        public var points: Int
        public var strength: String
    }
    public struct Sarva: Codable, Sendable, Hashable {
        public var bySign: [Int]
        public var byHouse: [HousePoints]
        public var totalPoints: Int
        public var is337Valid: Bool
    }
    public struct Bhinna: Codable, Sendable, Hashable {
        public var bySign: [Int]
        public var totalPoints: Int
        public var trikonaReduced: [Int]
        public var matrix: [String: [Int]]
    }

    public var sarvashtakavarga: Sarva
    public var bhinnashtakavarga: [String: Bhinna]
    public var signNames: [String]
    public var planets: [String]
}

enum AshtakavargaRules {
    static let planets = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn"]
    static let contributors = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Lagna"]
    static let bindus: [String: [String: [Int]]] = [
        "Sun": ["Sun": [1, 2, 4, 7, 8, 9, 10, 11], "Moon": [3, 6, 10, 11], "Mars": [1, 2, 4, 7, 8, 9, 10, 11],
                "Mercury": [3, 5, 6, 9, 10, 11, 12], "Jupiter": [5, 6, 9, 11], "Venus": [6, 7, 12],
                "Saturn": [1, 2, 4, 7, 8, 9, 10, 11], "Lagna": [3, 4, 6, 10, 11, 12]],
        "Moon": ["Sun": [3, 6, 7, 8, 10, 11], "Moon": [1, 3, 6, 7, 10, 11], "Mars": [2, 3, 5, 6, 9, 10, 11],
                 "Mercury": [1, 3, 4, 5, 7, 8, 10, 11], "Jupiter": [1, 4, 7, 8, 10, 11, 12],
                 "Venus": [3, 4, 5, 7, 9, 10, 11], "Saturn": [3, 5, 6, 11], "Lagna": [3, 6, 10, 11]],
        "Mars": ["Sun": [3, 5, 6, 10, 11], "Moon": [3, 6, 11], "Mars": [1, 2, 4, 7, 8, 10, 11],
                 "Mercury": [3, 5, 6, 11], "Jupiter": [6, 10, 11, 12], "Venus": [6, 8, 11, 12],
                 "Saturn": [1, 4, 7, 8, 9, 10, 11], "Lagna": [1, 3, 6, 10, 11]],
        "Mercury": ["Sun": [5, 6, 9, 11, 12], "Moon": [2, 4, 6, 8, 10, 11], "Mars": [1, 2, 4, 7, 8, 9, 10, 11],
                    "Mercury": [1, 3, 5, 6, 9, 10, 11, 12], "Jupiter": [6, 8, 11, 12],
                    "Venus": [1, 2, 3, 4, 5, 8, 9, 11], "Saturn": [1, 2, 4, 7, 8, 9, 10, 11],
                    "Lagna": [1, 2, 4, 6, 8, 10, 11]],
        "Jupiter": ["Sun": [1, 2, 3, 4, 7, 8, 9, 10, 11], "Moon": [2, 5, 7, 9, 11], "Mars": [1, 2, 4, 7, 8, 10, 11],
                    "Mercury": [1, 2, 4, 5, 6, 9, 10, 11], "Jupiter": [1, 2, 3, 4, 7, 8, 10, 11],
                    "Venus": [2, 5, 6, 9, 10, 11], "Saturn": [3, 5, 6, 12], "Lagna": [1, 2, 4, 5, 6, 7, 9, 10, 11]],
        "Venus": ["Sun": [8, 11, 12], "Moon": [1, 2, 3, 4, 5, 8, 9, 11, 12], "Mars": [3, 5, 6, 9, 11, 12],
                  "Mercury": [3, 5, 6, 9, 11], "Jupiter": [5, 8, 9, 10, 11], "Venus": [1, 2, 3, 4, 5, 8, 9, 10, 11],
                  "Saturn": [3, 4, 5, 8, 9, 10, 11], "Lagna": [1, 2, 3, 4, 5, 8, 9, 11]],
        "Saturn": ["Sun": [1, 2, 4, 7, 8, 10, 11], "Moon": [3, 6, 11], "Mars": [3, 5, 6, 10, 11, 12],
                   "Mercury": [6, 8, 9, 10, 11, 12], "Jupiter": [5, 6, 11, 12], "Venus": [6, 11, 12],
                   "Saturn": [3, 5, 6, 11], "Lagna": [1, 3, 4, 6, 10, 11]],
    ]
    static let trinalGroups = [[0, 4, 8], [1, 5, 9], [2, 6, 10], [3, 7, 11]]
}

func computeAshtakavarga(ascendantSign: Int, planets: [String: Planet]) -> Ashtakavarga {
    var positions = ["Lagna": ascendantSign]
    for p in AshtakavargaRules.planets { positions[p] = planets[p]?.signIndex }
    var sav = [Int](repeating: 0, count: 12)
    var tables: [String: Ashtakavarga.Bhinna] = [:]
    for planet in AshtakavargaRules.planets {
        var matrix: [String: [Int]] = [:]
        var totals = [Int](repeating: 0, count: 12)
        let rules = AshtakavargaRules.bindus[planet]!
        for contributor in AshtakavargaRules.contributors {
            var row = [Int](repeating: 0, count: 12)
            let source = positions[contributor] ?? 0
            for h in rules[contributor] ?? [] {
                let target = (source + h - 1) % 12
                row[target] = 1
                totals[target] += 1
                sav[target] += 1
            }
            matrix[contributor] = row
        }
        var reduced = totals
        for group in AshtakavargaRules.trinalGroups {
            let least = group.map { reduced[$0] }.min()!
            for i in group { reduced[i] -= least }
        }
        tables[planet] = .init(bySign: totals, totalPoints: totals.reduce(0, +), trikonaReduced: reduced,
                               matrix: matrix)
    }
    let byHouse = (1...12).map { h -> Ashtakavarga.HousePoints in
        let s = (ascendantSign + h - 1) % 12
        let pts = sav[s]
        return .init(house: h, sign: Zodiac.signs[s], signIndex: s, points: pts,
                     strength: pts >= 28 ? "Strong" : pts >= 25 ? "Moderate" : "Weak")
    }
    let total = sav.reduce(0, +)
    return Ashtakavarga(
        sarvashtakavarga: .init(bySign: sav, byHouse: byHouse, totalPoints: total, is337Valid: total == 337),
        bhinnashtakavarga: tables, signNames: Zodiac.signs, planets: AshtakavargaRules.planets)
}
