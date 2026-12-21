import Foundation

// Port of backend/engine/ephemeris.py: sidereal positions, Ascendant, dignities.

public struct Ascendant: Codable, Sendable, Hashable {
    public var longitude: Double
    public var signIndex: Int
    public var sign: String
    public var signLord: String
    public var degreeInSign: Double
    public var dms: String
    public var nakshatra: String
    public var nakshatraIndex: Int
    public var nakshatraLord: String
    public var pada: Int
    public var subLord: String
}

public struct Planet: Codable, Sendable, Hashable {
    public var name: String
    public var longitude: Double
    public var sign: String
    public var signIndex: Int
    public var signLord: String
    public var degreeInSign: Double
    public var dms: String
    public var totalDms: String
    public var speed: Double
    public var isRetrograde: Bool
    public var isCombust: Bool
    public var house: Int
    public var nakshatra: String
    public var nakshatraIndex: Int
    public var nakshatraLord: String
    public var pada: Int
    public var subLord: String
    public var dignity: String
    public var avastha: String
}

public struct AstroChart: Sendable {
    public var julianDay: Double
    public var ayanamsaName: String
    public var ayanamsaValue: Double
    public var ayanamsaDms: String
    public var siderealTime: String
    public var ascendant: Ascendant
    public var planets: [String: Planet]
    public var mcLongitude: Double
}

func subLord(nakshatraIndex: Int, degreeInNakshatra: Double) -> String {
    let order = Zodiac.dashaOrder
    let startIdx = nakshatraIndex % 9
    let minutes = degreeInNakshatra * 60.0
    var accum = 0.0
    for i in 0..<9 {
        let p = order[(startIdx + i) % 9]
        accum += (Zodiac.dashaYears[p]! / 120.0) * 800.0
        if minutes < accum { return p }
    }
    return order[(startIdx + 8) % 9]
}

func avastha(signIndex: Int, degree: Double) -> String {
    let odd = signIndex % 2 == 0
    let stages = odd
        ? ["Bala (Infant)", "Kumara (Youth)", "Yuva (Adult)", "Vriddha (Advanced)", "Mrita (Dormant)"]
        : ["Mrita (Dormant)", "Vriddha (Advanced)", "Yuva (Adult)", "Kumara (Youth)", "Bala (Infant)"]
    if degree < 6 { return stages[0] }
    if degree < 12 { return stages[1] }
    if degree < 18 { return stages[2] }
    if degree < 24 { return stages[3] }
    return stages[4]
}

func dignity(_ planet: String, signIndex: Int, degree: Double, planetSigns: [String: Int]) -> String {
    if ["Uranus", "Neptune", "Pluto"].contains(planet) { return "Neutral" }
    if let ex = Dignity.exaltation[planet], let deb = Dignity.debilitation[planet] {
        if signIndex == Int(ex / 30) { return "Exalted (Uccha)" }
        if signIndex == Int(deb / 30) { return "Debilitated (Neecha)" }
    }
    if let m = Dignity.moolatrikona[planet], signIndex == m.sign, m.start <= degree, degree < m.end {
        return "Moolatrikona"
    }
    if Dignity.ownSigns[planet]?.contains(signIndex) == true { return "Own Sign (Swakshetra)" }
    if planet == "Rahu" {
        if [1, 2].contains(signIndex) { return "Exalted" }
        if [7, 8].contains(signIndex) { return "Debilitated" }
        if signIndex == 10 { return "Own Sign" }
        return "Neutral"
    }
    if planet == "Ketu" {
        if [7, 8].contains(signIndex) { return "Exalted" }
        if [1, 2].contains(signIndex) { return "Debilitated" }
        return "Neutral"
    }
    let lord = Zodiac.lords[signIndex]
    if lord == planet { return "Own Sign" }
    let natural = Dignity.friendship(planet, lord)
    var temporal = 0
    if let lordSign = planetSigns[lord] {
        temporal = [1, 2, 3, 9, 10, 11].contains(pyMod(signIndex - lordSign, 12)) ? 1 : -1
    }
    switch natural + temporal {
    case 2...: return "Great Friend (Adhi Mitra)"
    case 1: return "Friend (Mitra)"
    case 0: return "Neutral (Sama)"
    case -1: return "Enemy (Shatru)"
    default: return "Great Enemy (Adhi Shatru)"
    }
}

/// UT Julian day for a local civil time, rolling the date the way the Python engine does.
func julianDayUT(year: Int, month: Int, day: Int, hour: Int, minute: Int, second: Int, tzOffset: Double) -> Double {
    var utHour = Double(hour) + Double(minute) / 60.0 + Double(second) / 3600.0 - tzOffset
    var date = NaiveDateTime(year, month, day)
    if utHour < 0 {
        utHour += 24
        date = date.addingDays(-1)
    } else if utHour >= 24 {
        utHour -= 24
        date = date.addingDays(1)
    }
    let c = date.components
    return Sky.julday(c.year, c.month, c.day, utHour)
}

func computeChart(year: Int, month: Int, day: Int, hour: Int, minute: Int, second: Int,
                  lat: Double, lon: Double, tzOffset: Double,
                  ayanamsa: String = "lahiri", nodeType: String = "mean") -> AstroChart {
    let jd = julianDayUT(year: year, month: month, day: day, hour: hour, minute: minute, second: second,
                         tzOffset: tzOffset)
    let code = Ayanamsa.code(ayanamsa)
    let sidereal = code != -1
    var ayanamsaValue = 0.0
    if sidereal {
        Sky.setSiderealMode(code)
        ayanamsaValue = Sky.ayanamsa(jd)
    }
    var flags = Sky.flagSpeed
    if sidereal { flags |= Sky.flagSidereal }

    let houses = Sky.houses(jd, lat: lat, lon: lon, flags: flags)
    let lagna = pyMod(houses.asc, 360)
    let mc = pyMod(houses.mc, 360)

    let lst = pyMod(Sky.siderealTime(jd) + lon / 15.0, 24)
    let lstH = Int(lst)
    let lstM = Int((lst - Double(lstH)) * 60)
    let lstS = pyRound(((lst - Double(lstH)) * 60 - Double(lstM)) * 60)
    let siderealTime = "\(zeroPad(lstH)):\(zeroPad(lstM)):\(zeroPad(lstS))"

    let span = Zodiac.nakshatraSpan
    let lagnaSign = Int(lagna / 30)
    let lagnaNak = Int(lagna / span)
    let ascendant = Ascendant(
        longitude: lagna, signIndex: lagnaSign, sign: Zodiac.signs[lagnaSign], signLord: Zodiac.lords[lagnaSign],
        degreeInSign: pyMod(lagna, 30), dms: formatDMS(pyMod(lagna, 30)),
        nakshatra: Zodiac.nakshatras[lagnaNak], nakshatraIndex: lagnaNak,
        nakshatraLord: Zodiac.nakshatraLords[lagnaNak],
        pada: Int(pyMod(lagna, span) / (span / 4.0)) + 1,
        subLord: subLord(nakshatraIndex: lagnaNak, degreeInNakshatra: pyMod(lagna, span)))

    let node = nodeType.lowercased() == "true" ? Sky.trueNode : Sky.meanNode
    let defs: [(String, Int32)] = [
        ("Sun", Sky.sun), ("Moon", Sky.moon), ("Mars", Sky.mars), ("Mercury", Sky.mercury),
        ("Jupiter", Sky.jupiter), ("Venus", Sky.venus), ("Saturn", Sky.saturn), ("Rahu", node),
        ("Uranus", Sky.uranus), ("Neptune", Sky.neptune), ("Pluto", Sky.pluto),
    ]
    struct Raw { var lon: Double; var speed: Double; var retro: Bool; var sign: Int; var deg: Double }
    var raw: [String: Raw] = [:]
    var planetSigns: [String: Int] = [:]
    for (name, body) in defs {
        let xx = Sky.calc(jd, body, flags)
        let pos = pyMod(xx[0], 360)
        let s = Int(pos / 30)
        raw[name] = Raw(lon: pos, speed: xx[3], retro: xx[3] < 0 && name != "Rahu", sign: s, deg: pyMod(pos, 30))
        planetSigns[name] = s
    }
    let ketuLon = pyMod(raw["Rahu"]!.lon + 180, 360)
    raw["Ketu"] = Raw(lon: ketuLon, speed: raw["Rahu"]!.speed, retro: true, sign: Int(ketuLon / 30),
                      deg: pyMod(ketuLon, 30))
    planetSigns["Ketu"] = Int(ketuLon / 30)
    if raw["Rahu"]!.speed < 0 { raw["Rahu"]!.retro = true }

    let sunLon = raw["Sun"]!.lon
    var planets: [String: Planet] = [:]
    for name in Zodiac.bodies {
        let p = raw[name]!
        let nak = Int(p.lon / span)
        let nakDeg = pyMod(p.lon, span)
        var combust = false
        if !["Sun", "Rahu", "Ketu", "Uranus", "Neptune", "Pluto"].contains(name) {
            var dist = abs(p.lon - sunLon)
            if dist > 180 { dist = 360 - dist }
            var limit = Dignity.combustionLimits[name] ?? 10
            if p.retro && (name == "Mercury" || name == "Venus") { limit -= 2 }
            combust = dist <= limit
        }
        planets[name] = Planet(
            name: name, longitude: p.lon, sign: Zodiac.signs[p.sign], signIndex: p.sign,
            signLord: Zodiac.lords[p.sign], degreeInSign: p.deg, dms: formatDMS(p.deg), totalDms: formatDMS(p.lon),
            speed: p.speed, isRetrograde: p.retro, isCombust: combust,
            house: pyMod(p.sign - lagnaSign, 12) + 1,
            nakshatra: Zodiac.nakshatras[nak], nakshatraIndex: nak, nakshatraLord: Zodiac.nakshatraLords[nak],
            pada: Int(nakDeg / (span / 4.0)) + 1, subLord: subLord(nakshatraIndex: nak, degreeInNakshatra: nakDeg),
            dignity: dignity(name, signIndex: p.sign, degree: p.deg, planetSigns: planetSigns),
            avastha: avastha(signIndex: p.sign, degree: p.deg))
    }

    return AstroChart(julianDay: jd, ayanamsaName: ayanamsa, ayanamsaValue: ayanamsaValue,
                      ayanamsaDms: formatDMS(ayanamsaValue), siderealTime: siderealTime,
                      ascendant: ascendant, planets: planets, mcLongitude: mc)
}
