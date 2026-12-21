import Foundation

/// A saved reading, frozen at the moment it is previewed. The preview, the plain text and the PDF
/// all walk the same `blocks`, so they say the same thing. What identifies the person is only what
/// the reader chose to include: the name and the birth details are optional, and the birth-time
/// accuracy, the settings and the "as of" date always go in, without the time itself.
///
/// The order: a cover (title, the details chosen, the chart), then the reading's four parts (who
/// you are, your life area by area, what you're made of with the planets' strength, and when with
/// the chapters drawn as a timeline), Keep learning, and a closing line.
public struct ReadingDocument: Sendable, Hashable {
    public enum Block: Sendable, Hashable {
        case title(String)
        case meta(String)
        /// A part: "Who you are", "Your life, area by area", "What you're made of", "When", "Keep learning".
        case section(String)
        case topic(String)
        /// A sentence's own heading: a planet's placement, a yoga.
        case heading(String)
        case statement(String)
        case note(String)
        case why(String)
        case term(String, String)
        case strength([Extras.Bar])
        case chapters(Extras.Timeline)
        case closing(String)
    }

    /// What the document draws beside the sentences.
    public struct Extras: Sendable, Hashable {
        public struct Bar: Sendable, Hashable {
            public var planet: String
            public var ratio: Double
            public var words: String
        }
        public struct Chapter: Sendable, Hashable {
            public var lord: String
            /// Years as decimals, so the timeline is drawn to scale.
            public var start: Double
            public var end: Double
        }
        public struct Timeline: Sendable, Hashable {
            public var chapters: [Chapter]
            public var now: Double
        }
        /// The birth star and the Moon at birth, for the cover.
        public struct Star: Sendable, Hashable {
            public var name, line, realSky, character, syllable: String
            public var syllables: [String]
        }
        public struct Moon: Sendable, Hashable {
            public var phase: String
            public var illumination: Double
            public var waxing: Bool
            public var meaning: String
        }
        public struct Shift: Sendable, Hashable {
            public var body, western, vedic: String
        }
        public var star: Star
        public var moon: Moon
        public var shifts: [Shift]
        public var zodiacGap: String
        /// Rising, Moon and Sun, with what each is about: [(label, sign, gloss)].
        public var big3: [[String]]
        /// Seeds the cover's stars, so each chart's sky is its own and the same every time.
        public var seed: UInt64
        /// For the cover's wheel: the rising sign, where the Ascendant and each planet stand, and
        /// each sign's ruler (for its colour).
        public var ascendantSign: Int
        public var ascendantLongitude: Double
        public var longitudes: [String: Double]
        public var signLords: [String]
        /// The D1 chart: the sign in each house (0 Aries … 11 Pisces) and its planets, house 1 first.
        public var houseSigns: [Int]
        public var housePlanets: [[String]]
        public var summary: String
        public var bars: [Bar]
        public var timeline: Timeline?
    }

    public var name: String?
    public var birthLine: String?
    public var timeLine: String
    public var settingsLine: String
    public var asOf: String
    public var reading: Reading
    public var includeWhy: Bool
    public var extras: Extras

    public static let title = "Your chart, explained"
    public static let closing = "These are tendencies, not predictions. Every number comes from the chart as calculated, on the device that made this reading."
    /// The first two lines of How to read this, for the PDF's short panel and its back page.
    public static var howToShort: [String] { Array(howTo.prefix(2)) }
    public static let howTo = [
        "Each sentence comes from a placement in your chart and a traditional rule. In the app, tap a sentence to see the facts and the rule; here they are printed beneath it.",
        "A planet's strength is compared with its own classical minimum: 1.46× means 46% above it. It measures force, not luck. Houses are compared within your chart: the top three stand out, the bottom three sit further back.",
        "A few words recur. Here is what they mean:",
    ]

    public init(name: String?, birthLine: String?, timeLine: String, settingsLine: String, asOf: String,
                reading: Reading, includeWhy: Bool, extras: Extras) {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.name = trimmed?.isEmpty == false ? trimmed : nil
        self.birthLine = birthLine
        self.timeLine = timeLine
        self.settingsLine = settingsLine
        self.asOf = asOf
        // What stays in the app only (doshas, challenging yogas) is left out of every saved form.
        var saved = reading
        saved.topics = reading.topics.map { t in var t = t; t.statements = t.statements.filter(\.saved); return t }
        self.reading = saved
        self.includeWhy = includeWhy
        self.extras = extras
    }

    public var blocks: [Block] {
        var out: [Block] = [.title(name.map { "\(Self.title): \($0)" } ?? Self.title), .meta(extras.summary)]
        if let birthLine { out.append(.meta(birthLine)) }
        out += [.meta(timeLine), .meta(settingsLine), .meta(asOf)]

        func statements(_ topic: Reading.Topic) -> [Block] {
            var b: [Block] = []
            for s in topic.statements {
                if let t = s.title { b.append(.heading(t)) }
                b.append(.statement(s.text))
                if let note = s.timeNote { b.append(.note(note)) }
                if includeWhy { b += s.facts.map(Block.why) + [.why("Rule: \(s.source)")] }
            }
            if let omitted = topic.omitted { b.append(.note(omitted)) }
            return b
        }
        let topics = reading.topics.filter { !$0.statements.isEmpty || $0.omitted != nil }
        for part in Reading.parts {
            let mine = topics.filter { part.topics.contains($0.id) }
            guard !mine.isEmpty else { continue }
            out.append(.section(part.title))
            for topic in mine {
                out.append(.topic(topic.title))
                if topic.id == "planets", !extras.bars.isEmpty { out += [.heading("How much force each planet has"), .strength(extras.bars)] }
                if topic.id == "period", let timeline = extras.timeline { out.append(.chapters(timeline)) }
                out += statements(topic)
            }
        }
        out.append(.section("Keep learning"))
        out += Self.howTo.map(Block.statement)
        out += ReadingTables.glossary.map { .term($0.term, $0.meaning) }
        out.append(.closing(Self.closing))
        return out
    }

    /// The same reading as plain text, for copying or sharing.
    public var plainText: String {
        var lines: [String] = []
        for b in blocks {
            switch b {
            case .title(let t): lines += [t, ""]
            case .meta(let t): lines.append(t)
            case .section(let t): lines += ["", "", t.uppercased()]
            case .topic(let t): lines += ["", t.uppercased()]
            case .heading(let t): lines += ["", t]
            case .statement(let t): lines += ["", t]
            case .note(let t): lines.append("(\(t))")
            case .why(let t): lines.append("  · \(t)")
            case .term(let term, let meaning): lines.append("\(term): \(meaning)")
            case .strength(let bars): lines += bars.map { String(format: "%@ %.2f× (%@)", $0.planet, $0.ratio, $0.words) }
            case .chapters(let t): lines.append("Chapters: " + t.chapters.map { "\($0.lord) \(Int($0.start))–\(Int($0.end))" }.joined(separator: ", "))
            case .closing(let t): lines += ["", t]
            }
        }
        return lines.joined(separator: "\n")
    }

    /// "Chart reading – Maya – 2026-10-05", from the chosen details only; never a birth date.
    public func fileName(day: String) -> String {
        let safe = name.map { $0.components(separatedBy: CharacterSet(charactersIn: "/\\:?*\"<>|")).joined() }
        return (["Chart reading"] + (safe.map { [$0] } ?? []) + [day]).joined(separator: " – ")
    }
}

extension AstralEngine {
    /// A saved timeline keeps the same moments as the app's chapter tape.
    public static func readingExtras(for k: Kundli, shadbala: Shadbala, birthShown: Bool,
                                     at moment: Date) -> ReadingDocument.Extras {
        func year(_ date: Date) -> Double {
            let utc = NaiveDateTime.utcNow(date)
            let start = NaiveDateTime(utc.year, 1, 1), end = NaiveDateTime(utc.year + 1, 1, 1)
            return Double(utc.year) + Double(utc.micros - start.micros) / Double(end.micros - start.micros)
        }
        let now = year(moment)
        var extras = readingExtras(for: k, shadbala: shadbala, birthShown: birthShown, today: now)
        let chapters = dashaPeriods(for: k).filter { $0.start == $0.mdStart && (birthShown || $0.mdEnd > moment) }
            .map { ReadingDocument.Extras.Chapter(lord: $0.mahadasha, start: year($0.mdStart), end: year($0.mdEnd)) }
        extras.timeline = chapters.isEmpty ? nil : .init(chapters: chapters, now: now)
        return extras
    }

    /// The chart, the strength bars and the chapters for a saved reading. Without the birth
    /// details, the chapters start at the current one: the first chapter starts at birth, so its
    /// year would give the birth year away.
    public static func readingExtras(for k: Kundli, shadbala: Shadbala, birthShown: Bool,
                                     today: Double) -> ReadingDocument.Extras {
        let short = ["Sun": "Su", "Moon": "Mo", "Mars": "Ma", "Mercury": "Me", "Jupiter": "Ju", "Venus": "Ve",
                     "Saturn": "Sa", "Rahu": "Ra", "Ketu": "Ke"]
        let d1 = k.vargas["D1"]
        let houses = (1...12).map { d1?.houses["\($0)"] }
        let sig = k.signatures
        func year(_ dmy: String) -> Double? {
            let p = dmy.split(separator: "/").compactMap { Double($0) }
            return p.count == 3 ? p[2] + (p[1] - 1) / 12 + (p[0] - 1) / 365 : nil
        }
        let chapters = k.dashas.mahadashas.compactMap { md in
            year(md.startDate).flatMap { s in year(md.endDate).map { ReadingDocument.Extras.Chapter(lord: md.lord, start: s, end: $0) } }
        }.filter { birthShown || $0.end > today }
        let star = sig.birthStar
        let moon = k.planet("Moon"), sun = k.planet("Sun")
        let phase = sig.lunarPhase
        let shifts = ["Sun", "Moon", "Ascendant"].compactMap { n in
            sig.zodiacShift.bodies[n].map { ReadingDocument.Extras.Shift(body: n, western: $0.tropicalSign, vedic: $0.siderealSign) }
        }
        return ReadingDocument.Extras(
            star: .init(name: star.nakshatra, line: "Pada \(star.pada) · ruled by \(star.lord) · deity \(star.deity)",
                        realSky: "In the real sky: \(star.stars).",
                        character: "Symbol: \(star.symbol). Shakti: \(star.shakti). Animal: \(star.animal). Gana: \(star.gana).",
                        syllable: star.nameSyllable, syllables: star.padaSyllables),
            moon: .init(phase: phase.phase, illumination: phase.illumination, waxing: phase.waxing, meaning: phase.meaning),
            shifts: shifts, zodiacGap: sig.zodiacShift.ayanamsaDms,
            big3: [["Rising", k.ascendant.sign, "how you meet the world"], ["Moon", moon.sign, "the mind and heart"],
                   ["Sun", sun.sign, "the core self"]],
            seed: UInt64(abs(moon.longitude * 1_000_003 + sun.longitude * 7919)) | 1,
            ascendantSign: k.ascendant.signIndex, ascendantLongitude: k.ascendant.longitude,
            longitudes: Dictionary(uniqueKeysWithValues: ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu"]
                .map { ($0, k.planet($0).longitude) }),
            signLords: Zodiac.lords,
            houseSigns: houses.map { $0?.signIndex ?? 0 },
            housePlanets: houses.map { ($0?.planets ?? []).compactMap { short[$0] } },
            summary: "\(k.ascendant.sign) rising · Moon in \(moon.sign), \(moon.nakshatra) · Sun in \(sun.sign)",
            bars: shadbala.planets.sorted { $0.rank < $1.rank }.map { .init(planet: $0.planet, ratio: $0.ratio, words: StrengthWords.fromMinimum($0.ratio)) },
            timeline: chapters.isEmpty ? nil : .init(chapters: chapters, now: today))
    }
}
