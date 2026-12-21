import AstralEngine
import Foundation

// Keep SwiftUI out of the browser contract. Wording, evidence, house lighting,
// part headings and birth-time certainty rules come straight from AstralEngine.
struct WebReading: Encodable {
    struct Part: Encodable {
        let title: String
        let topics: [String]
    }

    struct Passage: Encodable {
        let id, rule: String
        let title: String?
        let text, source: String
        let facts: [String]
        let timeNote: String?
        let specialist, saved: Bool
        let planets: [String]
        let calculationKind: String
        let calculationTarget: String?
    }

    struct Chapter: Encodable {
        let id, title: String
        let part: String?
        let litHouses: [Int]
        let idea, omitted: String?
        let statements: [Passage]
    }

    struct Term: Encodable {
        let term, meaning: String
    }

    let parts: [Part]
    let topics: [Chapter]
    let placementSource: String
    let glossary: [Term]
    let planetThemes: [String: String]
    let shadbala: Shadbala
    let houses: HouseStrength

    init(_ chart: Kundli, birth: BirthDetails, accuracy: String?, moment: Date, todayISO: String?) {
        let windowMinutes: Int = switch accuracy {
        case "approx": 15
        case "rectified": 10
        case "unknown": 60
        default: 15
        }
        let sens = AstralEngine.sensitivity(birth, windowMinutes: windowMinutes, at: moment)
        let lagnaStable = sens.factors.first { $0.key == "lagna" }?.stableMinutes
        let readingTime: ReadingTime = switch accuracy {
        case "unknown":
            ReadingTime(certainty: .unknown)
        case "approx", "rectified":
            ReadingTime(certainty: .approximate(windowMinutes: windowMinutes),
                        ascendantStableMinutes: lagnaStable,
                        dashaDaysPerMinute: sens.dashaShiftDaysPerMinute)
        default:
            ReadingTime(certainty: .known, ascendantStableMinutes: lagnaStable)
        }

        shadbala = AstralEngine.shadbala(for: chart)
        houses = AstralEngine.houseStrength(for: chart, shadbala: shadbala)
        let reading = AstralEngine.reading(for: chart, shadbala: shadbala, houses: houses,
                                           time: readingTime, today: todayISO)

        parts = Reading.parts.map { Part(title: $0.title, topics: $0.topics) }
        placementSource = Reading.placementSource
        topics = reading.topics.map { topic in
            Chapter(
                id: topic.id,
                title: topic.title,
                part: Reading.part(of: topic.id),
                litHouses: topic.litHouses,
                idea: topic.idea,
                omitted: topic.omitted,
                statements: topic.statements.map { s in
                    let (kind, target): (String, String?) = switch s.calculation {
                    case .planet(let p): ("planet", p)
                    case .planets: ("strength_planets", nil)
                    case .houses: ("strength_houses", nil)
                    case .dashas: ("dashas", nil)
                    case .story: ("story", nil)
                    case .signatures: ("signatures", nil)
                    }
                    return Passage(
                        id: s.id,
                        rule: s.rule,
                        title: s.title,
                        text: s.text,
                        source: s.source,
                        facts: s.facts,
                        timeNote: s.timeNote,
                        specialist: s.specialist,
                        saved: s.saved,
                        planets: s.planets,
                        calculationKind: kind,
                        calculationTarget: target
                    )
                }
            )
        }
        glossary = ReadingTables.glossary.map { Term(term: $0.term, meaning: $0.meaning) }
        let bodies = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu"]
        planetThemes = Dictionary(uniqueKeysWithValues: bodies.map { ($0, ReadingTables.themes($0)) })
    }
}

private func epoch(_ birth: BirthDetails) -> Int {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: Int((birth.tzOffset * 3600).rounded()))!
    let date = calendar.date(from: DateComponents(year: birth.year, month: birth.month, day: birth.day,
                                                  hour: birth.hour, minute: birth.minute, second: birth.second))!
    return Int(date.timeIntervalSince1970.rounded())
}

struct SolarReturn: Encodable {
    let returnYear: Int
    let instant: Int
    let age: Int
    let munthaSignIndex: Int
    let munthaSign: String
    let munthaHouse: Int
    let natalAscendantSign: String
    let chart: Kundli

    init(_ birth: BirthDetails, year: Int, placeLat: Double?, placeLon: Double?, placeOffset: Double?, placeName: String?) {
        guard year >= birth.year, year <= 2049 else { exit(2) }
        let natal = AstralEngine.kundli(birth, lifeEvents: false)
        let target = natal.planets["Sun"]!.longitude
        var guess = birth
        guess.year = year
        if birth.month == 2 && birth.day == 29 { guess.day = 28 }

        var foundEpoch: Int?
        for _ in 0..<10 {
            guard AstralEngine.supports(guess) else { exit(2) }
            let candidate = BirthChart(guess)
            let delta = (target - candidate.planets["Sun"]!.longitude).remainder(dividingBy: 360)
            let step = Int((delta * 365.25 * 86400 / 360).rounded())
            if step == 0 {
                foundEpoch = epoch(guess)
                break
            }
            guess = guess.shifted(bySeconds: step)
        }
        guard let resolvedEpoch = foundEpoch else { exit(2) }

        let targetOffset = placeOffset ?? birth.tzOffset
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: Int((targetOffset * 3600).rounded()))!
        let localDate = Date(timeIntervalSince1970: Double(resolvedEpoch))
        let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: localDate)
        var returnDetails = birth
        returnDetails.year = comps.year ?? year
        returnDetails.month = comps.month ?? birth.month
        returnDetails.day = comps.day ?? birth.day
        returnDetails.hour = comps.hour ?? 0
        returnDetails.minute = comps.minute ?? 0
        returnDetails.second = comps.second ?? 0
        if let lat = placeLat, let lon = placeLon {
            returnDetails.lat = lat
            returnDetails.lon = lon
        }
        returnDetails.tzOffset = targetOffset
        if let p = placeName, !p.isEmpty { returnDetails.place = p }
        guard AstralEngine.supports(returnDetails) else { exit(2) }

        let varsha = AstralEngine.kundli(returnDetails, lifeEvents: false)
        let signs = ["Aries", "Taurus", "Gemini", "Cancer", "Leo", "Virgo",
                     "Libra", "Scorpio", "Sagittarius", "Capricorn", "Aquarius", "Pisces"]
        let elapsed = year - birth.year
        let mSignIdx = ((natal.ascendant.signIndex + elapsed) % 12 + 12) % 12
        let mHouse = ((mSignIdx - varsha.ascendant.signIndex) % 12 + 12) % 12 + 1

        returnYear = year
        instant = resolvedEpoch
        age = elapsed
        munthaSignIndex = mSignIdx
        munthaSign = signs[mSignIdx]
        munthaHouse = mHouse
        natalAscendantSign = natal.ascendant.sign
        chart = varsha
    }
}

struct AlmanacInput: Decodable {
    var moonNakshatraIndex: Int?
    var moonSignIndex: Int?
}

struct Almanac: Encodable {
    struct Rising: Encodable {
        let sign: String
        let signIndex: Int
        let start, end: Int
    }

    struct ChoghadiyaSlot: Encodable {
        let name: String
        let ruler: String
        let quality: String
        let note: String
        let start, end: Int
        let isNight: Bool
    }

    let personalized: Bool
    let windows: DayWindows
    let panchang: Panchang
    let sunriseChart: BirthChart
    let choghadiya: [ChoghadiyaSlot]
    let rising: [Rising]

    init(_ birth: BirthDetails, context: AlmanacInput) {
        guard abs(birth.lat) <= 65 else { exit(2) }
        let hasMoon = context.moonNakshatraIndex != nil && context.moonSignIndex != nil
        let mNak = context.moonNakshatraIndex ?? 0
        let mSign = context.moonSignIndex ?? 0
        guard (0..<27).contains(mNak), (0..<12).contains(mSign) else { exit(2) }

        var noon = birth
        (noon.hour, noon.minute, noon.second) = (12, 0, 0)
        let anchor = epoch(noon)
        let iso = String(format: "%04d-%02d-%02d", birth.year, birth.month, birth.day)
        let request = DailyRequest(lat: noon.lat, lon: noon.lon, tzOffset: noon.tzOffset,
                                   moonNakshatraIndex: mNak, moonSignIndex: mSign,
                                   ayanamsa: noon.ayanamsa, days: 1, start: iso)
        let now = NaiveDateTime.utcNow(Date(timeIntervalSince1970: Double(anchor)))
        let day = AstralEngine.daily(request, nowUTC: now).today
        personalized = hasMoon
        windows = day
        let start = (day.sunrise.start + 999) / 1000
        let end = (day.nextSunrise.start + 999) / 1000
        let sunsetSec = (day.sunset.start + 999) / 1000
        guard end > start, sunsetSec > start, end > sunsetSec, end - start < 100_000 else { exit(2) }

        let riseDetails = noon.shifted(bySeconds: start - anchor)
        let chart = AstralEngine.kundli(riseDetails, lifeEvents: false)
        panchang = chart.panchang
        sunriseChart = BirthChart(riseDetails)

        // Classical Vedic Choghadiya (8 day octants sunrise->sunset, 8 night octants sunset->nextSunrise).
        // Day sequence cycles through Sun(Udveg) -> Venus(Char) -> Mercury(Labh) -> Moon(Amrit) -> Saturn(Kaal) -> Jupiter(Shubh) -> Mars(Rog).
        // Night sequence steps +5 in the 7-fold Chaldean/weekday cycle.
        let meta: [(name: String, ruler: String, quality: String, note: String)] = [
            ("Udveg", "Sun", "caution", "Government or official matters; mixed for fresh starts"),
            ("Char", "Venus", "good", "Travel, movement, creative and flexible work"),
            ("Labh", "Mercury", "auspicious", "Learning, commerce, writing and new ventures"),
            ("Amrit", "Moon", "auspicious", "Traditionally supportive for beginnings of every kind"),
            ("Kaal", "Saturn", "caution", "Routine or maintenance work; avoid major new starts"),
            ("Shubh", "Jupiter", "auspicious", "Ceremonies, study, planning and long-term commitments"),
            ("Rog", "Mars", "caution", "Competition or decisive fixes; leave room for rest"),
        ]
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: Int((birth.tzOffset * 3600).rounded()))!
        let wd = (cal.component(.weekday, from: Date(timeIntervalSince1970: Double(start))) - 1 + 7) % 7
        // Weekday 0=Sun..6=Sat starting index in `meta`:
        // Sun:Udveg(0), Mon:Amrit(3), Tue:Rog(6), Wed:Labh(2), Thu:Shubh(5), Fri:Char(1), Sat:Kaal(4)
        let dayStartIdx = [0, 3, 6, 2, 5, 1, 4][wd]
        // Night start index for Sun..Sat:
        // Sun:Shubh(5), Mon:Char(1), Tue:Kaal(4), Wed:Udveg(0), Thu:Amrit(3), Fri:Rog(6), Sat:Labh(2)
        let nightSequence = [5, 3, 1, 6, 4, 2, 0] // Shubh, Amrit, Char, Rog, Kaal, Labh, Udveg
        let nightStartPos = [0, 2, 4, 6, 1, 3, 5][wd]

        var slots = [ChoghadiyaSlot]()
        let daySpan = day.sunset.start - day.sunrise.start
        for i in 0..<8 {
            let m = meta[(dayStartIdx + i) % 7]
            let s0 = day.sunrise.start + (daySpan * i) / 8
            let s1 = day.sunrise.start + (daySpan * (i + 1)) / 8
            slots.append(ChoghadiyaSlot(name: m.name, ruler: m.ruler, quality: m.quality, note: m.note,
                                        start: s0, end: s1, isNight: false))
        }
        let nightSpan = day.nextSunrise.start - day.sunset.start
        for i in 0..<8 {
            let m = meta[nightSequence[(nightStartPos + i) % 7]]
            let s0 = day.sunset.start + (nightSpan * i) / 8
            let s1 = day.sunset.start + (nightSpan * (i + 1)) / 8
            slots.append(ChoghadiyaSlot(name: m.name, ruler: m.ruler, quality: m.quality, note: m.note,
                                        start: s0, end: s1, isNight: true))
        }
        choghadiya = slots

        // Bracket each Lagna change, then binary-search the exact second.
        func asc(_ t: Int) -> (String, Int) {
            let d1 = AstralEngine.vargas(noon.shifted(bySeconds: t - anchor))["D1"]!
            return (d1.ascendantSign, d1.ascendantSignIndex)
        }
        var periods = [Rising]()
        var from = start
        var (curName, curIdx) = asc(start)
        for sample in stride(from: start + 300, to: end + 300, by: 300) {
            let last = min(sample, end - 1)
            let (nextName, nextIdx) = asc(last)
            if nextIdx == curIdx { continue }
            var low = sample - 300
            var high = last
            while high - low > 1 {
                let mid = (low + high) / 2
                if asc(mid).1 == curIdx { low = mid } else { high = mid }
            }
            periods.append(Rising(sign: curName, signIndex: curIdx, start: from, end: high))
            from = high
            (curName, curIdx) = (nextName, nextIdx)
        }
        periods.append(Rising(sign: curName, signIndex: curIdx, start: from, end: end))
        rising = periods
    }
}

struct TransitSnapshot: Encodable {
    let transits: Transits
    let skyChart: BirthChart
}
