// Port of backend/engine/daily.py: day windows, Horas and the Tara Bala calendar.

public struct TimeSpan: Codable, Sendable, Hashable {
    /// Unix epoch milliseconds.
    public var start: Int
    public var end: Int
    public var startLabel: String
    public var endLabel: String

    public init(start: Int, end: Int, startLabel: String, endLabel: String) {
        self.start = start
        self.end = end
        self.startLabel = startLabel
        self.endLabel = endLabel
    }
}

public struct Hora: Codable, Sendable, Hashable {
    public var start: Int
    public var end: Int
    public var startLabel: String
    public var endLabel: String
    public var ruler: String
    public var isDay: Bool
    public var quality: String
}

public struct Abhijit: Codable, Sendable, Hashable {
    public var start: Int
    public var end: Int
    public var startLabel: String
    public var endLabel: String
    public var observed: Bool
}

public struct Tara: Codable, Sendable, Hashable {
    public var number: Int
    public var count: Int?
    public var name: String
    public var english: String
    public var quality: String
    public var meaning: String
}

public struct ChandraBala: Codable, Sendable, Hashable {
    public var house: Int
    public var good: Bool
}

public struct NakshatraChange: Codable, Sendable, Hashable {
    /// First change in this sunrise-to-sunrise day, even if it has already happened.
    public var at: Int
    public var atLabel: String
    public var nakshatra: String
    public var tara: Tara
}

public struct DayWindows: Codable, Sendable, Hashable {
    public struct Moon: Codable, Sendable, Hashable {
        public var nakshatra: String
        public var nakshatraIndex: Int
        public var sign: String
        public var degreeInNakshatraPct: Double
    }
    public var date: String
    public var weekday: String
    public var dayLord: String
    public var now: Int
    public var sunrise: TimeSpan
    public var sunset: TimeSpan
    public var nextSunrise: TimeSpan
    public var rahuKaal: TimeSpan
    public var yamaganda: TimeSpan
    public var gulika: TimeSpan
    public var abhijit: Abhijit
    public var horas: [Hora]
    public var moon: Moon?
    public var tara: Tara?
    public var chandraBala: ChandraBala?
    public var level: Int?
    public var nakshatraChange: NakshatraChange?
}

public struct CalendarDay: Codable, Sendable, Hashable, Identifiable {
    public var date: String
    public var weekday: Int
    public var nakshatra: String
    public var nakshatraIndex: Int
    public var moonSign: String
    public var tithi: Int
    public var tithiName: String
    public var tara: Int
    public var taraCount: Int
    public var chandraHouse: Int
    public var chandraGood: Bool
    public var level: Int
    public var id: String { date }
}

/// Where today is observed from. Sunrise, Rahu Kaal and the hours depend on the observer's place,
/// not the birthplace: someone born in Agra who lives in Seattle lives by Seattle's sunrise.
public struct Here: Codable, Sendable, Hashable {
    public var lat: Double
    public var lon: Double
    /// UTC offset in hours in force now, daylight saving included.
    public var tzOffset: Double

    public init(lat: Double, lon: Double, tzOffset: Double) {
        self.lat = lat
        self.lon = lon
        self.tzOffset = tzOffset
    }
}

public struct Daily: Codable, Sendable, Hashable {
    public struct Location: Codable, Sendable, Hashable {
        public var lat: Double
        public var lon: Double
        public var tzOffset: Double
    }
    public var location: Location
    public var today: DayWindows
    public var taras: [Tara]
    public var calendar: [CalendarDay]
}

public enum DailyTables {
    static let unixEpochJD = 2440587.5
    static let weekdayLords = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn"]
    static let weekdayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    static let chaldean = ["Saturn", "Jupiter", "Mars", "Sun", "Venus", "Mercury", "Moon"]
    static let rahuKaalPart = [8, 2, 7, 5, 6, 4, 3]
    static let yamagandaPart = [5, 4, 3, 2, 1, 7, 6]
    static let gulikaPart = [7, 6, 5, 4, 3, 2, 1]
    public static let taras: [(name: String, english: String, quality: String, meaning: String)] = [
        ("Janma", "Birth", "neutral", "Traditionally a day for the body and self: rest and reflection come before big launches."),
        ("Sampat", "Wealth", "good", "Traditionally good for money matters, purchases and asking for what you want."),
        ("Vipat", "Danger", "bad", "Tradition advises postponing important starts and checking details twice."),
        ("Kshema", "Well-being", "good", "Traditionally good for health, home and steady progress."),
        ("Pratyari", "Obstruction", "bad", "Tradition advises against confrontation and signing commitments today."),
        ("Sadhaka", "Achievement", "good", "Traditionally good for goals, practice and starting ambitious work."),
        ("Vadha", "Setback", "bad", "Traditionally the most taxing of the nine; keep the day simple and protect your energy."),
        ("Mitra", "Friend", "good", "Traditionally good for meetings, friendship and working with others."),
        ("Parama Mitra", "Best Friend", "good", "Traditionally the kindest of the nine, and good for beginnings of every kind."),
    ]
    static let chandraBalaGood: Set<Int> = [1, 3, 6, 7, 10, 11]
    public static let horaQuality = [
        "Sun": "authority, government, vitality", "Moon": "public, travel, nurturing",
        "Mars": "courage, sport, property", "Mercury": "study, trade, writing",
        "Jupiter": "wisdom, teaching, finance", "Venus": "love, art, luxury",
        "Saturn": "labour, discipline, closure",
    ]
}

func jdToMillis(_ jd: Double) -> Int { pyRound((jd - DailyTables.unixEpochJD) * 86_400_000) }

func clockLabel(_ jd: Double, tzOffset: Double) -> String {
    let hours = Sky.revjul(jd + tzOffset / 24).hour
    let total = pyMod(pyRound(hours * 60), 24 * 60)
    return "\(zeroPad(total / 60)):\(zeroPad(total % 60))"
}

func timeSpan(_ start: Double, _ end: Double, tzOffset: Double) -> TimeSpan {
    TimeSpan(start: jdToMillis(start), end: jdToMillis(end), startLabel: clockLabel(start, tzOffset: tzOffset),
             endLabel: clockLabel(end, tzOffset: tzOffset))
}

func localMidnightJD(_ day: NaiveDateTime, tzOffset: Double) -> Double {
    let c = day.components
    return Sky.julday(c.year, c.month, c.day, 0) - tzOffset / 24
}

func sunEvent(_ jd: Double, _ event: Int32, lat: Double, lon: Double, fallback: Double) -> Double {
    if let t = Sky.riseTrans(jd, Sky.sun, event, lat: lat, lon: lon), t > 0 { return t }
    return fallback
}

func sunrise(_ day: NaiveDateTime, lat: Double, lon: Double, tzOffset: Double) -> Double {
    let midnight = localMidnightJD(day, tzOffset: tzOffset)
    return sunEvent(midnight, Sky.calcRise, lat: lat, lon: lon, fallback: midnight + 0.25)
}

public func taraFor(transit: Int, natal: Int) -> Tara {
    let count = pyMod(transit - natal, 27) + 1
    let idx = (count - 1) % 9
    let t = DailyTables.taras[idx]
    return Tara(number: idx + 1, count: count, name: t.name, english: t.english, quality: t.quality, meaning: t.meaning)
}

public func chandraBalaFor(transitSign: Int, natalSign: Int) -> ChandraBala {
    let house = pyMod(transitSign - natalSign, 12) + 1
    return ChandraBala(house: house, good: DailyTables.chandraBalaGood.contains(house))
}

/// 0 (avoid) … 3 (golden).
public func dayLevel(_ tara: Tara, _ chandra: ChandraBala) -> Int {
    let base = ["good": 2, "neutral": 1, "bad": 0][tara.quality] ?? 0
    return min(3, base + (chandra.good ? 1 : 0))
}

func tithiName(_ tithi: Int) -> String {
    if tithi == 15 { return "Purnima" }
    if tithi == 30 { return "Amavasya" }
    return "\(tithi <= 15 ? "Shukla" : "Krishna") \(Panchanga.tithiNames[(tithi - 1) % 15])"
}

func computeDayWindows(nowUTC: NaiveDateTime, lat: Double, lon: Double, tzOffset: Double) -> DayWindows {
    let localNow = nowUTC.adding(TimeDelta(hours: tzOffset))
    let n = nowUTC.components
    let jdNow = Sky.julday(n.year, n.month, n.day,
                                Double(n.hour) + Double(n.minute) / 60 + Double(n.second) / 3600)
    var day = localNow.startOfDay
    var rise = sunrise(day, lat: lat, lon: lon, tzOffset: tzOffset)
    if jdNow < rise {
        day = day.addingDays(-1)
        rise = sunrise(day, lat: lat, lon: lon, tzOffset: tzOffset)
    }
    let set = sunEvent(rise, Sky.calcSet, lat: lat, lon: lon, fallback: rise + 0.5)
    let nextRise = sunrise(day.addingDays(1), lat: lat, lon: lon, tzOffset: tzOffset)

    let weekday = (day.weekday + 1) % 7
    let dayLen = set - rise
    let nightLen = nextRise - set
    let eighth = dayLen / 8
    func part(_ n: Int) -> TimeSpan {
        timeSpan(rise + Double(n - 1) * eighth, rise + Double(n) * eighth, tzOffset: tzOffset)
    }

    let rulerIdx = DailyTables.chaldean.firstIndex(of: DailyTables.weekdayLords[weekday])!
    let horas = (0..<24).map { i -> Hora in
        let start: Double, end: Double
        if i < 12 {
            start = rise + Double(i) * dayLen / 12
            end = start + dayLen / 12
        } else {
            start = set + Double(i - 12) * nightLen / 12
            end = start + nightLen / 12
        }
        let ruler = DailyTables.chaldean[(rulerIdx + i) % 7]
        let s = timeSpan(start, end, tzOffset: tzOffset)
        return Hora(start: s.start, end: s.end, startLabel: s.startLabel, endLabel: s.endLabel, ruler: ruler,
                    isDay: i < 12, quality: DailyTables.horaQuality[ruler]!)
    }
    let abhijit = timeSpan(rise + 7 * dayLen / 15, rise + 8 * dayLen / 15, tzOffset: tzOffset)

    return DayWindows(
        date: day.isoDate, weekday: DailyTables.weekdayNames[weekday], dayLord: DailyTables.weekdayLords[weekday],
        now: jdToMillis(jdNow), sunrise: timeSpan(rise, rise, tzOffset: tzOffset),
        sunset: timeSpan(set, set, tzOffset: tzOffset), nextSunrise: timeSpan(nextRise, nextRise, tzOffset: tzOffset),
        rahuKaal: part(DailyTables.rahuKaalPart[weekday]), yamaganda: part(DailyTables.yamagandaPart[weekday]),
        gulika: part(DailyTables.gulikaPart[weekday]),
        abhijit: Abhijit(start: abhijit.start, end: abhijit.end, startLabel: abhijit.startLabel,
                         endLabel: abhijit.endLabel, observed: weekday != 3),
        horas: horas)
}

func computeCalendar(start: NaiveDateTime, days: Int, lat: Double, lon: Double, tzOffset: Double,
                     natalNakshatra: Int, natalMoonSign: Int, ayanamsa: String) -> [CalendarDay] {
    let flags = Ayanamsa.flags(ayanamsa)
    return (0..<days).map { i -> CalendarDay in
        let d = start.addingDays(i)
        let jd = sunrise(d, lat: lat, lon: lon, tzOffset: tzOffset)
        let moon = pyMod(Sky.calc(jd, Sky.moon, flags)[0], 360)
        let sun = pyMod(Sky.calc(jd, Sky.sun, flags)[0], 360)
        let nak = Int(moon / Zodiac.nakshatraSpan)
        let sign = Int(moon / 30)
        let tithi = Int(pyMod(moon - sun, 360) / 12) + 1
        let tara = taraFor(transit: nak, natal: natalNakshatra)
        let chandra = chandraBalaFor(transitSign: sign, natalSign: natalMoonSign)
        return CalendarDay(date: d.isoDate, weekday: (d.weekday + 1) % 7, nakshatra: Zodiac.nakshatras[nak],
                           nakshatraIndex: nak, moonSign: Zodiac.signs[sign], tithi: tithi, tithiName: tithiName(tithi),
                           tara: tara.number, taraCount: tara.count!, chandraHouse: chandra.house,
                           chandraGood: chandra.good, level: dayLevel(tara, chandra))
    }
}

func nakshatraChange(rise: Double, nextRise: Double, natalNakshatra: Int,
                     flags: Int32, tzOffset: Double) -> NakshatraChange? {
    let moon = pyMod(Sky.calc(rise, Sky.moon, flags)[0], 360)
    let nak = Int(moon / Zodiac.nakshatraSpan)
    let distance = Double(nak + 1) * Zodiac.nakshatraSpan - moon
    func crossed(_ jd: Double) -> Bool {
        pyMod(Sky.calc(jd, Sky.moon, flags)[0] - moon, 360) >= distance
    }
    guard pyMod(Sky.calc(nextRise, Sky.moon, flags)[0] - moon, 360) > distance else { return nil }
    var lo = rise, hi = nextRise
    while (hi - lo) * 86_400 > 1 {
        let mid = (lo + hi) / 2
        if crossed(mid) { hi = mid } else { lo = mid }
    }
    // Report the first whole minute in the new star; the upper bound never announces it early.
    var at = Int((Double(jdToMillis(hi)) / 60_000).rounded(.up)) * 60_000
    let previous = DailyTables.unixEpochJD + Double(at - 60_000) / 86_400_000
    if previous >= rise && crossed(previous) { at -= 60_000 }
    if at >= jdToMillis(nextRise) { at = min(jdToMillis(hi), jdToMillis(nextRise) - 1) }
    let nextNak = (nak + 1) % 27
    return NakshatraChange(at: at,
                          atLabel: clockLabel(DailyTables.unixEpochJD + Double(at) / 86_400_000, tzOffset: tzOffset),
                          nakshatra: Zodiac.nakshatras[nextNak], tara: taraFor(transit: nextNak, natal: natalNakshatra))
}

public struct DailyRequest: Sendable {
    public var lat: Double
    public var lon: Double
    public var tzOffset: Double
    public var moonNakshatraIndex: Int
    public var moonSignIndex: Int
    public var ayanamsa: String
    public var days: Int
    /// Optional first calendar day (YYYY-MM-DD), e.g. to score past journal days.
    public var start: String?

    public init(lat: Double, lon: Double, tzOffset: Double, moonNakshatraIndex: Int, moonSignIndex: Int,
                ayanamsa: String = "lahiri", days: Int = 365, start: String? = nil) {
        self.lat = lat
        self.lon = lon
        self.tzOffset = tzOffset
        self.moonNakshatraIndex = moonNakshatraIndex
        self.moonSignIndex = moonSignIndex
        self.ayanamsa = ayanamsa
        self.days = days
        self.start = start
    }
}

func computeDaily(_ req: DailyRequest, nowUTC: NaiveDateTime) -> Daily {
    let days = max(1, min(req.days, 730, Int(Sky.lastScanJD - Sky.julday(nowUTC.components.year, nowUTC.components.month,
                                                                          nowUTC.components.day, 0))))
    var today = computeDayWindows(nowUTC: nowUTC, lat: req.lat, lon: req.lon, tzOffset: req.tzOffset)
    let startDay = req.start.flatMap(NaiveDateTime.fromISODate) ?? NaiveDateTime.fromISODate(today.date)!
    let calendar = computeCalendar(start: startDay, days: days, lat: req.lat, lon: req.lon, tzOffset: req.tzOffset,
                                   natalNakshatra: req.moonNakshatraIndex, natalMoonSign: req.moonSignIndex,
                                   ayanamsa: req.ayanamsa)
    let flags = Ayanamsa.flags(req.ayanamsa)
    let jdNow = DailyTables.unixEpochJD + Double(today.now) / 86_400_000
    let moonNow = pyMod(Sky.calc(jdNow, Sky.moon, flags)[0], 360)
    let nak = Int(moonNow / Zodiac.nakshatraSpan)
    let sign = Int(moonNow / 30)
    // The verdict names the day at sunrise; the Moon chip describes this moment.
    let day = calendar.first { $0.date == today.date } ?? computeCalendar(
        start: NaiveDateTime.fromISODate(today.date)!, days: 1, lat: req.lat, lon: req.lon,
        tzOffset: req.tzOffset, natalNakshatra: req.moonNakshatraIndex,
        natalMoonSign: req.moonSignIndex, ayanamsa: req.ayanamsa)[0]
    today.moon = .init(nakshatra: Zodiac.nakshatras[nak], nakshatraIndex: nak, sign: Zodiac.signs[sign],
                       degreeInNakshatraPct: pyRound(pyMod(moonNow, Zodiac.nakshatraSpan) / Zodiac.nakshatraSpan * 100, 1))
    today.tara = taraFor(transit: day.nakshatraIndex, natal: req.moonNakshatraIndex)
    today.chandraBala = ChandraBala(house: day.chandraHouse, good: day.chandraGood)
    today.level = day.level
    today.nakshatraChange = nakshatraChange(
        rise: DailyTables.unixEpochJD + Double(today.sunrise.start) / 86_400_000,
        nextRise: DailyTables.unixEpochJD + Double(today.nextSunrise.start) / 86_400_000,
        natalNakshatra: req.moonNakshatraIndex, flags: flags, tzOffset: req.tzOffset)
    let taras = DailyTables.taras.enumerated().map {
        Tara(number: $0.offset + 1, count: nil, name: $0.element.name, english: $0.element.english,
             quality: $0.element.quality, meaning: $0.element.meaning)
    }
    return Daily(location: .init(lat: req.lat, lon: req.lon, tzOffset: req.tzOffset), today: today, taras: taras,
                 calendar: calendar)
}
