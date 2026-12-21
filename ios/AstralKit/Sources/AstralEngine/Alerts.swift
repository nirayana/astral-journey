import Foundation

// Port of backend/engine/alerts.py: personal transit alerts for the days ahead.

public struct SkyAlert: Codable, Sendable, Hashable, Identifiable {
    public var date: String
    /// Unix epoch milliseconds of the exact moment.
    public var at: Int
    public var kind: String
    public var planet: String
    public var title: String
    public var detail: String
    public var tone: String
    /// 1 gentle, 2 notable, 3 major.
    public var intensity: Int
    public var natalPoint: String?
    public var passes: [String]?
    public var endDate: String?
    public var sign: String?
    public var houseFromAsc: Int?
    public var houseFromMoon: Int?
    public var id: String

    public var moment: Date { Date(timeIntervalSince1970: Double(at) / 1000) }
}

public struct Alerts: Codable, Sendable, Hashable {
    public var start: String
    public var days: Int
    public var alerts: [SkyAlert]
}

enum AlertTables {
    static let clusterDays = 400.0
    static let stationOrb = 2.0
    static let eclipseOrb = 5.0
    static let bodies: [(String, Int32)] = [("Mercury", Sky.mercury), ("Venus", Sky.venus),
                                            ("Mars", Sky.mars), ("Jupiter", Sky.jupiter),
                                            ("Saturn", Sky.saturn)]
    static let natalThemes = [
        "Ascendant": "your body, self and direction",
        "Sun": "confidence, purpose and authority",
        "Moon": "your mind, moods and home",
        "Mars": "your drive and courage",
        "Mercury": "your thinking, speech and work",
        "Jupiter": "your faith, teachers and growth",
        "Venus": "love, pleasure and comfort",
        "Saturn": "your duties and long projects",
        "Bhrigu Bindu": "the Rahu–Moon midpoint",
    ]
    static let voice: [String: (tone: String, what: String)] = [
        "Jupiter": ("supportive", "This may open room for growth and exploration around"),
        "Saturn": ("demanding", "This may favour a slower, steadier rhythm around"),
        "Rahu": ("intense", "This may stir an appetite for unfamiliar possibilities around"),
        "Ketu": ("intense", "This may suggest a looser grip and inward attention around"),
        "Mars": ("energising", "This may suggest a brief spark of initiative around"),
    ]
    static let signStay = ["Jupiter": "about a year", "Saturn": "about two and a half years",
                           "Rahu": "about eighteen months"]
    static let majorPoints = ["Moon", "Ascendant", "Sun"]
}

func computeAlerts(_ chart: Kundli, startUTC: NaiveDateTime, days requested: Int, tzOffset: Double? = nil) -> Alerts {
    let birth = chart.birthInput
    let tz = tzOffset ?? birth.tzOffset
    let flags = Ayanamsa.flags(birth.ayanamsa, speed: true)
    let node = birth.nodeType == "true" ? Sky.trueNode : Sky.meanNode
    let s = startUTC.components
    let jd0 = Sky.julday(s.year, s.month, s.day, 0)
    // Within the bundled ephemeris; the last weeks of 2149 simply have fewer alerts.
    let days = max(0, min(max(7, min(requested, 730)), Int(Sky.lastScanJD - jd0)))
    let jdEnd = jd0 + Double(days)
    let ascSign = chart.ascendant.signIndex
    let moonSign = chart.planet("Moon").signIndex

    var natal: [(String, Double)] = Zodiac.classical.map { ($0, chart.planet($0).longitude) }
    natal.append(("Ascendant", chart.ascendant.longitude))
    natal.append(("Bhrigu Bindu", chart.signatures.bhriguBindu.longitude))
    let natalLon = Dictionary(uniqueKeysWithValues: natal)
    func nearest(_ lon: Double) -> String { firstMin(natal) { abs(wrap180(lon - $0.1)) }!.0 }

    let jds = (0...days).map { jd0 + Double($0) }
    var lons: [String: [Double]] = [:], speeds: [String: [Double]] = [:]
    for (name, body) in AlertTables.bodies + [("Rahu", node)] {
        let rows = jds.map { Sky.calc($0, body, flags) }
        lons[name] = rows.map { pyMod($0[0], 360) }
        speeds[name] = rows.map { $0[3] }
    }
    lons["Ketu"] = lons["Rahu"]!.map { pyMod($0 + 180, 360) }
    speeds["Ketu"] = speeds["Rahu"]

    var alerts: [SkyAlert] = []
    func add(_ jd: Double, _ kind: String, _ planet: String, _ title: String, _ detail: String, _ tone: String,
             _ intensity: Int, natalPoint: String? = nil, passes: [String]? = nil, endDate: String? = nil,
             sign: String? = nil, houseFromAsc: Int? = nil, houseFromMoon: Int? = nil) {
        alerts.append(SkyAlert(date: isoDate(jd, tzOffset: tz), at: jdToMillis(jd), kind: kind, planet: planet,
                               title: title, detail: detail, tone: tone, intensity: intensity, natalPoint: natalPoint,
                               passes: passes, endDate: endDate, sign: sign, houseFromAsc: houseFromAsc,
                               houseFromMoon: houseFromMoon, id: ""))
    }

    // 1. Transits over natal points
    let pairs = ["Jupiter", "Saturn", "Rahu", "Ketu"].flatMap { t in natal.map { (t, $0.0) } }
        + AlertTables.majorPoints.map { ("Mars", $0) }
    for (transit, point) in pairs {
        let hits = crossings(jds, lons[transit]!, target: natalLon[point]!)
        for group in cluster(hits, within: AlertTables.clusterDays) {
            let v = AlertTables.voice[transit]!
            let intensity = transit != "Mars" && AlertTables.majorPoints.contains(point) ? 3 : (transit == "Mars" ? 1 : 2)
            let loops = group.count > 1 ? " It crosses \(group.count) times as it loops retrograde." : ""
            add(group[0], "transit", transit, "\(transit) crosses your natal \(point)",
                "\(v.what) \(AlertTables.natalThemes[point]!).\(loops)",
                v.tone, intensity, natalPoint: point, passes: group.map { isoDate($0, tzOffset: tz) },
                endDate: isoDate(group.last!, tzOffset: tz))
        }
    }

    // 2. Sign ingresses of the slow movers
    for planet in ["Jupiter", "Saturn", "Rahu"] {
        let l = lons[planet]!, sp = speeds[planet]!
        for i in 1..<jds.count {
            let s0 = Int(l[i - 1] / 30), s1 = Int(l[i] / 30)
            guard s0 != s1 else { continue }
            let hMoon = pyMod(s1 - moonSign, 12) + 1
            let hAsc = pyMod(s1 - ascSign, 12) + 1
            let back = sp[i] < 0 && planet != "Rahu" ? " (moving back, retrograde)" : ""
            add(jds[i], "ingress", planet, "\(planet) enters \(Zodiac.signs[s1])\(back)",
                "For \(AlertTables.signStay[planet]!), \(planet) works through your \(ordinalSuffix(hAsc)) house from the Ascendant and \(ordinalSuffix(hMoon)) from the Moon.",
                AlertTables.voice[planet]!.tone, 2, sign: Zodiac.signs[s1], houseFromAsc: hAsc, houseFromMoon: hMoon)
        }
    }

    // 3. Stations
    for (planet, body) in AlertTables.bodies {
        let sp = speeds[planet]!
        for i in 1..<jds.count where (sp[i - 1] < 0) != (sp[i] < 0) {
            var lo = jds[i - 1], hi = jds[i]
            let loNegative = sp[i - 1] < 0
            for _ in 0..<20 {
                let mid = (lo + hi) / 2
                if (Sky.calc(mid, body, flags)[3] < 0) == loNegative { lo = mid } else { hi = mid }
            }
            let lon = pyMod(Sky.calc(hi, body, flags)[0], 360)
            let direction = sp[i] < 0 ? "retrograde" : "direct"
            let near = nearest(lon)
            let onPoint = abs(wrap180(lon - natalLon[near]!)) <= AlertTables.stationOrb
            let sign = Zodiac.signs[Int(lon / 30)]
            let base = ["Mercury", "Venus"].contains(planet) ? 1 : 2
            let tail = onPoint
                ? "It stations near your natal \(near), a pause for considering \(AlertTables.natalThemes[near]!)."
                : (direction == "retrograde" ? "Old threads may invite another look."
                                             : "A forward rhythm is the theme of this reading.")
            add(hi, "station", planet, "\(planet) stations \(direction)" + (onPoint ? " on your \(near)" : ""),
                "\(planet) pauses in \(sign) and turns \(direction). " + tail,
                direction == "retrograde" ? "reflective" : "forward", min(3, base + (onPoint ? 1 : 0)),
                natalPoint: onPoint ? near : nil, sign: sign)
        }
    }

    // 4. Eclipses
    for (kind, luminary) in [("solar", Sky.sun), ("lunar", Sky.moon)] {
        var t = jd0
        while true {
            let res = kind == "solar" ? Sky.nextSolarEclipse(after: t) : Sky.nextLunarEclipse(after: t)
            let tmax = res.max
            if res.type < 0 || tmax > jdEnd || tmax <= t { break }
            let lon = pyMod(Sky.calc(tmax, luminary, flags)[0], 360)
            let s = Int(lon / 30)
            let near = nearest(lon)
            let onPoint = abs(wrap180(lon - natalLon[near]!)) <= AlertTables.eclipseOrb
            let type = res.type & Sky.eclipseHybrid != 0 ? "hybrid"
                : res.type & Sky.eclipseTotal != 0 ? "total"
                : res.type & Sky.eclipseAnnular != 0 ? "annular"
                : res.type & Sky.eclipsePenumbral != 0 ? "penumbral" : "partial"
            let hAsc = pyMod(s - ascSign, 12) + 1
            let detail = "It falls in your \(ordinalSuffix(hAsc)) house" + (onPoint
                ? ", within \(pyFixed(AlertTables.eclipseOrb, 0))° of your natal \(near): this reading may turn a fresh page around \(AlertTables.natalThemes[near]!)."
                : ". Eclipses suggest a change of perspective, with room for plans to breathe.")
            add(tmax, "eclipse", kind == "solar" ? "Sun" : "Moon",
                "\(type.prefix(1).uppercased() + type.dropFirst()) \(kind) eclipse in \(Zodiac.signs[s])" + (onPoint ? " on your \(near)" : ""),
                detail, "intense", onPoint ? 3 : 2, natalPoint: onPoint ? near : nil, sign: Zodiac.signs[s],
                houseFromAsc: hAsc)
            t = tmax + 10
        }
    }

    // 5. Dasha changes
    let startDate = NaiveDateTime(s.year, s.month, s.day)
    let endDate = startDate.addingDays(days)
    func noonJD(_ d: NaiveDateTime) -> Double {
        let c = d.components
        return Sky.julday(c.year, c.month, c.day, 12) - tz / 24
    }
    for md in chart.dashas.mahadashas {
        guard let mdStart = NaiveDateTime.fromDMY(md.startDate) else { continue }
        if startDate < mdStart && mdStart <= endDate {
            add(noonJD(mdStart), "dasha", md.lord, "\(md.lord) Mahadasha begins",
                "A new chapter of your life, ruled by \(md.lord), runs until \(md.endDate).", "milestone", 3,
                endDate: md.endDate)
        }
        for ad in md.antardashas {
            guard let adStart = NaiveDateTime.fromDMY(ad.startDate), adStart != mdStart else { continue }
            if startDate < adStart && adStart <= endDate {
                add(noonJD(adStart), "dasha", ad.lord, "\(md.lord)–\(ad.lord) period begins",
                    "Within your \(md.lord) chapter, \(ad.lord) takes the lead until \(ad.endDate).", "milestone", 2,
                    endDate: ad.endDate)
            }
        }
    }

    // 6. Sade Sati phases
    let phaseText = [
        "begins": "begins: this reading favours a quieter pace.",
        "reaches its peak": "reaches its middle phase: patience may set the rhythm.",
        "ends": "ends: this reading turns towards what may be carried forward.",
    ]
    for w in chart.lifeEvents.windows {
        for (iso, label) in [(w.start, "begins"), (w.peakStart, "reaches its peak"), (w.end, "ends")] {
            guard let iso, let when = NaiveDateTime.fromISODate(iso) else { continue }
            if startDate <= when && when <= endDate {
                add(noonJD(when), "sade_sati", "Saturn", "Sade Sati \(label)",
                    "Saturn's seven-and-a-half-year passage around your Moon " + phaseText[label]!, "demanding", 3)
            }
        }
    }

    alerts = stableSorted(alerts) { Double($0.at) }
    for n in alerts.indices {
        alerts[n].id = "\(alerts[n].kind)-\(alerts[n].planet)-\(alerts[n].date)-\(n)"
    }
    return Alerts(start: isoDate(jd0, tzOffset: 0), days: days, alerts: alerts)
}
