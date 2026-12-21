import AstralEngine
import Foundation

/// Plain-text summaries of a chart and its timing. The share sheet, Siri, Shortcuts and the
/// on-device model all read the same words, and none of them ever suggests remedies.
nonisolated enum AIContext {
    /// The chart as facts an assistant can reason over.
    static func chart(_ chart: Kundli, accuracy: TimeAccuracy?, strength: ChartStrength) -> String {
        let b = chart.birthInput
        let shadbala = strength.shadbala
        let byStrength = shadbala.planets.sorted { $0.rank < $1.rank }
        func line(_ x: Shadbala.Planet) -> String {
            String(format: "%@, %.2f of %.1f rupas needed (%.2f×, %@)", x.planet, x.rupas, x.required, x.ratio, StrengthWords.fromMinimum(x.ratio))
        }
        var lines = [
            String(format: "Born %04d-%02d-%02d at %02d:%02d (UTC%@) in %@ (%.2f, %.2f).", b.year, b.month, b.day,
                   b.hour, b.minute, (b.tzOffset >= 0 ? "+" : "") + String(format: "%g", b.tzOffset),
                   b.place.isEmpty ? "an unnamed place" : b.place, b.lat, b.lon),
        ]
        if accuracy?.isUncertain == true {
            lines.append("The birth time is \(accuracy == .approx ? "approximate" : "unknown"), so anything that depends on the Ascendant or houses is uncertain.")
        }
        lines += [
            "Sidereal chart from the Astral Journey engine (NASA JPL DE440):",
            "- Ascendant \(chart.ascendant.sign); Moon \(chart.planet("Moon").sign) in \(chart.planet("Moon").nakshatra); Sun \(chart.planet("Sun").sign)",
            "- Strongest planet by Shadbala: \(line(byStrength.first!))",
            "- Lowest Shadbala ratio in this chart: \(line(byStrength.last!))",
            "- A Shadbala ratio is a planet's force against its own classical minimum (BPHS); 1.00× meets it. It is not a probability, a grade or a measure of good fortune.",
        ]
        let hs = strength.houses
        lines.append("- Planets (sign, house, role for this Ascendant, dignity, Shadbala against need): " + byStrength.map { r in
            let p = chart.planet(r.planet)
            return "\(r.planet) \(p.sign) \(ordinal(p.house)), \(planetTone(p, role: hs.roles.first { $0.planet == r.planet }, chart: chart).lowercased()), \(String(format: "%.2f×", r.ratio))"
        }.joined(separator: "; "))
        if let (lord, ruled) = finalDispositors(chart).max(by: { $0.value.count < $1.value.count }), ruled.count >= 4 {
            lines.append("- Final dispositor: \(lord), for \(ruled.count) of the 7 planets")
        }
        let ranked = hs.houses.sorted { $0.rank < $1.rank }
        func house(_ h: HouseStrength.House) -> String { "\(ordinal(h.house)) (\(h.themes), \(String(format: "%.2f", h.rupas)) rupas)" }
        lines.append("- Strongest houses by Bhava Bala (ranked within this chart, with no pass mark; strong is not the same as easy): " + ranked.prefix(3).map(house).joined(separator: "; "))
        lines.append("- Lowest houses by Bhava Bala: " + ranked.suffix(2).reversed().map(house).joined(separator: "; "))
        if let run = chart.dashas.currentRunning {
            lines.append("- Running period: \(run.mahadasha) Mahadasha until \(run.mdEnd), \(run.antardasha) Antardasha until \(run.adEnd)")
        }
        return lines.joined(separator: "\n")
    }

    /// A ready-to-send prompt for Claude, ChatGPT, Gemini or Perplexity.
    static func readingPrompt(_ chart: Kundli, accuracy: TimeAccuracy?, strength: ChartStrength) -> String {
        """
        I'd like a reading of my Vedic birth chart. If you have the Astral Journey tools (astral_*), use them for every position and date.

        \(Self.chart(chart, accuracy: accuracy, strength: strength))

        Explain what my strongest and lowest-ranked planets and houses suggest in practical terms (the lowest-ranked planet may still meet its minimum, a strong planet can sit in a less-supported house, and strength is not the same as being good for me: a strong functional malefic delivers its difficult matters strongly), and how the current period plays into them. Describe tendencies rather than fixed fate, and don't suggest remedies, gemstones or rituals.
        """
    }

    static func hour(_ day: DayWindows, at now: Date = AppClock.now) -> Hora? {
        let ms = Int(now.timeIntervalSince1970 * 1000)
        return day.horas.first { $0.start <= ms && ms < $0.end }
    }

    /// Today in a few sentences: the quality, the current hour and the windows still ahead.
    static func today(_ day: DayWindows, at now: Date = AppClock.now) -> String {
        let ms = Int(now.timeIntervalSince1970 * 1000)
        var parts = ["\(Theme.levelNames[day.level ?? 1]) day. A day runs from sunrise to sunrise."]
        if let t = day.tara { parts.append("\(t.name) Tara at sunrise: \(t.meaning)") }
        if let cb = day.chandraBala {
            parts.append("Chandra Bala at sunrise: Moon \(ordinal(cb.house)) from yours, \(cb.good ? "supportive" : "less supportive").")
        }
        if let moon = day.moon { parts.append("Moon now in \(moon.nakshatra), \(moon.sign).") }
        if let change = day.nakshatraChange, change.at > ms {
            parts.append("Moon enters \(change.nakshatra) at \(change.atLabel), \(change.tara.name) Tara.")
        }
        if let h = hour(day, at: now) { parts.append("\(h.ruler) hour until \(h.endLabel), good for \(h.quality).") }
        let avoid = [("Rahu Kaal", day.rahuKaal), ("Yamaganda", day.yamaganda), ("Gulika", day.gulika)].filter { $0.1.end > ms }
        if !avoid.isEmpty {
            parts.append("Avoid new starts in " + avoid.map { "\($0.0) \($0.1.startLabel)–\($0.1.endLabel)" }.joined(separator: ", ") + ".")
        }
        if day.abhijit.observed, day.abhijit.end > ms {
            parts.append("Best window: Abhijit \(day.abhijit.startLabel)–\(day.abhijit.endLabel).")
        }
        return parts.joined(separator: " ")
    }

    static func alert(_ alert: SkyAlert) -> String {
        let date = Date.fromDayKey(alert.date)?.formatted(date: .abbreviated, time: .omitted) ?? alert.date
        return "\(alert.title), \(date). \(alert.detail)"
    }
}

/// "Great Enemy (Adhi Shatru)" -> "great enemy's sign", for sentences.
nonisolated func dignityPhrase(_ dignity: String) -> String {
    let d = dignity.lowercased()
    for (key, phrase) in [("exalt", "exalted"), ("debilit", "debilitated"), ("moolatrikona", "moolatrikona"),
                          ("own", "own sign"), ("great friend", "great friend's sign"), ("great enemy", "great enemy's sign"),
                          ("friend", "friend's sign"), ("enemy", "enemy's sign"), ("neutral", "neutral sign")] where d.hasPrefix(key) {
        return phrase
    }
    return d
}

/// The tone of a planet beside its strength: its role for the Ascendant, its dignity, its motion.
/// Navamsha facts that used to be reasons in the old index: vargottama, and exaltation,
/// debilitation or own sign in the D9.
nonisolated func navamshaFacts(_ chart: Kundli, _ name: String) -> [String] {
    let exalted = ["Sun": 0, "Moon": 1, "Mars": 9, "Mercury": 5, "Jupiter": 3, "Venus": 11, "Saturn": 6]
    let own = ["Sun": [4], "Moon": [3], "Mars": [0, 7], "Mercury": [2, 5], "Jupiter": [8, 11], "Venus": [1, 6], "Saturn": [9, 10]]
    guard let ex = exalted[name], let d9 = chart.vargas["D9"]?.placements[name]?.signIndex else { return [] }
    var out: [String] = []
    if d9 == chart.planet(name).signIndex { out.append("vargottama") }
    if d9 == ex { out.append("exalted in the Navamsha") }
    else if d9 == (ex + 6) % 12 { out.append("debilitated in the Navamsha") }
    else if own[name]?.contains(d9) == true { out.append("own sign in the Navamsha") }
    return out
}

nonisolated func planetTone(_ planet: Planet, role: HouseStrength.Role?, chart: Kundli? = nil) -> String {
    var parts: [String] = []
    if let role, role.role != "Neutral" { parts.append(role.role) }
    parts.append(dignityPhrase(planet.dignity))
    if let chart { parts += navamshaFacts(chart, planet.name) }
    if planet.avastha.hasPrefix("Vriddha") { parts.append("aged (Vriddha)") }
    if planet.avastha.hasPrefix("Mrita") { parts.append("spent (Mrita)") }
    if planet.isRetrograde { parts.append("retrograde") }
    if planet.isCombust { parts.append("combust") }
    return parts.joined(separator: " · ")
}

/// Each planet's final dispositor: follow sign lords until one sits in its own sign.
nonisolated func finalDispositors(_ chart: Kundli) -> [String: [String]] {
    let seven = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn"]
    var groups: [String: [String]] = [:]
    for p in seven {
        var current = p
        var seen: Set<String> = []
        while !seen.contains(current) {
            seen.insert(current)
            let lord = Zodiac.lords[chart.planet(current).signIndex]
            if lord == current { break }
            current = lord
        }
        if Zodiac.lords[chart.planet(current).signIndex] == current { groups[current, default: []].append(p) }
    }
    return groups
}
