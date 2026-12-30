import Foundation

// "Your chart, explained": plain sentences built from chart facts by approved rules
// (docs/reading-rules-draft.html, 2026-10-05; rewritten to FB-07's rules, 2026-12-17). Every
// number comes from the engine as it is, nothing is added into a combined score, and the topics
// have a fixed order. Each statement keeps its evidence (facts that add to the sentence, never
// repeat it) and its rule (technique, then source). General rules live once, in the glossary.
// Swift only.

/// A planet's strength in plain words: how far its Shadbala ratio sits from its own classical
/// minimum (BPHS), rounded as the ratio is shown, so 1.46× always reads "46% above".
public enum StrengthWords {
    public static func percent(_ ratio: Double) -> Int { Int((ratio * 100).rounded()) - 100 }

    /// "46% above its minimum", "23% below its minimum" or "right at its minimum".
    public static func fromMinimum(_ ratio: Double, whose: String = "its") -> String {
        let p = percent(ratio)
        return p == 0 ? "right at \(whose) minimum" : "\(abs(p))% \(p > 0 ? "above" : "below") \(whose) minimum"
    }
}

public struct Reading: Sendable, Hashable {
    public struct Statement: Sendable, Identifiable, Hashable {
        public var id: String
        /// The reviewed rule that produced it, such as "work.lord".
        public var rule: String
        public var text: String
        /// The chart facts behind it, in plain sentences.
        public var facts: [String]
        /// The traditional rule, named as the app names it.
        public var source: String
        /// Set when the sentence rests on the birth time and that time is in doubt.
        public var timeNote: String?
        /// Where "Show calculation" goes.
        public var calculation: Calculation
        /// A heading for sentences that read as their own entry: a planet's placement, a yoga.
        public var title: String? = nil
        /// A specialist signature (Jaimini's karakas, the Arudhas, the Yogi point, the destiny
        /// point, vargottama), a challenging yoga or a dosha: shown in Detailed, folded out of Simple.
        public var specialist = false
        /// The planets the sentence is about, so a chart beside it can light them.
        public var planets: [String] = []
        /// False for what stays in the app only: doshas and challenging yogas (FB-03: no doshas in
        /// the saved reading).
        public var saved = true
    }

    public enum Calculation: Sendable, Hashable {
        case planet(String)
        case planets
        case houses
        case dashas
        case story
        case signatures
    }

    public struct Topic: Sendable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var statements: [Statement]
        /// Said once under the topic when sentences were left out for an unknown birth time.
        public var omitted: String?
        /// The houses this topic reads, lit on its small chart.
        public var litHouses: [Int] = []
        /// The sentence a newcomer most needs from this topic, shown first and larger.
        public var idea: String? = nil
    }

    public var topics: [Topic]

    /// The rule line of a placement reading (a planet or the Ascendant in its sign).
    public static let placementSource = "Sign placement, Parashari tradition"

    /// The reading in four parts, every topic in exactly one: who you are, your life area by area,
    /// what you're made of, and when.
    public static let parts: [(title: String, topics: [String])] = [
        ("Who you are", ["glance"]),
        ("Your life, area by area", ["self", "home", "love", "relationships", "work", "resources", "fortune", "courage", "change", "retreat"]),
        ("What you're made of", ["planets", "yogas"]),
        ("When", ["period"]),
    ]

    /// The part a topic belongs to.
    public static func part(of topicID: String) -> String? { parts.first { $0.topics.contains(topicID) }?.title }
}

/// How sure the birth time is, and what that means for the sentences that rest on it.
public struct ReadingTime: Sendable {
    public enum Certainty: Sendable { case known, approximate(windowMinutes: Int), unknown }
    public var certainty: Certainty
    /// How long the rising sign holds either way, from `AstralEngine.sensitivity`.
    public var ascendantStableMinutes: Double?
    /// How many days each minute of birth time moves the dasha dates.
    public var dashaDaysPerMinute: Double?

    public init(certainty: Certainty, ascendantStableMinutes: Double? = nil, dashaDaysPerMinute: Double? = nil) {
        self.certainty = certainty
        self.ascendantStableMinutes = ascendantStableMinutes
        self.dashaDaysPerMinute = dashaDaysPerMinute
    }

    public static let known = ReadingTime(certainty: .known)

    var isUnknown: Bool { if case .unknown = certainty { true } else { false } }
    var window: Int? { if case .approximate(let w) = certainty { w } else { nil } }

    /// The note for a sentence that rests on the rising sign, or nil when the time is firm.
    var ascendantNote: String? {
        let stable = ascendantStableMinutes.map { Int($0) }
        switch certainty {
        case .unknown:
            return nil
        case .approximate(let w):
            if let stable, stable < w {
                return stable < 2 ? "Depends on the birth time: your rising sign changes within a minute or so."
                    : "Depends on the birth time: your rising sign changes if the time is off by about \(stable) minutes."
            }
            return "Depends on the birth time; it holds within the ±\(w) minutes you gave."
        case .known:
            // Even a recorded time can sit close to a sign's edge.
            guard let stable, stable < 10 else { return nil }
            return stable < 2 ? "Your rising sign changes within a minute or so of the recorded time."
                : "Your rising sign changes if the time is off by about \(stable) minutes."
        }
    }
}

public enum ReadingTables {
    /// What each planet carries, the nodes included.
    public static func themes(_ planet: String) -> String {
        switch planet {
        case "Rahu": "ambition, the unfamiliar and the appetite for more"
        case "Ketu": "detachment, inner focus and letting go"
        default: StrengthTables.themes[planet] ?? ""
        }
    }

    /// One word for what a planet brings when it looks at a house: "Mars's drive".
    static let key = ["Sun": "confidence", "Moon": "feeling", "Mars": "drive", "Mercury": "wit", "Jupiter": "wisdom",
                      "Venus": "warmth", "Saturn": "discipline", "Rahu": "appetite", "Ketu": "detachment"]

    /// The terms the chart screens use, in the order a newcomer meets them. The general rules live
    /// here once, so the evidence under each sentence keeps only what is particular to the chart.
    public static let glossary: [(term: String, meaning: String)] = [
        ("Ascendant", "The sign rising in the east when you were born. It sets which house each sign falls in."),
        ("Nakshatra", "One of 27 star divisions of the sky. Your birth star is the Moon's."),
        ("Dasha", "A chapter of life ruled by one planet, in a fixed order, with shorter sub-chapters inside it."),
        ("Shadbala", "A planet's classical strength in six parts, against its own minimum: 1.00× meets it. It measures force, not luck."),
        ("Bhava Bala", "A house's strength in rupas, compared with the other houses in the same chart. The top three stand out; the bottom three sit further back."),
        ("Aspect (drishti)", "A planet's influence on another house, which tradition calls “looking at” it. Counted forward by sign with the occupied sign as one, each of the seven classical planets looks at the 7th sign from itself; Mars also the 4th and 8th, Jupiter the 5th and 9th, Saturn the 3rd and 10th. Under Astral’s selected node convention Rahu looks at the 5th, 7th and 9th signs, while Ketu aspects are not assigned. Node traditions differ; this is separate from numerical Bhava Drishti Bala."),
        ("Functional benefic or malefic", "A planet's role for one rising sign, from the houses it rules: rulers of the 5th and 9th help; rulers of the 3rd, 6th and 11th strain."),
        ("Kshina Moon", "A Moon within 72° of the Sun. Parashari astrology counts it weak and a natural malefic."),
        ("Chara karakas", "Jaimini's seven roles, given to the planets by how far each has travelled through its sign: the furthest is the Atmakaraka, the least far the Darakaraka."),
        ("Yoga", "A named combination of placements, read as a tendency."),
        ("Dosha", "A traditional label for a pattern, with its own rules for when it is cancelled."),
        ("Varga", "A divisional chart, such as D9, each read for one area of life."),
        ("Ashtakavarga", "Points each sign receives from the planets; 28 is an even share."),
        ("Tara Bala", "The day's star counted from your birth star, read as supportive or not. A day runs from sunrise to sunrise."),
        ("Chandra Bala", "The day's Moon sign counted from your own Moon sign."),
    ]

    /// What a house's matters are, as the object of a sentence ("…draws on friends, networks and gains").
    static let along = ["your own aims and the way you present yourself", "money, family and speech", "your own effort, skills and siblings",
                        "home, roots and inner ease", "creativity, children and study", "daily work, service and problems to solve",
                        "partners and dealings with others", "upheaval, research and shared money", "teachers, belief and long journeys",
                        "career and public standing", "friends, networks and gains", "distance, rest and spending"]

    /// A house's matters as a short name, for lists.
    static let areas = ["self", "money", "effort", "home", "creativity", "daily work",
                        "partnership", "change", "belief", "career", "gains", "retreat"]
}

extension AstralEngine {
    /// The reading for a chart. `shadbala` and `houses` are the same values the Strength screen
    /// shows; the reading never recomputes them.
    /// `today` (YYYY-MM-DD) places the Sade Sati window; it defaults to the device's date.
    public static func reading(for k: Kundli, shadbala: Shadbala, houses: HouseStrength, time: ReadingTime = .known,
                               today: String? = nil) -> Reading {
        ReadingBuilder(k: k, shadbala: shadbala, houses: houses, time: time, today: today ?? ReadingBuilder.todayKey()).build()
    }
}

private struct ReadingBuilder {
    let k: Kundli
    let shadbala: Shadbala
    let houses: HouseStrength
    let time: ReadingTime
    let today: String

    static func todayKey() -> String {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: Date())
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    func build() -> Reading {
        Reading(topics: [
            topic("glance", "Your signatures", glance),
            topic("self", "Self", self_),
            topic("home", "Home", { house(4, "home and roots", rule: "home", into: "your home life",
                                         significator: ("Moon", "home and the mother")) + karaka("Matrukaraka") }),
            topic("love", "Love, creativity and learning", { house(5, "love, creativity and learning", rule: "love",
                                                                  into: "romance, creativity and learning") + karaka("Putrakaraka") }),
            topic("relationships", "Relationships", relationships),
            topic("work", "Work", work),
            topic("resources", "Resources", resources),
            topic("fortune", "Fortune and belief", { house(9, "fortune, teachers and belief", rule: "fortune",
                                                         into: "what you believe and who teaches you") + yogi() }),
            topic("courage", "Courage and communication", { house(3, "courage, effort and communication", rule: "courage",
                                                                 into: "how you take initiative",
                                                                 significator: ("Mars", "courage and siblings")) + karaka("Bhratrukaraka") }),
            topic("change", "Change and shared resources", { house(8, "change and shared resources", rule: "change", into: "times of change") }),
            topic("retreat", "Retreat and faraway places", { house(12, "retreat and faraway places", rule: "retreat",
                                                                into: "rest, distance and letting go") }),
            topic("planets", "Your planets", planets),
            topic("yogas", "Yogas", yogas),
            topic("period", "The current chapter", period),
        ])
    }

    /// Drops the sentences that rest on an unknown birth time, and says so once.
    private func topic(_ id: String, _ title: String, _ make: () -> [(Reading.Statement, Bool)]) -> Reading.Topic {
        let all = make()
        let kept = all.filter { !(time.isUnknown && $0.1) }.map(\.0)
        let dropped = all.count - kept.count
        let lit: [String: [Int]] = ["self": [1], "home": [4], "love": [5], "relationships": [7], "work": [10, 6],
                                    "resources": [2, 11], "fortune": [9], "courage": [3], "change": [8], "retreat": [12]]
        let ideaID: String? = switch id {
        case "self": "self.ruler"
        case "relationships": kept.first { $0.id == "rel.rank" && $0.text.contains("strongest of") }?.id ?? "rel.lord"
        case "resources": "res.lord"
        case "period": "per.houses"
        case "glance", "planets", "yogas": nil
        default: "\(id).lord"
        }
        return Reading.Topic(id: id, title: title, statements: kept,
                             omitted: dropped == 0 ? nil : kept.isEmpty ? "This rests on your rising sign, so it waits for a birth time."
                                : "Some of this rests on your rising sign, so it waits for a birth time.",
                             litHouses: lit[id] ?? [], idea: kept.contains { $0.id == ideaID } ? ideaID : nil)
    }

    // MARK: Topics

    /// Your signatures: the birth star, the two zodiacs, the Moon at birth, the soul planet and
    /// vargottama. The other signatures sit with the topic they speak to, once each.
    private func glance() -> [(Reading.Statement, Bool)] {
        let sig = k.signatures, star = sig.birthStar
        let moon = k.planet("Moon")
        var out: [(Reading.Statement, Bool)] = []
        out.append((s("glance.star", "Your birth star is \(star.nakshatra), the star the Moon was in when you were born. In the real sky: \(star.stars). Its name sound, the syllable traditionally used to begin a name, is \(star.nameSyllable).",
                      facts: ["The Moon at \(moon.dms) \(moon.sign), in pada \(star.pada) of \(star.nakshatra).",
                              "\(star.nakshatra) is ruled by \(star.lord); deity: \(star.deity)."],
                      source: "Birth star (janma nakshatra), traditional", time: false, calc: .signatures, planets: ["Moon"]), false))
        let shift = sig.zodiacShift
        if let sun = shift.bodies["Sun"] {
            let text = sun.changed
                ? "In Western astrology your Sun is in \(sun.tropicalSign); in the Vedic zodiac this app uses, it's in \(sun.siderealSign). The two zodiacs now sit \(shift.ayanamsaDms) apart."
                : "Your Sun is in \(sun.siderealSign) in both the Western and the Vedic zodiacs, which now sit \(shift.ayanamsaDms) apart."
            let rows = ["Sun", "Moon", "Ascendant"].compactMap { n in
                shift.bodies[n].map { "\(cap(name(n))): \($0.tropicalDms) \($0.tropicalSign) in the Western zodiac, \($0.siderealDms) \($0.siderealSign) in the Vedic." }
            }
            out.append((s("glance.zodiac", text, facts: rows + [String(format: "The gap (the ayanamsa) grows by one degree about every %.0f years.", shift.yearsPerDegree)],
                          source: "Sidereal and tropical zodiacs, ayanamsa", time: false, calc: .signatures, planets: ["Sun", "Moon"]), false))
        }
        let symbol = star.symbol.prefix(1).lowercased() + star.symbol.dropFirst()
        let span = Zodiac.nakshatraSpan, startLon = Double(star.nakshatraIndex) * span
        let startIn = startLon - Double(Int(startLon / 30)) * 30, endIn = startIn + span
        out.append((s("sig.star", "In tradition, \(star.nakshatra)'s symbol is the \(symbol); its shakti, \(star.shakti); its animal, \(star.animal); its gana, \(star.gana). Its four padas sound \(and(star.padaSyllables)).",
                      facts: ["\(star.nakshatra) runs from \(dm(startIn)) to \(dm(endIn)) \(Zodiac.signs[Int(startLon / 30)]); the Moon at \(dm(moon.degreeInSign)) is in its \(nth(star.pada)) quarter (pada)."],
                      source: "Nakshatra attributes, traditional", time: false, calc: .planet("Moon"), planets: ["Moon"], specialist: true), false))
        let phase = sig.lunarPhase
        let lit = Int((phase.illumination * 100).rounded())
        let kshina = moonIsKshina(k)
        let gap = phase.elongation < 180 ? "\(Int(phase.elongation.rounded()))° ahead of" : "\(Int((360 - phase.elongation).rounded()))° behind"
        out.append((s("glance.moon", "You were born under a \(phase.phase.contains("Moon") ? phase.phase : phase.phase + " Moon"), \(lit)% lit and \(phase.waxing ? "waxing" : "waning"). \(phase.meaning)"
                        + (kshina ? " In Parashari astrology a Moon this close to the Sun is weak (kshina) and counts as a natural malefic." : ""),
                      facts: ["The Moon was \(gap) the Sun."] + (kshina ? ["Within 72° of the Sun, either side, the Moon is kshina."] : []),
                      source: kshina ? "Lunation phases, Rudhyar; kshina Moon, BPHS" : "Lunation phases, Rudhyar",
                      time: false, calc: .signatures, planets: ["Moon", "Sun"]), false))
        out += karaka("Atmakaraka")
        if !sig.vargottama.isEmpty {
            let list = and(sig.vargottama.map { $0 == "Ascendant" ? "your Ascendant" : name($0) })
            let rows = sig.vargottama.map { b in "\(b == "Ascendant" ? "Ascendant" : cap(name(b))): \(b == "Ascendant" ? k.ascendant.sign : k.planet(b).sign) in both the birth chart (D1) and the navamsa (D9)." }
            out.append((s("sig.vargottama", "\(cap(list)) \(sig.vargottama.count == 1 ? "sits" : "sit") in the same sign in your birth chart and its ninth division (navamsa), which tradition calls vargottama and reads as added steadiness.",
                          facts: rows, source: "Vargottama, BPHS",
                          time: sig.vargottama.contains("Ascendant"), calc: .signatures,
                          planets: sig.vargottama.filter { $0 != "Ascendant" }, specialist: true), sig.vargottama.contains("Ascendant")))
        }
        return out
    }

    /// One of Jaimini's chara karakas, in the topic it speaks to.
    private func karaka(_ role: String) -> [(Reading.Statement, Bool)] {
        let all = k.signatures.charaKarakas
        guard let i = all.firstIndex(where: { $0.role == role }) else { return [] }
        let kk = all[i], p = kk.planet, t = firstTwo(p)
        let text: String = switch role {
        case "Atmakaraka": "In Jaimini's scheme, \(name(p)) is your Atmakaraka, the soul's planet: \(t) sit close to what matters most to you."
        case "Amatyakaraka": "In Jaimini's scheme, \(name(p)) is your Amatyakaraka, the planet of career and counsel: work that uses \(t) suits you."
        case "Bhratrukaraka": "In Jaimini's scheme, \(name(p)) is your Bhratrukaraka, the planet of siblings and allies: the people who back you often bring \(t)."
        case "Matrukaraka": "In Jaimini's scheme, \(name(p)) is your Matrukaraka, the planet of the mother: the care that steadies you carries \(t)."
        case "Putrakaraka": "In Jaimini's scheme, \(name(p)) is your Putrakaraka, the planet of children and creativity: what you make and teach carries \(possessive(p)) \(t)."
        case "Gnatikaraka": "In Jaimini's scheme, \(name(p)) is your Gnatikaraka, the planet of rivals and obstacles: friction often arrives through matters of \(t)."
        case "Darakaraka": "In Jaimini's scheme, \(name(p)) is your Darakaraka, the planet of the spouse: tradition looks for \(t) in the partner you choose."
        default: "In Jaimini's scheme, \(name(p)) is your \(role), \(kk.meaning)."
        }
        let place = i == 0 ? "the furthest through its sign of the seven" : i == all.count - 1 ? "the least far through its sign of the seven"
            : "\(nth(i + 1)) furthest through its sign of the seven"
        return [(s("karaka.\(role)", cap(text),
                   facts: ["\(cap(name(p))) at \(kk.dms) \(kk.sign), \(place)."],
                   source: "Chara karakas, Jaimini Sutras", time: false, calc: .planet(p), planets: [p], specialist: true), false)]
    }

    /// The Yogi and Avayogi planets, read with fortune.
    private func yogi() -> [(Reading.Statement, Bool)] {
        let y = k.signatures.yogi
        var facts = ["Yogi point at \(y.yogiPoint.dms) \(y.yogiPoint.sign), in \(y.yogiPoint.nakshatra), whose lord is \(name(y.yogi.planet)).",
                     "Avayogi point at \(y.avayogiPoint.dms) \(y.avayogiPoint.sign), in \(y.avayogiPoint.nakshatra), whose lord is \(name(y.avayogi.planet))."]
        if y.duplicateYogi.planet != y.yogi.planet {
            facts.append("\(cap(name(y.duplicateYogi.planet))), ruler of \(y.yogiPoint.sign), counts as a second Yogi planet (the duplicate Yogi).")
        }
        return [(s("sig.yogi", "Your Yogi planet is \(name(y.yogi.planet)), which tradition credits with ease and luck when its periods run; your Avayogi, \(name(y.avayogi.planet)), is where friction tends to come from.",
                   facts: facts, source: "Yogi point (the Sun and Moon plus 93° 20′), traditional", time: false,
                   calc: .planet(y.yogi.planet), planets: [y.yogi.planet, y.avayogi.planet], specialist: true), false)]
    }

    /// The planets not already read above, each with its placement reading.
    private func planets() -> [(Reading.Statement, Bool)] {
        ["Mercury", "Mars", "Jupiter", "Saturn", "Rahu", "Ketu"].map { p in
            let pl = k.planet(p)
            let facts = [pos(p) + "."] + (["Rahu", "Ketu"].contains(p) ? [] : [dignityFact(p)])
            if let r = narrative(p) ?? Placements.reading(p, signIndex: pl.signIndex) {
                return (s("planets.\(p)", r, facts: facts, source: Reading.placementSource, time: false, calc: .planet(p),
                          rule: "planets", title: "\(p) in \(pl.sign)", planets: [p]), false)
            }
            let dignity = ["Rahu", "Ketu"].contains(p) ? "" : ", \(Self.dignity(pl.dignity))"
            return (s("planets.\(p)", "\(name(p, start: true)) sits in \(pl.sign)\(dignity). Traditionally, it carries \(ReadingTables.themes(p)).",
                      facts: facts, source: "Sign, dignity and natural significations, BPHS",
                      time: false, calc: .planet(p), rule: "planets", title: "\(p) in \(pl.sign)", planets: [p]), false)
        }
    }

    /// Each yoga found. The favourable ones belong to the reading; a challenging yoga and the doshas
    /// keep their context in Detailed only and stay out of the saved reading.
    private func yogas() -> [(Reading.Statement, Bool)] {
        var out: [(Reading.Statement, Bool)] = []
        let good = k.yogas.filter { !$0.nature.contains("Inauspicious") }
        if good.isEmpty {
            out.append((s("yogas.none", "No favourable yoga checked here forms in this chart; the placements above carry its story.",
                          facts: ["Checked: the five Pancha Mahapurusha yogas, Gaja Kesari, Budhaditya, Chandra-Mangala, the three Vipreet Raja yogas and Dhana Yoga."],
                          source: "Yogas, BPHS and the Parashari tradition", time: true, calc: .planets), true))
        }
        for y in k.yogas {
            let challenging = y.nature.contains("Inauspicious")
            let bodies = y.planet.components(separatedBy: " & ").reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
            var st = s("yogas.\(y.name)", y.description, facts: bodies.map { pos($0) + "." } + ["Classed as \(y.nature.lowercased())."],
                       source: Self.yogaSource(y.name), time: true, calc: .planet(bodies.first ?? "Moon"), rule: "yogas",
                       title: y.name, planets: bodies, specialist: challenging)
            st.saved = !challenging
            out.append((st, true))
        }
        // The doshas, moved here from Story & Yogas (FB-08 C1).
        let md = k.mangalDosha, d = md.details
        let froms = [("your Ascendant", d.fromLagnaHouse, d.isFromLagna), ("your Moon", d.fromMoonHouse, d.isFromMoon),
                     ("Venus", d.fromVenusHouse, d.isFromVenus)].filter { $0.2 }.map { "\(nth($0.1)) from \($0.0)" }
        let mangalText = !md.hasDosha
            ? "Mars sits in none of the Mangal Dosha houses (the 1st, 2nd, 4th, 7th, 8th and 12th) from your Ascendant, Moon or Venus, so this chart has no Mangal Dosha."
            : "Mars sits \(and(froms)), which meets the Mangal Dosha rule" + (md.isCancelled ? "; a traditional cancellation also applies, so tradition counts it cancelled." : ", rated \(md.severity.lowercased()).")
        var mangal = s("yogas.mangal", mangalText,
                       facts: [pos("Mars") + ".", "Counted from the Ascendant, Mars is \(nth(d.fromLagnaHouse)); from the Moon, \(nth(d.fromMoonHouse)); from Venus, \(nth(d.fromVenusHouse))."] + md.cancellations,
                       source: "Mangal (Kuja) Dosha, Parashari tradition", time: true, calc: .planet("Mars"), rule: "yogas.dosha",
                       title: "Mangal Dosha", planets: ["Mars"], specialist: true)
        mangal.saved = false
        out.append((mangal, true))
        let ks = k.kaalSarp
        var kaal = s("yogas.kaalSarp", ks.description, facts: [pos("Rahu") + ".", pos("Ketu") + "."],
                     source: "Kaal Sarp, modern tradition (not in BPHS)", time: true, calc: .houses, rule: "yogas.dosha",
                     title: "Kaal Sarp", planets: ["Rahu", "Ketu"], specialist: true)
        kaal.saved = false
        out.append((kaal, true))
        return out
    }

    static func yogaSource(_ name: String) -> String {
        if name.contains("Pancha Mahapurusha") { return "Pancha Mahapurusha yogas, BPHS" }
        if name.hasPrefix("Gaja Kesari") { return "Gaja Kesari Yoga, BPHS" }
        if name.hasPrefix("Kemadruma") { return "Kemadruma Yoga, BPHS" }
        if name.hasPrefix("Dhana") { return "Dhana yogas, BPHS" }
        if name.contains("Vipreet") { return "Vipreet Raja yogas, Parashari tradition" }
        return "\(name), Parashari tradition"
    }

    private func self_() -> [(Reading.Statement, Bool)] {
        let asc = k.ascendant
        let lord = Zodiac.lords[asc.signIndex]
        let lp = k.planet(lord)
        var out: [(Reading.Statement, Bool)] = []
        if let r = narrative("Ascendant") {
            out.append((s("self.rising", r, facts: ["Ascendant at \(asc.dms) \(asc.sign), in pada \(asc.pada) of \(asc.nakshatra)."],
                          source: Reading.placementSource, time: true, calc: .houses, title: "\(asc.sign) rising"), true))
        }
        out.append((s("self.ruler", lordText("self.ruler", n: 1, lord: lord, m: lp.house),
                      facts: ["\(asc.sign) rising is ruled by \(name(lord)).", pos(lord) + "; " + dignityFact(lord, short: true)],
                      source: Self.lordsSource, time: true, calc: .planet(lord), planets: [lord]), true))
        if let sb = strength(lord) {
            let rank = planetRank(sb.rank).map { ", \($0)" } ?? ""
            out.append((s("self.rulerStrength", "\(name(lord, start: true)) is \(StrengthWords.fromMinimum(sb.ratio, whose: "its classical"))\(atRecordedTime)\(rank).",
                          facts: [String(format: "Shadbala %.2f× its minimum, %@ of your seven planets.", sb.ratio, nth(sb.rank))],
                          source: Self.shadbalaSource, time: true, calc: .planets, planets: [lord]), true))
        }
        for body in ["Moon", "Sun"] {
            if let r = narrative(body) {
                out.append((s("self.\(body.lowercased())", r, facts: placementFacts(body), source: Reading.placementSource, time: false,
                              calc: .planet(body), title: "The \(body) in \(k.planet(body).sign)", planets: [body]), false))
            }
        }
        out += aspects(on: [1], rule: "self.aspects", area: "how you carry yourself")
        let ar = k.signatures.arudhaLagna
        let away = pyMod(lp.signIndex - asc.signIndex, 12)
        let raw = (lp.signIndex + away) % 12
        let moved = Zodiac.signs[raw] != ar.sign
        out.append((s("sig.arudha", "Your Arudha Lagna, how the world tends to see you, falls in \(ar.sign), your \(nth(ar.house)) house.",
                      facts: ["Your chart's ruler, \(name(lord)), sits \(nth(away + 1)) from your Ascendant; counting as far again from it reaches \(Zodiac.signs[raw])"
                              + (moved ? ", which falls in the 1st or 7th, so the Arudha moves to the 10th from there." : ".")],
                      source: "Arudha Lagna, BPHS", time: true, calc: .houses, planets: [lord], specialist: true), true))
        return out
    }

    private func house(_ n: Int, _ area: String, rule: String, into: String,
                       significator sig: (String, String)? = nil) -> [(Reading.Statement, Bool)] {
        let h = house(n)
        var out: [(Reading.Statement, Bool)] = []
        if let r = rankSentence(h, area: area, id: "\(rule).rank") { out.append((r, true)) }
        out.append((lordSentence(h, rule: "\(rule).lord"), true))
        if let sig { out.append((significator(sig.0, rule: "\(rule).significator", of: sig.1), false)) }
        out += occupants(h, rule: "\(rule).occupants", into: into)
        out += aspects(on: [n], rule: "\(rule).aspects", area: into)
        return out
    }

    private func work() -> [(Reading.Statement, Bool)] {
        let h = house(10)
        var out: [(Reading.Statement, Bool)] = []
        if let r = rankSentence(h, area: "career and standing", id: "work.rank") { out.append((r, true)) }
        out.append((lordSentence(h, rule: "work.lord"), true))
        out += occupants(h, rule: "work.occupants", into: "how you work")
        out += aspects(on: [10], rule: "work.aspects", area: "how you work")
        if let r = rankSentence(house(6), area: "daily work and service", id: "work.daily") { out.append((r, true)) }
        out += karaka("Amatyakaraka") + karaka("Gnatikaraka")
        return out
    }

    private func relationships() -> [(Reading.Statement, Bool)] {
        let h = house(7)
        var out: [(Reading.Statement, Bool)] = []
        if let r = rankSentence(h, area: "partnership", id: "rel.rank") { out.append((r, true)) }
        out.append((lordSentence(h, rule: "rel.lord"), true))
        let inside = h.influences.filter { $0.aspect == 0 }.map { name($0.planet) }
        out.append((s("rel.partner", "Tradition pictures a partner for a 7th house in \(h.sign) as \(Placements.partners[h.signIndex]). Read it as a type you may be drawn to, not a forecast.",
                      facts: ["Your 7th house is \(h.sign), ruled by \(name(h.lord)) in \(k.planet(h.lord).sign)"
                              + (inside.isEmpty ? "; no planet sits in it." : "; \(and(inside)) \(inside.count == 1 ? "sits" : "sit") in it.")],
                      source: "7th-house sign, traditional descriptions of partners", time: true, calc: .houses,
                      title: "Your partner, as tradition pictures them", planets: [h.lord]), true))
        out.append((significator("Venus", rule: "rel.venus", of: "partnership"), false))
        if let r = narrative("Venus") {
            out.append((s("rel.venusReading", r, facts: placementFacts("Venus"), source: Reading.placementSource, time: false,
                          calc: .planet("Venus"), title: "Venus in \(k.planet("Venus").sign)", planets: ["Venus"]), false))
        }
        out += occupants(h, rule: "rel.occupants", into: "your partnerships")
        out += aspects(on: [7], rule: "rel.aspects", area: "partnership")
        let up = k.signatures.upapadaLagna
        let twelfth = house(12)
        out.append((s("sig.upapada", "Your Upapada Lagna, read as the mirror of committed partnership, falls in \(up.sign), your \(nth(up.house)) house.",
                      facts: ["The Upapada is the Arudha of your 12th house, \(twelfth.sign), whose ruler \(name(twelfth.lord)) is in \(k.planet(twelfth.lord).sign)."],
                      source: "Upapada Lagna, BPHS", time: true, calc: .houses, planets: [twelfth.lord], specialist: true), true))
        out += karaka("Darakaraka")
        return out
    }

    private func resources() -> [(Reading.Statement, Bool)] {
        let h2 = house(2), h11 = house(11)
        var out: [(Reading.Statement, Bool)] = []
        if let r = rankSentence(h2, area: "money and family", id: "res.rank") { out.append((r, true)) }
        if let r = rankSentence(h11, area: "gains and networks", id: "res.rank.11") { out.append((r, true)) }
        if h2.lord == h11.lord {
            let m = h2.lordHouse
            let text = [2, 11].contains(m)
                ? "\(name(h2.lord, start: true)) rules both your 2nd and 11th houses and sits in your \(nth(m)), one of the two, so money and gains feed each other."
                : "\(name(h2.lord, start: true)) rules both your 2nd and 11th houses and sits in your \(nth(m)), so money and gains both run through \(ReadingTables.along[m - 1])."
            out.append((s("res.lord", text,
                          facts: ["\(h2.sign) (your 2nd house) and \(h11.sign) (your 11th) are both ruled by \(name(h2.lord)).",
                                  pos(h2.lord) + "; " + dignityFact(h2.lord, short: true)],
                          source: Self.lordsSource, time: true, calc: .planet(h2.lord), planets: [h2.lord]), true))
        } else {
            out.append((lordSentence(h2, rule: "res.lord"), true))
            // Its own id, so both lords are shown; the rule is still res.lord.
            out.append((lordSentence(h11, rule: "res.lord.11"), true))
        }
        out.append((significator("Jupiter", rule: "res.jupiter", of: "wealth"), false))
        func share(_ b: Int) -> String { b >= 34 ? "well above" : b > 28 ? "above" : b == 28 ? "at" : b >= 22 ? "below" : "well below" }
        out.append((s("res.points", "Your 2nd house receives \(h2.bindus) Ashtakavarga points, \(share(h2.bindus)) the even share of 28; your 11th receives \(h11.bindus), \(share(h11.bindus)) it.",
                      facts: ["Points by sign: \(h2.sign) (2nd) \(h2.bindus), \(h11.sign) (11th) \(h11.bindus), out of 337 across the chart."],
                      source: "Sarvashtakavarga, BPHS", time: true, calc: .houses), true))
        out += aspects(on: [2, 11], rule: "res.aspects", area: "your resources")
        return out
    }

    private func period() -> [(Reading.Statement, Bool)] {
        guard let run = k.dashas.currentRunning else { return [] }
        let md = run.mahadasha, ad = run.antardasha
        var out: [(Reading.Statement, Bool)] = []
        let until: String = {
            guard !time.isUnknown, let date = Self.longDate(run.adEnd) else { return "" }
            if let w = time.window, let perMinute = time.dashaDaysPerMinute {
                let days = Int((Double(w) * perMinute).rounded())
                if days >= 1 { return " until \(date), give or take \(days) day\(days == 1 ? "" : "s")" }
            }
            return " until \(date)"
        }()
        var note: String? = nil
        if time.window != nil { note = "Depends on the birth time: the dates move with it." }
        if time.isUnknown { note = "Dates need a birth time, so none are given." }
        var now = Reading.Statement(id: "per.now", rule: "per.now",
                                    text: "You're in a \(md) chapter, with a \(ad) sub-chapter\(until).",
                                    facts: ["Vimshottari: \(md) Mahadasha until \(Self.longDate(run.mdEnd) ?? run.mdEnd); \(ad) Antardasha until \(Self.longDate(run.adEnd) ?? run.adEnd)."],
                                    source: "Vimshottari dasha, BPHS", timeNote: note, calculation: .dashas)
        now.planets = md == ad ? [md] : [md, ad]
        out.append((now, false))
        let ruled = houses.houses.filter { $0.lord == md }.map(\.house)
        let sits = k.planet(md).house
        let text: String
        if ruled.isEmpty {
            text = "\(name(md, start: true)) rules no sign, so its chapter gives the results of where it sits: your \(nth(sits)) house, \(ReadingTables.along[sits - 1])."
        } else {
            let hs = ruled.map(nth)
            let list = hs.count == 1 ? "your \(hs[0]) house" : "your \(and(hs)) houses"
            let areas = and(ruled.map { ReadingTables.areas[$0 - 1] })
            text = ruled.contains(sits)
                ? "\(name(md, start: true)) rules \(list) (\(areas)) and sits in your \(nth(sits)), so this chapter puts \(areas) at the front."
                : "\(name(md, start: true)) rules \(list) (\(areas)) and sits in your \(nth(sits)), so this chapter puts \(areas) at the front, worked out through \(ReadingTables.along[sits - 1])."
        }
        out.append((s("per.houses", text,
                      facts: (ruled.isEmpty ? [] : ["\(cap(name(md))) rules " + and(ruled.map { "\(house($0).sign) (\(nth($0)))" }) + "."])
                        + [pos(md) + "."],
                      source: "Dasha lord's houses, BPHS", time: true, calc: .dashas, planets: [md]), true))
        let bb = k.signatures.bhriguBindu
        let moon = k.planet("Moon"), rahu = k.planet("Rahu")
        out.append((s("sig.bhrigu", "Your destiny point (Bhrigu Bindu), midway between the Moon and Rahu, is at \(bb.sign) \(bb.dms) in \(bb.nakshatra), your \(nth(bb.house)) house; tradition watches it when Jupiter or Saturn cross it.",
                      facts: ["The Moon at \(moon.dms) \(moon.sign) and Rahu at \(rahu.dms) \(rahu.sign); counted forward from Rahu, the midpoint is \(bb.dms) \(bb.sign)."],
                      source: "Bhrigu Bindu, traditional", time: true, calc: .dashas, planets: ["Moon", "Rahu"], specialist: true), true))
        let ss = k.sadeSati
        if ss.status == "Active" {
            // The window's end comes from the life scan, which may still be running.
            let window = k.lifeEvents.windows.first { $0.start <= today && today <= $0.end }
            let until = window.map { " It runs until \(Self.dayDate($0.end) ?? $0.end)." } ?? ""
            out.append((s("per.sadeSati", "\(ss.description)\(until)",
                          facts: ["Saturn is in \(ss.transitSaturnSign), \(nth(ss.relativeHouse)) from your Moon in \(ss.natalMoonSign).", "Phase: \(ss.phase)."],
                          source: "Sade Sati, Saturn's transit around the natal Moon", time: false, calc: .signatures, title: "Sade Sati",
                          planets: ["Saturn", "Moon"]), false))
        } else if let next = k.lifeEvents.windows.first(where: { $0.start > today }), let when = Self.monthYear(next.start) {
            out.append((s("per.sadeSati", "Sade Sati, Saturn's seven and a half years around your Moon sign, is not running now; the next begins in \(when).",
                          facts: ["Saturn is in \(ss.transitSaturnSign), \(nth(ss.relativeHouse)) from your Moon in \(ss.natalMoonSign); Sade Sati runs while it is 12th, 1st or 2nd from it."],
                          source: "Sade Sati, Saturn's transit around the natal Moon", time: false, calc: .signatures, title: "Sade Sati",
                          planets: ["Saturn", "Moon"]), false))
        }
        out.append((s("per.themes", md == ad ? "\(possessive(md, start: true)) chapter favours \(firstTwo(md))."
                                             : "\(possessive(md, start: true)) chapter favours \(firstTwo(md)); the \(ad) sub-chapter adds \(firstTwo(ad)).",
                      facts: ([md] + (md == ad ? [] : [ad])).map { "\(cap(name($0))) signifies \(ReadingTables.themes($0))." },
                      source: "Natural significations (karakatva), BPHS", time: false, calc: .dashas, planets: md == ad ? [md] : [md, ad]), false))
        return out
    }

    // MARK: Shared sentences

    /// A house's rank, said only when it means something: the top three stand out, the bottom
    /// three sit further back, the rest go unremarked (the rank stays in the lord's evidence).
    private func rankSentence(_ h: HouseStrength.House, area: String, id: String) -> Reading.Statement? {
        let where_: String
        switch h.rank {
        case 1: where_ = "is the strongest of your twelve houses: its matters stand out in your life"
        case 2, 3: where_ = "is among your three strongest houses: its matters stand out in your life"
        case 10...12: where_ = "is among your three quietest houses: its matters sit further in the background"
        default: return nil
        }
        return s(id, "Your \(nth(h.house)) house, \(area), \(where_).",
                 facts: [String(format: "%.1f rupas of Bhava Bala, %@ of 12 in this chart.", h.rupas, nth(h.rank))],
                 source: Self.balaSource, time: true, calc: .houses)
    }

    /// What a house's ruler does from where it sits, worded for its topic.
    private func lordText(_ rule: String, n: Int, lord: String, m: Int) -> String {
        let L = name(lord, start: true), P = ReadingTables.along[m - 1]
        if m == n && rule != "self.ruler" {
            return "\(L) rules your \(nth(n)) house and sits in it, which tradition reads as a well-anchored house: \(ReadingTables.along[n - 1]) stay in your own hands."
        }
        switch rule {
        case "self.ruler": return "Your chart's ruler, \(name(lord)), sits in your \(nth(m)) house, so \(P) take a central place in your life."
        case "home.lord": return "\(L) rules your 4th house and sits in your \(nth(m)), so home life is bound up with \(P)."
        case "love.lord": return "\(L) rules your 5th house and sits in your \(nth(m)), so romance and creative work draw on \(P)."
        case "rel.lord": return "\(L) rules your 7th house and sits in your \(nth(m)), so partners often come into your life through \(P)."
        case "work.lord": return "\(L) rules your 10th house and sits in your \(nth(m)), so your career draws on \(P)."
        case "res.lord": return "\(L) rules your 2nd house and sits in your \(nth(m)), so earnings and family resources run through \(P)."
        case "res.lord.11": return "\(L) rules your 11th house and sits in your \(nth(m)), so gains and friendships come through \(P)."
        case "fortune.lord": return "\(L) rules your 9th house and sits in your \(nth(m)), so teachers and good fortune tend to arrive through \(P)."
        case "courage.lord": return "\(L) rules your 3rd house and sits in your \(nth(m)), so your initiative goes most readily into \(P)."
        case "change.lord": return "\(L) rules your 8th house and sits in your \(nth(m)), so times of change tend to centre on \(P)."
        case "retreat.lord": return "\(L) rules your 12th house and sits in your \(nth(m)), so rest and letting go are tied up with \(P)."
        default: return "\(L) rules your \(nth(n)) house and sits in your \(nth(m)), linking the two."
        }
    }

    private func lordSentence(_ h: HouseStrength.House, rule: String) -> Reading.Statement {
        s(rule, lordText(rule, n: h.house, lord: h.lord, m: h.lordHouse),
          facts: ["Your \(nth(h.house)) house, \(h.sign), is ruled by \(name(h.lord)).",
                  pos(h.lord) + "; " + dignityFact(h.lord, short: true),
                  String(format: "Your %@ house has %.1f rupas of Bhava Bala, %@ of 12.", nth(h.house), h.rupas, nth(h.rank))],
          source: Self.lordsSource, time: true, calc: .planet(h.lord), planets: [h.lord])
    }

    /// Sign and strength side by side, never added: "Venus, the planet of partnership, sits in
    /// Pisces, the sign tradition reads as its best. Its strength is 3% below its classical minimum."
    private func significator(_ planet: String, rule: String, of matter: String) -> Reading.Statement {
        let p = k.planet(planet)
        var text = "\(name(planet, start: true)), the planet of \(matter), sits in \(p.sign), \(Self.dignity(p.dignity))."
        var facts = placementFacts(planet)
        if !time.isUnknown, let sb = strength(planet) {
            let rank = planetRank(sb.rank).map { ", \($0)" } ?? ""
            text += " Its strength is \(StrengthWords.fromMinimum(sb.ratio, whose: "its classical"))\(atRecordedTime)\(rank)."
            facts.append(String(format: "Shadbala %.2f× its minimum, %@ of your seven planets.", sb.ratio, nth(sb.rank)))
        }
        var st = Reading.Statement(id: rule, rule: rule, text: text, facts: facts,
                                   source: "Natural significators (karakas), BPHS; dignity; Shadbala",
                                   timeNote: time.window != nil ? "Its strength is at the recorded time; the sign holds." : nil,
                                   calculation: .planet(planet))
        st.planets = [planet]
        return st
    }

    private func occupants(_ h: HouseStrength.House, rule: String, into: String) -> [(Reading.Statement, Bool)] {
        h.influences.filter { $0.aspect == 0 }.map { i in
            (s("\(rule).\(i.planet)", "\(name(i.planet, start: true)) in your \(nth(h.house)) house brings \(firstTwo(i.planet)) into \(into).",
               facts: ["\(cap(name(i.planet))) at \(k.planet(i.planet).dms) \(h.sign), in \(k.planet(i.planet).nakshatra): \(plainFacts(i.facts, house: h.house, planet: i.planet))."],
               source: "House occupants, BPHS", time: true, calc: .planet(i.planet), rule: rule, planets: [i.planet]), true)
        }
    }

    /// Planets that look at a house (drishti) by sign, including the app's selected node convention.
    private func aspects(on houseNumbers: [Int], rule: String, area: String) -> [(Reading.Statement, Bool)] {
        houseNumbers.compactMap { n -> (Reading.Statement, Bool)? in
            let h = house(n)
            let looking = h.influences.filter { $0.aspect > 0 }
            guard !looking.isEmpty else { return nil }
            let from = Set(looking.map { k.planet($0.planet).house })
            let text: String
            if looking.count == 1, let i = looking.first {
                text = "\(name(i.planet, start: true)) looks at your \(nth(n)) house from your \(nth(from.first!)), bringing its \(ReadingTables.key[i.planet] ?? "influence") to \(area)."
            } else {
                let names = and(looking.enumerated().map { j, i in name(i.planet, start: j == 0) })
                let brings = and(looking.map { "\(possessive($0.planet)) \(ReadingTables.key[$0.planet] ?? "influence")" })
                text = (from.count == 1 ? "\(names) \(looking.count == 2 ? "both" : "all") look at your \(nth(n)) house from your \(nth(from.first!)), bringing "
                                        : "\(names) look at your \(nth(n)) house, bringing ") + "\(brings) to \(area)."
            }
            let facts = looking.map { i in
                "\(cap(name(i.planet))) at \(k.planet(i.planet).dms) \(k.planet(i.planet).sign), your \(nth(k.planet(i.planet).house)) house, by its \(nth(i.aspect))-sign aspect: \(plainFacts(i.facts, house: n, planet: i.planet))."
            }
            let source = looking.contains { $0.planet == "Rahu" }
                ? "Graha drishti by sign, Astral node convention (Rahu 5th, 7th, 9th)"
                : "Graha drishti by sign, BPHS"
            return (s("\(rule).\(n)", text, facts: facts, source: source, time: true,
                      calc: .houses, rule: rule, planets: looking.map(\.planet)), true)
        }
    }

    // MARK: Helpers

    private func s(_ id: String, _ text: String, facts: [String], source: String, time dependsOnTime: Bool,
                   calc: Reading.Calculation, rule: String? = nil, title: String? = nil, planets: [String] = [],
                   specialist: Bool = false) -> Reading.Statement {
        Reading.Statement(id: id, rule: rule ?? id.components(separatedBy: ".").prefix(2).joined(separator: "."), text: text,
                          facts: facts, source: source, timeNote: dependsOnTime ? time.ascendantNote : nil, calculation: calc,
                          title: title, specialist: specialist, planets: planets)
    }

    private var atRecordedTime: String { time.window != nil ? " at the recorded time" : "" }

    private func house(_ n: Int) -> HouseStrength.House { houses.houses.first { $0.house == n }! }
    private func strength(_ planet: String) -> Shadbala.Planet? { shadbala.planets.first { $0.planet == planet } }

    /// A planet's Shadbala rank, said only when it means something.
    private func planetRank(_ rank: Int) -> String? {
        switch rank {
        case 1: "the strongest of your seven planets"
        case 2, 3: "among your three strongest planets"
        case 5...7: "among your three quietest planets"
        default: nil
        }
    }

    /// The placement reading whose title names this body ("… · Ascendant in Aquarius").
    private func narrative(_ body: String) -> String? {
        k.narrative.first { $0.title.components(separatedBy: " · ").last?.hasPrefix("\(body) in") == true }?.body
    }

    /// Where a planet stands: "Saturn at 11° 32' 06" Aquarius, in Shatabhisha, your 1st house".
    private func pos(_ p: String) -> String {
        let pl = k.planet(p)
        return "\(cap(name(p))) at \(pl.dms) \(pl.sign), in \(pl.nakshatra)" + (time.isUnknown ? "" : ", your \(nth(pl.house)) house")
    }

    /// "Dignity in Pisces: exalted (uccha)."
    private func dignityFact(_ p: String, short: Bool = false) -> String {
        let d = k.planet(p).dignity.lowercased()
        return short ? "\(d) there." : "Dignity in \(k.planet(p).sign): \(d)."
    }

    /// The evidence under a placement reading: where the body stands, its dignity, and for the Moon
    /// whether it is kshina.
    private func placementFacts(_ p: String) -> [String] {
        var out = [pos(p) + ".", dignityFact(p)]
        if p == "Moon" {
            let d = Int(moonSunDistance(k).rounded())
            out.append(moonIsKshina(k) ? "\(d)° from the Sun: a kshina Moon, counted a natural malefic." : "\(d)° from the Sun, beyond the 72° of a kshina Moon: a natural benefic.")
        }
        return out
    }

    private func name(_ p: String, start: Bool = false) -> String {
        ["Sun", "Moon"].contains(p) ? (start ? "The \(p)" : "the \(p)") : p
    }

    private func possessive(_ p: String, start: Bool = false) -> String {
        "\(name(p, start: start))'s"
    }

    private func cap(_ t: String) -> String { t.prefix(1).uppercased() + t.dropFirst() }

    private func nth(_ n: Int) -> String { ordinalSuffix(n) }

    /// "16° 40'" for a degree within a sign.
    private func dm(_ deg: Double) -> String {
        let total = Int((deg * 60).rounded())
        return String(format: "%d° %02d'", total / 60, total % 60)
    }

    /// A planet's first two themes: "wisdom and teachers".
    private func firstTwo(_ planet: String) -> String {
        ReadingTables.themes(planet).replacingOccurrences(of: " and ", with: ", ").components(separatedBy: ", ").prefix(2)
            .joined(separator: " and ")
    }

    /// "a, b and c".
    private func and(_ items: [String]) -> String {
        items.count <= 1 ? items.joined() : items.dropLast().joined(separator: ", ") + " and " + items.last!
    }

    static let lordsSource = "House lords, BPHS ch. 24"
    static let shadbalaSource = "Shadbala, BPHS ch. 27"
    static let balaSource = "Bhava Bala, Raman (Graha and Bhava Balas)"

    /// A dignity in everyday words.
    static func dignity(_ d: String) -> String {
        let s = d.lowercased()
        if s.hasPrefix("exalted") { return "the sign tradition reads as its best" }
        if s.hasPrefix("debilitated") { return "its sign of debilitation, where tradition reads it as least at ease" }
        if s.hasPrefix("moolatrikona") { return "a sign of its own, in its moolatrikona part" }
        if s.hasPrefix("own") { return "a sign of its own" }
        if s.hasPrefix("great friend") { return "a sign very friendly to it" }
        if s.hasPrefix("friend") { return "a sign friendly to it" }
        if s.hasPrefix("great enemy") || s.hasPrefix("enemy") { return "a sign unfriendly to it" }
        return "a sign neutral to it"
    }

    /// The house view's influence facts, worded for a reader, with plain glosses for the jargon.
    /// Maraka is a classical label for the 2nd and 7th lords, kept in Show calculation and never
    /// read here as an outcome.
    private func plainFacts(_ facts: [String], house: Int, planet: String) -> String {
        facts.filter { $0 != "maraka" }.map { f -> String in
            switch f {
            case "its own lord": return "the \(nth(house)) house's own ruler"
            case "benefic": return "a natural benefic"
            case "malefic": return "a natural malefic"
            case "node, malefic": return "a node, counted as a natural malefic"
            case "your lagna lord": return "your chart's ruler"
            case "your yogakaraka": return "your yogakaraka, ruling both an angle and a trine, the best role a planet can have for this rising sign"
            case "kshina, malefic": return "a natural malefic here, \(Int(moonSunDistance(k).rounded()))° from the Sun (a kshina Moon)"
            case "bright, benefic": return "a natural benefic, \(Int(moonSunDistance(k).rounded()))° from the Sun"
            case "malefic, joined by a malefic":
                let sign = k.planet(planet).signIndex
                let with = ["Sun", "Mars", "Saturn", "Rahu", "Ketu"].filter { $0 != planet && k.planets[$0]?.signIndex == sign }
                return "a natural malefic here, as it shares a sign with \(and(with.map { name($0) }))"
            default:
                for kind in ["functional malefic", "functional benefic"] where f.hasPrefix("\(kind), rules the ") {
                    return "rules the \(f.dropFirst("\(kind), rules the ".count)) for this rising sign, which makes it a \(kind)"
                }
                return f
            }
        }.joined(separator: "; ")
    }

    /// "2030-04-16" as "16 April 2030".
    static func dayDate(_ key: String) -> String? {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return longDate("\(p[2])/\(p[1])/\(p[0])")
    }

    /// "2030-04-16" as "April 2030".
    static func monthYear(_ key: String) -> String? {
        dayDate(key).map { $0.split(separator: " ").dropFirst().joined(separator: " ") }
    }

    /// "19/03/2028" as "19 March 2028".
    static func longDate(_ dmy: String) -> String? {
        let p = dmy.split(separator: "/").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September",
                      "October", "November", "December"]
        guard (1...12).contains(p[1]) else { return nil }
        return "\(p[0]) \(months[p[1] - 1]) \(p[2])"
    }
}
