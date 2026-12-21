// Port of backend/engine/timeline.py: lifetime returns, destiny-point crossings,
// Sade Sati windows and heliocentric positions at birth.

public struct LifeEvents: Codable, Sendable, Hashable {
    public struct Event: Codable, Sendable, Hashable {
        public var kind: String
        public var planet: String
        public var title: String
        public var date: String
        public var endDate: String
        public var age: Double
        public var passes: Int
        public var note: String
    }
    public struct Window: Codable, Sendable, Hashable {
        public var kind: String
        public var title: String
        public var start: String
        public var end: String
        public var ageStart: Double
        public var ageEnd: Double
        public var peakStart: String?
        public var peakEnd: String?
        public var moonSign: String
    }
    public var events: [Event]
    public var windows: [Window]
    public var spanYears: Double
}

enum TimelineTables {
    static let stepDays = 3.0
    static let returnClusterDays = 500.0
    static let sadeSatiMergeDays = 400.0
    static let orbitYears = ["Jupiter": 11.86, "Saturn": 29.46, "Rahu": 18.6]
    static let returnNotes = [
        "Jupiter": "Jupiter returns to its natal place. This roughly 12-year rhythm may invite a wider perspective.",
        "Saturn": "Saturn returns to its natal place. This roughly 29-year rhythm may invite reflection on responsibility.",
        "Rahu": "The nodes return to their birth alignment. This 18.6-year rhythm may invite reflection on changing interests.",
    ]
    static let bhriguNotes = [
        "Jupiter": "Jupiter crosses Bhrigu Bindu, the Rahu–Moon midpoint. This reading may open a window onto broader possibilities.",
        "Saturn": "Saturn crosses Bhrigu Bindu, the Rahu–Moon midpoint. This reading may favour a measured pace around commitments.",
    ]
}

func timelineOrdinal(_ n: Int) -> String {
    if (11...13).contains(n % 100) { return "\(n)th" }
    switch n % 10 {
    case 1: return "\(n)st"
    case 2: return "\(n)nd"
    case 3: return "\(n)rd"
    default: return "\(n)th"
    }
}

/// Wraps an angle to [-180, 180).
func wrap180(_ deg: Double) -> Double { pyMod(deg + 180, 360) - 180 }

func isoDate(_ jd: Double, tzOffset: Double) -> String {
    let d = Sky.revjul(jd + tzOffset / 24)
    return "\(zeroPad(d.year, 4))-\(zeroPad(d.month))-\(zeroPad(d.day))"
}

/// Moments a longitude series crosses a target degree (linear refinement).
func crossings(_ jds: [Double], _ lons: [Double], target: Double, skipUntil: Double = -.infinity) -> [Double] {
    var hits: [Double] = []
    var prev = wrap180(lons[0] - target)
    for i in 1..<jds.count {
        let cur = wrap180(lons[i] - target)
        if jds[i] > skipUntil && prev * cur <= 0 && prev != cur && abs(prev - cur) < 90 {
            hits.append(jds[i - 1] + prev / (prev - cur) * (jds[i] - jds[i - 1]))
        }
        prev = cur
    }
    return hits
}

func cluster(_ hits: [Double], within days: Double) -> [[Double]] {
    var groups: [[Double]] = []
    for jd in hits {
        if let last = groups.last?.last, jd - last < days {
            groups[groups.count - 1].append(jd)
        } else {
            groups.append([jd])
        }
    }
    return groups
}

func computeLifeEvents(birthJD: Double, planets: [String: Planet], moonSign: Int, bhriguBindu: Double,
                       tzOffset: Double, ayanamsa: String, nodeType: String, years: Double = 100) -> LifeEvents {
    let flags = Ayanamsa.flags(ayanamsa)
    // Never past the bundled ephemeris: a birth after 2049 gets a shorter scan, not a crash.
    let years = max(0, min(years, (Sky.lastScanJD - birthJD) / daysPerYear))
    let count = Int(years * daysPerYear / TimelineTables.stepDays) + 1
    let jds = (0..<count).map { birthJD + Double($0) * TimelineTables.stepDays }
    let bodies: [(String, Int32)] = [("Jupiter", Sky.jupiter), ("Saturn", Sky.saturn),
                                     ("Rahu", nodeType.lowercased() == "true" ? Sky.trueNode : Sky.meanNode)]
    var series: [String: [Double]] = [:]
    for (name, body) in bodies {
        series[name] = jds.map { pyMod(Sky.calc($0, body, flags)[0], 360) }
    }
    func age(_ jd: Double) -> Double { pyRound((jd - birthJD) / daysPerYear, 2) }

    var events: [LifeEvents.Event] = []
    func addPasses(kind: String, planet: String, target: Double, title: (Int) -> String, note: String, skipDays: Double) {
        let hits = crossings(jds, series[planet]!, target: target, skipUntil: birthJD + skipDays)
        for (n, group) in cluster(hits, within: TimelineTables.returnClusterDays).enumerated() {
            events.append(.init(kind: kind, planet: planet, title: title(n + 1), date: isoDate(group[0], tzOffset: tzOffset),
                                endDate: isoDate(group.last!, tzOffset: tzOffset), age: age(group[0]),
                                passes: group.count, note: note))
        }
    }
    for (planet, label) in [("Jupiter", "Jupiter Return"), ("Saturn", "Saturn Return"), ("Rahu", "Nodal Return")] {
        addPasses(kind: "return", planet: planet, target: planets[planet]!.longitude,
                  title: { "\(timelineOrdinal($0)) \(label)" }, note: TimelineTables.returnNotes[planet]!,
                  skipDays: TimelineTables.orbitYears[planet]! * daysPerYear / 2)
    }
    for planet in ["Jupiter", "Saturn"] {
        addPasses(kind: "destiny", planet: planet, target: bhriguBindu, title: { _ in "\(planet) at Bhrigu Bindu" },
                  note: TimelineTables.bhriguNotes[planet]!, skipDays: 60)
    }
    events = stableSorted(events) { $0.age }

    // Sade Sati windows
    var raw: [[Double]] = [], peak: [[Double]] = []
    for (jd, lon) in zip(jds, series["Saturn"]!) {
        let rel = pyMod(Int(lon / 30) - moonSign, 12)
        if [11, 0, 1].contains(rel) {
            if let last = raw.last, jd - last[1] <= TimelineTables.sadeSatiMergeDays {
                raw[raw.count - 1][1] = jd
            } else {
                raw.append([jd, jd])
            }
        }
        if rel == 0 {
            if let last = peak.last, jd - last[1] <= TimelineTables.sadeSatiMergeDays {
                peak[peak.count - 1][1] = jd
            } else {
                peak.append([jd, jd])
            }
        }
    }
    let windows = raw.enumerated().map { n, span -> LifeEvents.Window in
        let pk = peak.first { span[0] <= $0[0] && $0[0] <= span[1] }
        return .init(kind: "sade_sati", title: "\(timelineOrdinal(n + 1)) Sade Sati",
                     start: isoDate(span[0], tzOffset: tzOffset), end: isoDate(span[1], tzOffset: tzOffset),
                     ageStart: age(span[0]), ageEnd: age(span[1]),
                     peakStart: pk.map { isoDate($0[0], tzOffset: tzOffset) },
                     peakEnd: pk.map { isoDate($0[1], tzOffset: tzOffset) }, moonSign: Zodiac.signs[moonSign])
    }
    return LifeEvents(events: events, windows: windows, spanYears: years)
}

/// Tropical heliocentric longitudes at a moment (Earth derived from the Sun).
func computeHeliocentric(_ jd: Double) -> [String: Double] {
    var result: [String: Double] = [:]
    let bodies: [(String, Int32)] = [("Mercury", Sky.mercury), ("Venus", Sky.venus), ("Mars", Sky.mars),
                                     ("Jupiter", Sky.jupiter), ("Saturn", Sky.saturn)]
    for (name, body) in bodies {
        result[name] = pyRound(pyMod(Sky.calc(jd, body, Sky.flagHeliocentric)[0], 360), 4)
    }
    result["Earth"] = pyRound(pyMod(Sky.calc(jd, Sky.sun, 0)[0] + 180, 360), 4)
    return result
}
