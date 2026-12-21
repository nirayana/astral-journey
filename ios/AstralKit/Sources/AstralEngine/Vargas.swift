// Port of backend/engine/vargas.py (Shodashvarga) and chalit.py (Bhava Chalit).

public struct VargaChart: Codable, Sendable, Hashable {
    public struct House: Codable, Sendable, Hashable {
        public var signIndex: Int
        public var sign: String
        public var planets: [String]
    }
    public struct Placement: Codable, Sendable, Hashable {
        public var signIndex: Int
        public var sign: String
        public var house: Int
        public var isRetrograde: Bool?
        public var isCombust: Bool?
    }

    public var code: String
    public var title: String
    public var description: String
    /// Keyed "1" … "12".
    public var houses: [String: House]
    public var placements: [String: Placement]
    public var ascendantSignIndex: Int
    public var ascendantSign: String

    public func house(_ n: Int) -> House { houses[String(n)]! }
}

public enum Varga {
    public static let codes = ["D1", "D2", "D3", "D4", "D7", "D9", "D10", "D12", "D16", "D20",
                               "D24", "D27", "D30", "D40", "D45", "D60"]
    public static let names: [String: (title: String, meaning: String)] = [
        "D1": ("Rashi", "Physical Body & General Life"),
        "D2": ("Hora", "Wealth & Financial Prosperity"),
        "D3": ("Drekkana", "Siblings, Courage & Energy"),
        "D4": ("Chaturthamsha", "Destiny, Fortune & Immovable Property"),
        "D7": ("Saptamsha", "Children & Progeny"),
        "D9": ("Navamsha", "Spouse, Dharma & Soul Potential"),
        "D10": ("Dashamsha", "Career, Profession & Social Status"),
        "D12": ("Dwadasamsha", "Parents, Lineage & Past Heritage"),
        "D16": ("Shodashamsha", "Vehicles, Conveyances & Inner Happiness"),
        "D20": ("Vimshamsha", "Spiritual Evolution & Worship"),
        "D24": ("Chaturvimshamsha", "Learning, Knowledge & Intellect"),
        "D27": ("Saptavimshamsha", "Inherent Strengths & Weaknesses"),
        "D30": ("Trimshamsha", "Misfortunes, Arishta & Adversities"),
        "D40": ("Khavedamsha", "Auspicious & Inauspicious Results"),
        "D45": ("Akshavedamsha", "General Character & Moral Standing"),
        "D60": ("Shashtiamsha", "Past Life Karma & Root Causes"),
    ]

    /// Sign index (0-11) of a longitude in a divisional chart.
    public static func sign(_ longitude: Double, _ code: String) -> Int {
        let lon = pyMod(longitude, 360)
        let s = Int(lon / 30)
        let deg = pyMod(lon, 30)
        let odd = s % 2 == 0
        func step(_ size: Double, _ cap: Int) -> Int { min(Int(deg / size), cap) }
        switch code.uppercased() {
        case "D1": return s
        case "D2": return odd ? (deg < 15 ? 4 : 3) : (deg < 15 ? 3 : 4)
        case "D3": return (s + [0, 4, 8][step(10, 2)]) % 12
        case "D4": return (s + step(7.5, 3) * 3) % 12
        case "D7": return ((odd ? s : (s + 6) % 12) + step(30.0 / 7.0, 6)) % 12
        case "D9": return ([0, 9, 6, 3][s % 4] + step(30.0 / 9.0, 8)) % 12
        case "D10": return ((odd ? s : (s + 8) % 12) + step(3, 9)) % 12
        case "D12": return (s + step(2.5, 11)) % 12
        case "D16": return ([0, 4, 8][s % 3] + step(30.0 / 16.0, 15)) % 12
        case "D20": return ([0, 8, 4][s % 3] + step(1.5, 19)) % 12
        case "D24": return ((odd ? 4 : 3) + step(1.25, 23)) % 12
        case "D27": return ([0, 3, 6, 9][s % 4] + step(30.0 / 27.0, 26)) % 12
        case "D30":
            if odd {
                if deg < 5 { return 0 }
                if deg < 10 { return 10 }
                if deg < 18 { return 8 }
                if deg < 25 { return 2 }
                return 6
            }
            if deg < 5 { return 1 }
            if deg < 12 { return 5 }
            if deg < 20 { return 11 }
            if deg < 25 { return 9 }
            return 7
        case "D40": return ((odd ? 0 : 6) + step(0.75, 39)) % 12
        case "D45": return ([0, 4, 8][s % 3] + step(30.0 / 45.0, 44)) % 12
        case "D60": return (s + step(0.5, 59)) % 12
        default: return s
        }
    }
}

func computeAllVargas(ascendant: Ascendant, planets: [String: Planet]) -> [String: VargaChart] {
    var result: [String: VargaChart] = [:]
    for code in Varga.codes {
        let ascSign = Varga.sign(ascendant.longitude, code)
        var houses: [String: VargaChart.House] = [:]
        for h in 1...12 {
            let s = (ascSign + h - 1) % 12
            houses[String(h)] = .init(signIndex: s, sign: Zodiac.signs[s], planets: [])
        }
        var placements: [String: VargaChart.Placement] = [
            "Ascendant": .init(signIndex: ascSign, sign: Zodiac.signs[ascSign], house: 1),
        ]
        for name in Zodiac.bodies {
            guard let p = planets[name] else { continue }
            let s = Varga.sign(p.longitude, code)
            let house = pyMod(s - ascSign, 12) + 1
            placements[name] = .init(signIndex: s, sign: Zodiac.signs[s], house: house,
                                     isRetrograde: p.isRetrograde, isCombust: p.isCombust)
            houses[String(house)]!.planets.append(name)
        }
        let names = Varga.names[code]!
        result[code] = VargaChart(code: code, title: names.title, description: names.meaning, houses: houses,
                                  placements: placements, ascendantSignIndex: ascSign,
                                  ascendantSign: Zodiac.signs[ascSign])
    }
    return result
}

// MARK: - Bhava Chalit

public struct Chalit: Codable, Sendable, Hashable {
    public struct Bhava: Codable, Sendable, Hashable {
        public var house: Int
        public var startDeg: Double
        public var startSign: String
        public var startDms: String
        public var midDeg: Double
        public var midSign: String
        public var midDms: String
        public var endDeg: Double
        public var endSign: String
        public var endDms: String
        public var planets: [String]
    }
    public struct PlanetChalit: Codable, Sendable, Hashable {
        public var chalitHouse: Int
        public var rashiHouse: Int
        public var isShifted: Bool
    }
    public var bhavas: [Bhava]
    public var planetChalit: [String: PlanetChalit]
}

func computeBhavaChalit(lagnaDeg: Double, mcDeg: Double, planets: [String: Planet]) -> Chalit {
    func forward(_ a: Double, _ b: Double) -> Double { pyMod(b - a, 360) }
    func midpoint(_ a: Double, _ b: Double) -> Double { pyMod(a + forward(a, b) / 2, 360) }

    let lagna = pyMod(lagnaDeg, 360)
    let mc = pyMod(mcDeg, 360)
    var m = [Double](repeating: 0, count: 12)
    m[9] = mc
    m[0] = lagna
    m[3] = pyMod(mc + 180, 360)
    m[6] = pyMod(lagna + 180, 360)
    let step10to1 = forward(mc, lagna) / 3
    m[10] = pyMod(mc + step10to1, 360)
    m[11] = pyMod(mc + 2 * step10to1, 360)
    let step1to4 = forward(lagna, m[3]) / 3
    m[1] = pyMod(lagna + step1to4, 360)
    m[2] = pyMod(lagna + 2 * step1to4, 360)
    m[4] = pyMod(m[10] + 180, 360)
    m[5] = pyMod(m[11] + 180, 360)
    m[7] = pyMod(m[1] + 180, 360)
    m[8] = pyMod(m[2] + 180, 360)

    let sandhis = (0..<12).map { midpoint(m[pyMod($0 - 1, 12)], m[$0]) }
    var bhavas = (0..<12).map { i -> Chalit.Bhava in
        let start = sandhis[i], mid = m[i], end = sandhis[(i + 1) % 12]
        return .init(house: i + 1,
                     startDeg: start, startSign: Zodiac.signs[Int(start / 30)], startDms: formatDMS(pyMod(start, 30)),
                     midDeg: mid, midSign: Zodiac.signs[Int(mid / 30)], midDms: formatDMS(pyMod(mid, 30)),
                     endDeg: end, endSign: Zodiac.signs[Int(end / 30)], endDms: formatDMS(pyMod(end, 30)),
                     planets: [])
    }
    var placed: [String: Chalit.PlanetChalit] = [:]
    for name in Zodiac.bodies {
        guard let p = planets[name] else { continue }
        var house = 1
        for i in 0..<12 where forward(sandhis[i], p.longitude) < forward(sandhis[i], sandhis[(i + 1) % 12]) {
            house = i + 1
            break
        }
        bhavas[house - 1].planets.append(name)
        placed[name] = .init(chalitHouse: house, rashiHouse: p.house, isShifted: house != p.house)
    }
    return Chalit(bhavas: bhavas, planetChalit: placed)
}
