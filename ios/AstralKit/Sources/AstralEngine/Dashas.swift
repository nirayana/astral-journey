import Foundation

// Port of backend/engine/dashas.py: the Vimshottari tree, three levels deep.

public struct Dashas: Codable, Sendable, Hashable {
    /// Exact moments, independent of the device zone. The tree's printed dates stay at birth.
    public struct Period: Sendable, Hashable {
        public var mahadasha: String
        public var antardasha: String
        public var pratyantardasha: String
        public var mdStart: Date
        public var mdEnd: Date
        public var start: Date
        public var end: Date
    }

    public struct Running: Codable, Sendable, Hashable {
        public var mahadasha: String
        public var antardasha: String
        public var pratyantardasha: String
        public var summary: String
        public var mdEnd: String
        public var adEnd: String
        public var pdEnd: String
    }
    public struct Pratyantardasha: Codable, Sendable, Hashable {
        public var lord: String
        public var startDate: String
        public var endDate: String
        public var isActive: Bool
    }
    public struct Antardasha: Codable, Sendable, Hashable {
        public var lord: String
        public var durationYears: Double
        public var startDate: String
        public var endDate: String
        public var isActive: Bool
        public var pratyantardashas: [Pratyantardasha]
    }
    public struct Mahadasha: Codable, Sendable, Hashable {
        public var lord: String
        public var durationYears: Double
        public var startDate: String
        public var endDate: String
        public var isActive: Bool
        public var antardashas: [Antardasha]
    }

    public var balanceAtBirth: String
    public var balanceYears: Double
    public var startingLord: String
    public var currentRunning: Running?
    public var mahadashas: [Mahadasha]
}

let daysPerYear = 365.2425

func computeVimshottariDasha(birth: NaiveDateTime, moonLongitude: Double, reference: NaiveDateTime,
                             period: ((String, String, String, NaiveDateTime, NaiveDateTime,
                                       NaiveDateTime, NaiveDateTime) -> Void)? = nil) -> Dashas {
    let order = Zodiac.dashaOrder
    let years = Zodiac.dashaYears
    let span = Zodiac.nakshatraSpan
    let moon = pyMod(moonLongitude, 360)
    let nak = Int(moon / span)
    let nakDeg = pyMod(moon, span)
    let startLord = order[nak % 9]
    let startIdx = order.firstIndex(of: startLord)!
    let balanceYears = (span - nakDeg) / span * years[startLord]!

    var by = Int(balanceYears)
    let bmFloat = (balanceYears - Double(by)) * 12
    var bm = Int(bmFloat)
    var bd = pyRound((bmFloat - Double(bm)) * 30.4375)
    if bd >= 30 { bd = 0; bm += 1 }
    if bm >= 12 { bm = 0; by += 1 }

    var cursor = birth
    var mahadashas: [Dashas.Mahadasha] = []
    var running: Dashas.Running?

    for i in 0..<9 {
        let mdLord = order[(startIdx + i) % 9]
        let mdFull = years[mdLord]!
        let mdYears = i == 0 ? balanceYears : mdFull
        let mdStart = cursor
        let mdEnd = mdStart.adding(TimeDelta(days: mdYears * daysPerYear))
        let mdActive = mdStart <= reference && reference < mdEnd

        var antardashas: [Dashas.Antardasha] = []
        let mdIdx = order.firstIndex(of: mdLord)!
        var adCursor = mdStart
        for j in 0..<9 {
            let adLord = order[(mdIdx + j) % 9]
            let adLordYears = years[adLord]!
            var adYears = (mdFull * adLordYears) / 120.0
            if i == 0 { adYears *= mdYears / mdFull }
            let adStart = adCursor
            var adEnd = adStart.adding(TimeDelta(days: adYears * daysPerYear))
            if j == 8 { adEnd = mdEnd }
            let adActive = adStart <= reference && reference < adEnd

            var pratyantars: [Dashas.Pratyantardasha] = []
            let adIdx = order.firstIndex(of: adLord)!
            var pdCursor = adStart
            for k in 0..<9 {
                let pdLord = order[(adIdx + k) % 9]
                let pdYears = (adYears * years[pdLord]!) / 120.0
                let pdStart = pdCursor
                var pdEnd = pdStart.adding(TimeDelta(days: pdYears * daysPerYear))
                if k == 8 { pdEnd = adEnd }
                let pdActive = pdStart <= reference && reference < pdEnd
                period?(mdLord, adLord, pdLord, mdStart, mdEnd, pdStart, pdEnd)
                pratyantars.append(.init(lord: pdLord, startDate: pdStart.dmy, endDate: pdEnd.dmy, isActive: pdActive))
                if pdActive && adActive && mdActive {
                    running = .init(mahadasha: mdLord, antardasha: adLord, pratyantardasha: pdLord,
                                    summary: "\(mdLord) - \(adLord) - \(pdLord)",
                                    mdEnd: mdEnd.dmy, adEnd: adEnd.dmy, pdEnd: pdEnd.dmy)
                }
                pdCursor = pdEnd
            }
            antardashas.append(.init(lord: adLord, durationYears: pyRound(adYears, 3), startDate: adStart.dmy,
                                     endDate: adEnd.dmy, isActive: adActive, pratyantardashas: pratyantars))
            adCursor = adEnd
        }
        mahadashas.append(.init(lord: mdLord, durationYears: pyRound(mdYears, 2), startDate: mdStart.dmy,
                                endDate: mdEnd.dmy, isActive: mdActive, antardashas: antardashas))
        cursor = mdEnd
    }

    return Dashas(balanceAtBirth: "\(startLord) \(by)Y \(bm)M \(bd)D", balanceYears: pyRound(balanceYears, 3),
                  startingLord: startLord, currentRunning: running, mahadashas: mahadashas)
}

extension Dashas {
    /// The chapter running on a day, three levels deep (FB-05: the calendar's dasha overlay).
    public struct Day: Sendable, Hashable {
        public var mahadasha: String
        public var antardasha: String
        public var pratyantardasha: String
        /// The pratyantardasha's first day and the day the next one starts, "yyyy-mm-dd".
        public var start: String
        public var end: String
    }

    /// Every pratyantardasha in order, as day keys, for looking days up with `running(on:in:)`.
    public var days: [Day] {
        func key(_ dmy: String) -> String {
            let p = dmy.split(separator: "/")
            return p.count == 3 ? "\(p[2])-\(p[1])-\(p[0])" : dmy
        }
        return mahadashas.flatMap { md in
            md.antardashas.flatMap { ad in
                ad.pratyantardashas.map { pd in
                    Day(mahadasha: md.lord, antardasha: ad.lord, pratyantardasha: pd.lord, start: key(pd.startDate), end: key(pd.endDate))
                }
            }
        }
    }

    /// The chapter running on a day ("yyyy-mm-dd"): the last to start on or before it. A chapter
    /// that changes during a day is counted from that day.
    public static func running(on day: String, in days: [Day]) -> Day? {
        var lo = 0, hi = days.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if days[mid].start <= day { lo = mid + 1 } else { hi = mid }
        }
        guard lo > 0, day < days[lo - 1].end else { return nil }
        return days[lo - 1]
    }
}

public extension AstralEngine {
    /// The same dasha arithmetic as the printed tree, retaining its exact boundaries.
    static func dashaPeriods(for chart: Kundli) -> [Dashas.Period] {
        let b = chart.birthInput
        let birth = NaiveDateTime(b.year, b.month, b.day, b.hour, b.minute, b.second)
        let epoch = NaiveDateTime(1970, 1, 1)
        func moment(_ local: NaiveDateTime) -> Date {
            let utc = local.adding(TimeDelta(hours: -b.tzOffset))
            return Date(timeIntervalSince1970: Double(utc.micros - epoch.micros) / 1_000_000)
        }
        var periods: [Dashas.Period] = []
        _ = computeVimshottariDasha(birth: birth, moonLongitude: chart.planet("Moon").longitude, reference: birth) {
            md, ad, pd, mdStart, mdEnd, start, end in
            periods.append(.init(mahadasha: md, antardasha: ad, pratyantardasha: pd,
                                 mdStart: moment(mdStart), mdEnd: moment(mdEnd),
                                 start: moment(start), end: moment(end)))
        }
        return periods
    }
}
