// Port of backend/engine/sensitivity.py: what changes if the birth time is off.

public struct Sensitivity: Codable, Sendable, Hashable {
    public struct Band: Codable, Sendable, Hashable {
        public var name: String
        public var note: String
    }
    public struct Segment: Codable, Sendable, Hashable {
        /// Minutes from the recorded time.
        public var from: Double
        public var to: Double
        public var value: String
        public var fromLabel: String
        public var toLabel: String
    }
    public struct Factor: Codable, Sendable, Hashable, Identifiable {
        public var key: String
        public var label: String
        public var meaning: String
        public var value: String
        public var stableBeforeMinutes: Double?
        public var stableAfterMinutes: Double?
        public var stableMinutes: Double
        public var band: Band
        public var changes: Int
        public var segments: [Segment]
        public var id: String { key }
    }
    public var recordedTime: String
    public var windowMinutes: Int
    public var headline: String
    public var dashaShiftDaysPerMinute: Double
    public var factors: [Factor]
}

enum SensitivityTables {
    static let scanStepSeconds = 30
    static let factors: [(String, String, String)] = [
        ("lagna", "Ascendant", "the rising sign that frames every house and lordship"),
        ("lagna_nakshatra", "Ascendant nakshatra", "the star of your rising degree"),
        ("d9", "Navamsha ascendant (D9)", "marriage, dharma and the chart's inner strength"),
        ("d10", "Dashamsha ascendant (D10)", "career and public life"),
        ("moon_pada", "Moon nakshatra · pada", "birth star, name syllable and Tara Bala"),
        ("dasha", "Period running today", "the Mahadasha and Antardasha running today"),
        ("d60", "Shashtiamsha ascendant (D60)", "the finest chart, used to rectify birth times"),
    ]
    static let bands: [(Double, String, String)] = [
        (30, "solid", "holds for half an hour or more either way"),
        (10, "steady", "safe unless your time is off by more than ten minutes"),
        (3, "sensitive", "a rounded birth time could change it"),
        (0, "knife-edge", "changes within a few minutes of your recorded time"),
    ]
}

/// Mahadasha–Antardasha at `when`, matching the dasha tree construction.
public func runningPeriod(birth: NaiveDateTime, moonLongitude: Double, at when: NaiveDateTime) -> String {
    let order = Zodiac.dashaOrder, years = Zodiac.dashaYears, span = Zodiac.nakshatraSpan
    let moon = pyMod(moonLongitude, 360)
    let nak = Int(moon / span)
    let fractionLeft = (span - pyMod(moon, span)) / span
    let start = nak % 9
    var mdStart = birth
    for i in 0..<18 {
        let mdLord = order[(start + i) % 9]
        let scale = i == 0 ? fractionLeft : 1.0
        let mdEnd = mdStart.adding(TimeDelta(days: years[mdLord]! * scale * daysPerYear))
        if when < mdEnd {
            var adStart = mdStart
            let lordIdx = order.firstIndex(of: mdLord)!
            for j in 0..<9 {
                let adLord = order[(lordIdx + j) % 9]
                let adYears = years[mdLord]! * years[adLord]! / 120.0 * scale
                let adEnd = adStart.adding(TimeDelta(days: adYears * daysPerYear))
                if when < adEnd || j == 8 { return "\(mdLord)–\(adLord)" }
                adStart = adEnd
            }
        }
        mdStart = mdEnd
    }
    return "—"
}

private func birthBalanceDays(_ moonLongitude: Double) -> Double {
    let moon = pyMod(moonLongitude, 360)
    let lord = Zodiac.dashaOrder[Int(moon / Zodiac.nakshatraSpan) % 9]
    return (Zodiac.nakshatraSpan - pyMod(moon, Zodiac.nakshatraSpan)) / Zodiac.nakshatraSpan
        * Zodiac.dashaYears[lord]! * daysPerYear
}

private struct Sampler {
    let lat: Double, lon: Double
    let birthLocal: NaiveDateTime
    let jd0: Double
    let flags: Int32
    let now: NaiveDateTime

    init(_ b: BirthDetails, now: NaiveDateTime) {
        lat = b.lat
        lon = b.lon
        birthLocal = b.localDateTime
        let hours = Double(b.hour) + Double(b.minute) / 60 + Double(b.second) / 3600
        jd0 = Sky.julday(b.year, b.month, b.day, hours) - b.tzOffset / 24
        flags = Ayanamsa.flags(b.ayanamsa)
        self.now = now
    }

    func positions(_ offset: Double) -> (asc: Double, moon: Double) {
        let jd = jd0 + offset / 86400
        let asc = pyMod(Sky.houses(jd, lat: lat, lon: lon, flags: flags).asc, 360)
        let moon = pyMod(Sky.calc(jd, Sky.moon, flags)[0], 360)
        return (asc, moon)
    }

    func values(_ offset: Double) -> [String: String] {
        let (asc, moon) = positions(offset)
        let span = Zodiac.nakshatraSpan
        let nak = Int(moon / span)
        let pada = Int(pyMod(moon, span) / (span / 4)) + 1
        let birth = birthLocal.adding(TimeDelta(seconds: offset))
        return [
            "lagna": Zodiac.signs[Int(asc / 30)],
            "lagna_nakshatra": Zodiac.nakshatras[Int(asc / span)],
            "d9": Zodiac.signs[Varga.sign(asc, "D9")],
            "d10": Zodiac.signs[Varga.sign(asc, "D10")],
            "moon_pada": "\(Zodiac.nakshatras[nak]) \(pada)",
            "dasha": runningPeriod(birth: birth, moonLongitude: moon, at: now),
            "d60": Zodiac.signs[Varga.sign(asc, "D60")],
        ]
    }

    func label(_ offset: Double) -> String { birthLocal.adding(TimeDelta(seconds: offset)).hhmm }
}

func computeSensitivity(_ birth: BirthDetails, windowMinutes: Int, now: NaiveDateTime) -> Sensitivity {
    let window = max(5, min(windowMinutes, 180))
    let sampler = Sampler(birth, now: now)
    let span = window * 60
    let offsets = Array(stride(from: -span, through: span, by: SensitivityTables.scanStepSeconds)).map(Double.init)
    let samples = offsets.map(sampler.values)
    let atBirth = sampler.values(0)

    func refine(_ key: String, _ lo: Double, _ hi: Double, _ loValue: String) -> Double {
        var lo = lo, hi = hi
        while hi - lo > 1 {
            let mid = (lo + hi) / 2
            if sampler.values(mid)[key] == loValue { lo = mid } else { hi = mid }
        }
        return hi
    }

    var factors: [Sensitivity.Factor] = []
    for (key, label, meaning) in SensitivityTables.factors {
        var raw: [(from: Double, to: Double, value: String)] = []
        var segStart = Double(-span)
        var current = samples[0][key]!
        for i in 1..<offsets.count where samples[i][key]! != current {
            let boundary = refine(key, offsets[i - 1], offsets[i], current)
            raw.append((segStart / 60, boundary / 60, current))
            segStart = boundary
            current = samples[i][key]!
        }
        raw.append((segStart / 60, Double(span) / 60, current))

        let seg = raw.first { $0.from <= 0 && 0 <= $0.to }!
        let before = 0 - seg.from
        let after = seg.to - 0
        let boundedBefore = seg.from > Double(-window)
        let boundedAfter = seg.to < Double(window)
        let stable = min(boundedBefore ? before : Double(window), boundedAfter ? after : Double(window))
        let band = SensitivityTables.bands.first { stable >= $0.0 } ?? SensitivityTables.bands.last!
        factors.append(.init(
            key: key, label: label, meaning: meaning, value: atBirth[key]!,
            stableBeforeMinutes: boundedBefore ? pyRound(before, 2) : nil,
            stableAfterMinutes: boundedAfter ? pyRound(after, 2) : nil,
            stableMinutes: pyRound(stable, 2), band: .init(name: band.1, note: band.2), changes: raw.count - 1,
            segments: raw.map { .init(from: pyRound($0.from, 3), to: pyRound($0.to, 3), value: $0.value,
                                      fromLabel: sampler.label($0.from * 60), toLabel: sampler.label($0.to * 60)) }))
    }

    let moon0 = sampler.positions(0).moon
    let moon1 = sampler.positions(60).moon
    let shift = abs(birthBalanceDays(moon1) - birthBalanceDays(moon0))

    let byKey = Dictionary(uniqueKeysWithValues: factors.map { ($0.key, $0) })
    let tightest = firstMin(["lagna", "d9", "moon_pada", "dasha"].map { byKey[$0]! }) { $0.stableMinutes }!
    let lagna = byKey["lagna"]!
    let headline: String
    if tightest.key == "lagna" {
        headline = "Your Ascendant is \(lagna.band.name): it changes within \(pyFixed(tightest.stableMinutes, 0)) min of your recorded time."
    } else {
        let name = tightest.label.components(separatedBy: " (")[0]
        headline = "Your Ascendant holds for \(pyFixed(lagna.stableMinutes, 0)) min either way. The \(name) is the most delicate: it changes within \(pyFixed(tightest.stableMinutes, 0)) min."
    }
    return Sensitivity(recordedTime: sampler.label(0), windowMinutes: window, headline: headline,
                       dashaShiftDaysPerMinute: pyRound(shift, 2), factors: factors)
}
