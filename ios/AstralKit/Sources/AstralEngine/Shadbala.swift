import Foundation

// Shadbala: the six classical sources of a planet's strength (BPHS ch. 27), in virupas
// (60 virupas = 1 rupa). A planet is judged against its own required minimum, so the ratio, not
// the raw total, says whether it is strong. Swift only: there is no Python counterpart.

public struct Shadbala: Codable, Sendable, Hashable {
    public struct Planet: Codable, Sendable, Hashable, Identifiable {
        public var planet: String
        /// Every sub-component in virupas: uchcha, saptavargaja, ojayugma, kendradi, drekkana,
        /// nathonnata, paksha, tribhaga, abda, masa, vara, hora, ayana, yuddha.
        public var parts: [String: Double]
        public var sthana: Double
        public var dig: Double
        public var kala: Double
        public var chesta: Double
        public var naisargika: Double
        public var drik: Double
        public var total: Double
        public var rupas: Double
        /// The minimum a planet needs to be called strong, in rupas.
        public var required: Double
        public var ratio: Double
        public var rank: Int
        public var id: String { planet }
    }
    public var planets: [Planet]
    public var method: String
    /// Where the required minimums come from; sources differ (some give the Sun 300, not 390).
    public var requiredSource = "BPHS: Sun 390, Moon 360, Mars 300, Mercury 420, Jupiter 390, Venus 330, Saturn 300 virupas"

    public func planet(_ name: String) -> Planet? { planets.first { $0.planet == name } }
}

enum ShadbalaTables {
    static let planets = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn"]
    static let naisargika = ["Sun": 60.0, "Moon": 51.43, "Venus": 42.86, "Jupiter": 34.29,
                             "Mercury": 25.71, "Mars": 17.14, "Saturn": 8.57]
    static let required = ["Sun": 6.5, "Moon": 6.0, "Mars": 5.0, "Mercury": 7.0, "Jupiter": 6.5,
                           "Venus": 5.5, "Saturn": 5.0]
    /// Saptavargaja: the seven vargas and the virupas for each relationship with the sign's lord
    /// (compound friendship, -2 to 2). Moolatrikona 45 and own sign 30 come first.
    static let vargas = ["D1", "D2", "D3", "D7", "D9", "D12", "D30"]
    static let relation: [Int: Double] = [2: 20, 1: 15, 0: 10, -1: 4, -2: 2]
    /// The house whose cusp gives full directional strength.
    static let digHouse = ["Sun": 10, "Mars": 10, "Jupiter": 1, "Mercury": 1, "Saturn": 7, "Moon": 4, "Venus": 4]
    /// Drekkana Bala: male planets in the first decanate, neuter in the second, female in the third.
    static let drekkana = ["Sun": 0, "Mars": 0, "Jupiter": 0, "Mercury": 1, "Saturn": 1, "Moon": 2, "Venus": 2]
    static let dayStrong: Set<String> = ["Sun", "Jupiter", "Venus"]
    /// Mean longitudes of date, degrees: L0 + L1 T + L2 T^2 (Meeus, Astronomical Algorithms, 31.A).
    static let mean: [String: (Double, Double, Double)] = [
        "Mercury": (252.250906, 149474.0722491, 0.00030350),
        "Venus": (181.979801, 58519.2130302, 0.00031014),
        "Earth": (100.466457, 36000.7698278, 0.00030322),
        "Mars": (355.433000, 19141.6964471, 0.00031052),
        "Jupiter": (34.351519, 3036.3027748, 0.00022330),
        "Saturn": (50.077444, 1223.5110686, 0.00051908),
    ]
    /// Day zero of the ahargana: Friday 18 February 3102 BCE (Julian), the first day of Kali Yuga,
    /// as a civil day number (floor(JD + 0.5)). Counted in Vedic days. PyJHora's year and month
    /// lords equal this count started 13 days late (78 of 80 lords on 40 random charts), the size
    /// of the 20th-century Julian-Gregorian gap; we keep the true count.
    static let kaliEpochDay = 588466
    /// The Surya Siddhanta's obliquity, which the Ayana Bala scale (24 +/- declination) / 48 assumes.
    static let obliquity = 24.0

    /// Sputa Drishti: aspect strength in virupas by the angle from the aspecting planet.
    static func aspect(_ d: Double, from planet: String) -> Double {
        var v: Double
        switch d {
        case 30..<60: v = (d - 30) / 2
        case 60..<90: v = d - 60 + 15
        case 90..<120: v = (120 - d) / 2 + 30
        case 120..<150: v = 150 - d
        case 150..<180: v = (d - 150) * 2
        case 180..<300: v = (300 - d) / 2
        default: v = 0
        }
        switch planet {   // full special aspects
        case "Saturn" where (60..<90).contains(d) || (270..<300).contains(d): v += 45
        case "Jupiter" where (120..<150).contains(d) || (240..<270).contains(d): v += 30
        case "Mars" where (90..<120).contains(d) || (210..<240).contains(d): v += 15
        default: break
        }
        return v
    }
}

func computeShadbala(_ k: Kundli) -> Shadbala {
    let names = ShadbalaTables.planets
    let jd = k.julianDay
    let lat = k.birthInput.lat, lon = k.birthInput.lon
    let p = k.planets
    func long(_ n: String) -> Double { p[n]!.longitude }
    func arc(_ a: Double, _ b: Double) -> Double { let d = pyMod(a - b, 360); return d > 180 ? 360 - d : d }

    // Compound friendship (natural + temporary), from the rasi chart.
    func compound(_ a: String, _ b: String) -> Int {
        let n = pyMod(p[b]!.signIndex - p[a]!.signIndex, 12) + 1
        return Dignity.friendship(a, b) + ([2, 3, 4, 10, 11, 12].contains(n) ? 1 : -1)
    }
    let elongation = pyMod(long("Moon") - long("Sun"), 360)
    let light = elongation > 180 ? 360 - elongation : elongation          // 0 new moon ... 180 full
    func benefic(_ n: String) -> Bool { naturalBenefic(n, in: k) }

    // The day's frame: the sunrise before birth, that day's sunset and the next sunrise.
    func sun(_ event: Int32, after t: Double) -> Double? {
        Sky.riseTrans(t, Sky.sun, event, lat: lat, lon: lon).flatMap { $0 > 0 ? $0 : nil }
    }
    var rise: Double, set: Double, nextRise: Double
    if let r = sun(Sky.calcRise, after: jd - 1), let s = sun(Sky.calcSet, after: r), let n = sun(Sky.calcRise, after: s) {
        (rise, set, nextRise) = (r, s, n)
    } else {   // polar day or night: local mean time, 6 to 18
        let hours = pyMod((jd + 0.5) * 24 + lon / 15, 24)
        rise = jd - (hours - 6) / 24 - (hours < 6 ? 1 : 0)
        (set, nextRise) = (rise + 0.5, rise + 1)
    }
    let isDay = jd < set

    // Kala Bala inputs shared by every planet.
    let unnata = isDay ? max(0, 12 - abs(jd - (rise + set) / 2) * 24) : min(12, abs(jd - (set + nextRise) / 2) * 24)
    let tribhagaLord: String = isDay
        ? ["Mercury", "Sun", "Saturn"][min(2, Int((jd - rise) / (set - rise) * 3))]
        : ["Moon", "Venus", "Mars"][min(2, Int((jd - set) / (nextRise - set) * 3))]
    func weekdayLord(civilDay d: Int) -> String { DailyTables.weekdayLords[pyMod(d + 1, 7)] }
    let varaLord = weekdayLord(civilDay: Int((rise + 0.5 + lon / 360).rounded(.down)))
    // Planetary hours as the app shows them: twelve equal parts of the day, and of the night.
    let hourIndex = isDay ? Int((jd - rise) / (set - rise) * 12) : 12 + Int((jd - set) / (nextRise - set) * 12)
    let chaldean = DailyTables.chaldean
    let horaLord = chaldean[(chaldean.firstIndex(of: varaLord)! + min(hourIndex, 23)) % 7]
    let ahargana = Int((rise + 0.5 + lon / 360).rounded(.down)) - ShadbalaTables.kaliEpochDay   // Vedic day
    let abdaLord = weekdayLord(civilDay: ShadbalaTables.kaliEpochDay + ahargana / 360 * 360)
    let masaLord = weekdayLord(civilDay: ShadbalaTables.kaliEpochDay + ahargana / 30 * 30)

    // Chesta Bala inputs: mean longitudes of date, made sidereal like the true ones.
    let t = (jd - 2451545.0) / 36525
    func mean(_ n: String) -> Double {
        let e = ShadbalaTables.mean[n]!
        return pyMod(e.0 + e.1 * t + e.2 * t * t - k.ayanamsaValue, 360)
    }
    let meanSun = pyMod(mean("Earth") + 180, 360)
    func midpoint(_ a: Double, _ b: Double) -> Double { pyMod(a + (pyMod(b - a + 180, 360) - 180) / 2, 360) }

    let asc = k.ascendant.longitude
    let mc = k.chalit.bhavas.first { $0.house == 10 }!.midDeg
    let cusp = [1: asc, 4: pyMod(mc + 180, 360), 7: pyMod(asc + 180, 360), 10: mc]

    var rows: [Shadbala.Planet] = names.map { n in
        let planet = p[n]!
        let l = planet.longitude
        var parts: [String: Double] = [:]

        // Sthana Bala
        parts["uchcha"] = arc(l, Dignity.debilitation[n]!) / 3
        parts["saptavargaja"] = ShadbalaTables.vargas.reduce(0) { sum, code in
            let sign = Varga.sign(l, code)
            if code == "D1", let mt = Dignity.moolatrikona[n], mt.sign == sign,
               (mt.start..<mt.end).contains(planet.degreeInSign) { return sum + 45 }
            if Dignity.ownSigns[n]?.contains(sign) == true { return sum + 30 }
            return sum + ShadbalaTables.relation[compound(n, Zodiac.lords[sign])]!
        }
        let wantsEven = n == "Moon" || n == "Venus"
        parts["ojayugma"] = [planet.signIndex, Varga.sign(l, "D9")].reduce(0) { $0 + ((($1 % 2 == 1) == wantsEven) ? 15 : 0) }
        parts["kendradi"] = [1, 4, 7, 10].contains(planet.house) ? 60 : [2, 5, 8, 11].contains(planet.house) ? 30 : 15
        parts["drekkana"] = min(2, Int(planet.degreeInSign / 10)) == ShadbalaTables.drekkana[n]! ? 15 : 0

        // Kala Bala
        let dayValue = unnata * 5
        parts["nathonnata"] = n == "Mercury" ? 60 : ShadbalaTables.dayStrong.contains(n) ? dayValue : 60 - dayValue
        parts["paksha"] = n == "Moon" ? light / 3 * 2 : benefic(n) ? light / 3 : 60 - light / 3
        parts["tribhaga"] = (n == "Jupiter" || n == tribhagaLord) ? 60 : 0
        parts["abda"] = n == abdaLord ? 15 : 0
        parts["masa"] = n == masaLord ? 30 : 0
        parts["vara"] = n == varaLord ? 45 : 0
        parts["hora"] = n == horaLord ? 60 : 0
        let declination = asin(sin(ShadbalaTables.obliquity * .pi / 180) * sin((l + k.ayanamsaValue) * .pi / 180)) * 180 / .pi
        let ayana: Double = switch n {
        case "Moon", "Saturn": (24 - declination) / 48 * 60
        case "Mercury": (24 + abs(declination)) / 48 * 60
        default: (24 + declination) / 48 * 60
        }
        parts["ayana"] = n == "Sun" ? ayana * 2 : ayana
        parts["yuddha"] = 0

        return Shadbala.Planet(planet: n, parts: parts, sthana: 0, dig: arc(l, pyMod(cusp[ShadbalaTables.digHouse[n]!]! + 180, 360)) / 3,
                               kala: 0, chesta: 0, naisargika: ShadbalaTables.naisargika[n]!, drik: 0, total: 0, rupas: 0,
                               required: ShadbalaTables.required[n]!, ratio: 0, rank: 0)
    }

    for i in rows.indices {
        let n = rows[i].planet, l = long(n)
        // Chesta Bala: the Sun's is its Ayana Bala, the Moon's its Paksha Bala; the others' come
        // from the chesta kendra, the distance from the sighrocca to the mean of mean and true place.
        switch n {
        case "Sun": rows[i].chesta = rows[i].parts["ayana"]!
        case "Moon": rows[i].chesta = rows[i].parts["paksha"]!
        case "Mercury", "Venus": rows[i].chesta = arc(mean(n) + 180, midpoint(meanSun, l) + 180) / 3
        default: rows[i].chesta = arc(meanSun, midpoint(mean(n), l)) / 3
        }
        // Drik Bala: a quarter of the aspects received from benefics less those from malefics.
        rows[i].drik = names.filter { $0 != n }.reduce(0) { sum, from in
            let v = ShadbalaTables.aspect(pyMod(l - long(from), 360), from: from)
            return sum + (benefic(from) ? v : -v)
        } / 4
    }

    // Graha Yuddha: two of Mars to Saturn within a degree; the one further north wins the
    // difference of their strengths so far.
    func subtotal(_ r: Shadbala.Planet) -> Double {
        ["uchcha", "saptavargaja", "ojayugma", "kendradi", "drekkana", "nathonnata", "paksha", "tribhaga",
         "abda", "masa", "vara", "hora", "ayana"].reduce(r.dig) { $0 + r.parts[$1]! }
    }
    let warriors = ["Mars", "Mercury", "Jupiter", "Venus", "Saturn"]
    for (x, a) in warriors.enumerated() {
        for b in warriors[(x + 1)...] where arc(long(a), long(b)) < 1 {
            let ia = rows.firstIndex { $0.planet == a }!, ib = rows.firstIndex { $0.planet == b }!
            let latitude = { (n: String) in Sky.calc(jd, Int32(["Mars": 4, "Mercury": 2, "Jupiter": 5, "Venus": 3, "Saturn": 6][n]!), 0)[1] }
            let (win, lose) = latitude(a) >= latitude(b) ? (ia, ib) : (ib, ia)
            let diff = abs(subtotal(rows[ia]) - subtotal(rows[ib]))
            rows[win].parts["yuddha"]! += diff
            rows[lose].parts["yuddha"]! -= diff
        }
    }

    for i in rows.indices {
        let q = rows[i].parts
        rows[i].sthana = q["uchcha"]! + q["saptavargaja"]! + q["ojayugma"]! + q["kendradi"]! + q["drekkana"]!
        rows[i].kala = ["nathonnata", "paksha", "tribhaga", "abda", "masa", "vara", "hora", "ayana", "yuddha"].reduce(0) { $0 + q[$1]! }
        rows[i].total = rows[i].sthana + rows[i].dig + rows[i].kala + rows[i].chesta + rows[i].naisargika + rows[i].drik
        rows[i].rupas = rows[i].total / 60
        rows[i].ratio = rows[i].rupas / rows[i].required
    }
    let order = rows.indices.sorted { rows[$0].ratio > rows[$1].ratio }
    for (rank, i) in order.enumerated() { rows[i].rank = rank + 1 }

    return Shadbala(planets: rows, method: """
        Shadbala per BPHS ch. 27: Sthana (uchcha, saptavargaja in D1 D2 D3 D7 D9 D12 D30 at 45/30/20/15/10/4/2, \
        oja-yugma, kendradi by whole-sign house, drekkana), Dig, Kala (nathonnata, paksha with the Moon's doubled, \
        tribhaga, abda and masa lords from the ahargana in Vedic days, vara, hora as the app's planetary hours, ayana with \
        the Sun's doubled, yuddha), Chesta (the Sun's ayana, the Moon's paksha, mean-longitude chesta kendra for \
        the rest), Naisargika and Drik (sputa drishti, a quarter of benefic less malefic). Strength is the ratio \
        to each planet's required minimum.
        """)
}
