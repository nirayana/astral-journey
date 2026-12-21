import Foundation

// Port of backend/engine/panchang.py.

public struct Panchang: Codable, Sendable, Hashable {
    public struct Tithi: Codable, Sendable, Hashable {
        public var index: Int
        public var name: String
        public var paksha: String
        public var fullName: String
        public var elapsedPercentage: Double
    }
    public struct Yoga: Codable, Sendable, Hashable {
        public var index: Int
        public var name: String
        public var elapsedPercentage: Double
    }
    public struct Karana: Codable, Sendable, Hashable {
        public var index: Int
        public var name: String
    }
    public struct Vaar: Codable, Sendable, Hashable {
        public var name: String
        public var sanskrit: String
        public var lord: String
    }
    public struct Avakahada: Codable, Sendable, Hashable {
        public var varna: String
        public var vashya: String
        public var yoni: String
        public var gana: String
        public var nadi: String
        public var paya: String
        public var luckyNumbers: String
        public var luckyDays: String
        public var friendlySigns: String
    }

    public var tithi: Tithi
    public var yoga: Yoga
    public var karana: Karana
    public var vaar: Vaar
    public var sunrise: String
    public var sunset: String
    public var dayDuration: String
    public var ishtakaal: String
    public var avakahada: Avakahada
}

/// Local "HH:MM:SS" and decimal hours for a UT Julian day.
func localTime(_ jd: Double, tzOffset: Double) -> (String, Double) {
    let hourFloat = Sky.revjul(jd + tzOffset / 24.0).hour
    var h = Int(hourFloat)
    var m = Int((hourFloat - Double(h)) * 60)
    var s = pyRound(((hourFloat - Double(h)) * 60 - Double(m)) * 60)
    if s >= 60 { s = 0; m += 1 }
    if m >= 60 { m = 0; h = (h + 1) % 24 }
    return ("\(zeroPad(h)):\(zeroPad(m)):\(zeroPad(s))", Double(h) + Double(m) / 60.0 + Double(s) / 3600.0)
}

func computePanchang(year: Int, month: Int, day: Int, hour: Int, minute: Int, second: Int,
                     lat: Double, lon: Double, tzOffset: Double, sunLon: Double, moonLon: Double) -> Panchang {
    let diff = pyMod(moonLon - sunLon, 360)
    let tithiIndex = Int(diff / 12) + 1
    let tithiPct = (pyMod(diff, 12) / 12) * 100
    let paksha: String
    let tithiName: String
    if tithiIndex <= 15 {
        paksha = "Shukla"
        tithiName = Panchanga.tithiNames[tithiIndex - 1]
    } else {
        paksha = "Krishna"
        tithiName = tithiIndex == 30 ? "Amavasya" : Panchanga.tithiNames[tithiIndex - 16]
    }

    let total = pyMod(sunLon + moonLon, 360)
    let yogaSpan = 360.0 / 27.0
    let yogaIdx = Int(total / yogaSpan)
    let yogaPct = (pyMod(total, yogaSpan) / yogaSpan) * 100

    let karanaIdx = Int(diff / 6)
    let karanaName: String
    if karanaIdx == 0 {
        karanaName = "Kintughna"
    } else if karanaIdx >= 57 {
        karanaName = [57: "Shakuni", 58: "Chatushpada", 59: "Naga"][karanaIdx] ?? "Naga"
    } else {
        karanaName = Panchanga.repeatingKaranas[(karanaIdx - 1) % 7]
    }

    let birthHours = Double(hour) + Double(minute) / 60.0 + Double(second) / 3600.0
    let midnight = Sky.julday(year, month, day, 0) - tzOffset / 24.0
    var sunrise = "06:00:00", sunset = "18:00:00", duration = "12:00:00"
    var sunriseDec = 6.0
    if let rise = Sky.riseTrans(midnight, Sky.sun, Sky.calcRise, lat: lat, lon: lon),
       let set = Sky.riseTrans(midnight, Sky.sun, Sky.calcSet, lat: lat, lon: lon) {
        let (riseStr, riseDec) = localTime(rise, tzOffset: tzOffset)
        let (setStr, setDec) = localTime(set, tzOffset: tzOffset)
        sunrise = riseStr
        sunset = setStr
        sunriseDec = riseDec
        var hours = setDec - riseDec
        if hours < 0 { hours += 24 }
        let dh = Int(hours)
        let dm = Int((hours - Double(dh)) * 60)
        let ds = pyRound(((hours - Double(dh)) * 60 - Double(dm)) * 60)
        duration = "\(zeroPad(dh)):\(zeroPad(dm)):\(zeroPad(ds))"
    }

    var hinduDay = NaiveDateTime(year, month, day)
    if birthHours < sunriseDec { hinduDay = hinduDay.addingDays(-1) }
    let weekday = Panchanga.weekdays[(hinduDay.weekday + 1) % 7]

    var fromSunrise = birthHours - sunriseDec
    if fromSunrise < 0 { fromSunrise += 24 }
    let ghatiTotal = fromSunrise * 2.5
    let ghatis = Int(ghatiTotal)
    let palas = Int((ghatiTotal - Double(ghatis)) * 60)
    let vipalas = pyRound(((ghatiTotal - Double(ghatis)) * 60 - Double(palas)) * 60)

    let nak = Int(moonLon / Zodiac.nakshatraSpan)
    let moonSign = Int(moonLon / 30)
    let fav = Panchanga.favourable[moonSign]

    return Panchang(
        tithi: .init(index: tithiIndex, name: tithiName, paksha: paksha, fullName: "\(tithiName) (\(paksha) Paksha)",
                     elapsedPercentage: pyRound(tithiPct, 2)),
        yoga: .init(index: yogaIdx, name: Panchanga.yogaNames[yogaIdx], elapsedPercentage: pyRound(yogaPct, 2)),
        karana: .init(index: karanaIdx, name: karanaName),
        vaar: .init(name: weekday.name, sanskrit: weekday.sanskrit, lord: weekday.lord),
        sunrise: sunrise, sunset: sunset, dayDuration: duration,
        ishtakaal: "\(zeroPad(ghatis))-\(zeroPad(palas))-\(zeroPad(vipalas)) Ghati",
        avakahada: .init(varna: Panchanga.varna[moonSign], vashya: Panchanga.vashya[moonSign],
                         yoni: Panchanga.yoni[nak], gana: Panchanga.gana[nak], nadi: Panchanga.nadi[nak],
                         paya: Panchanga.paya[moonSign], luckyNumbers: fav.luckyNum, luckyDays: fav.luckyDays,
                         friendlySigns: fav.friendly))
}
