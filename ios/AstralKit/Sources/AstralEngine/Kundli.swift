import Foundation

// Port of backend/engine/__init__.py: calculate_full_kundli.

/// Birth details, as the engine takes them.
public struct BirthDetails: Codable, Sendable, Hashable {
    public var name: String
    public var gender: String
    public var year: Int
    public var month: Int
    public var day: Int
    public var hour: Int
    public var minute: Int
    public var second: Int
    public var lat: Double
    public var lon: Double
    /// UTC offset in hours in force at the birth moment, including daylight saving.
    public var tzOffset: Double
    public var place: String
    public var ayanamsa: String
    public var nodeType: String

    public init(name: String = "Native", gender: String = "Male", year: Int, month: Int, day: Int,
                hour: Int, minute: Int, second: Int = 0, lat: Double, lon: Double, tzOffset: Double,
                place: String = "", ayanamsa: String = "lahiri", nodeType: String = "mean") {
        self.name = name
        self.gender = gender
        self.year = year
        self.month = month
        self.day = day
        self.hour = hour
        self.minute = minute
        self.second = second
        self.lat = lat
        self.lon = lon
        self.tzOffset = tzOffset
        self.place = place
        self.ayanamsa = ayanamsa
        self.nodeType = nodeType
    }

    enum CodingKeys: String, CodingKey {
        case name, gender, year, month, day, hour, minute, second, lat, lon, tzOffset, place, ayanamsa, nodeType
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(name: try c.decodeIfPresent(String.self, forKey: .name) ?? "Native",
                  gender: try c.decodeIfPresent(String.self, forKey: .gender) ?? "Male",
                  year: try c.decode(Int.self, forKey: .year), month: try c.decode(Int.self, forKey: .month),
                  day: try c.decode(Int.self, forKey: .day), hour: try c.decode(Int.self, forKey: .hour),
                  minute: try c.decode(Int.self, forKey: .minute),
                  second: try c.decodeIfPresent(Int.self, forKey: .second) ?? 0,
                  lat: try c.decode(Double.self, forKey: .lat), lon: try c.decode(Double.self, forKey: .lon),
                  tzOffset: try c.decode(Double.self, forKey: .tzOffset),
                  place: try c.decodeIfPresent(String.self, forKey: .place) ?? "",
                  ayanamsa: try c.decodeIfPresent(String.self, forKey: .ayanamsa) ?? "lahiri",
                  nodeType: try c.decodeIfPresent(String.self, forKey: .nodeType) ?? "mean")
    }

    /// The birth moment as a naive local date-time.
    public var localDateTime: NaiveDateTime { NaiveDateTime(year, month, day, hour, minute, second) }

    /// The same details with the clock moved by a number of seconds (for rectification).
    public func shifted(bySeconds seconds: Int) -> BirthDetails {
        let c = localDateTime.adding(TimeDelta(micros: Int64(seconds) * 1_000_000)).components
        var copy = self
        (copy.year, copy.month, copy.day, copy.hour, copy.minute, copy.second) =
            (c.year, c.month, c.day, c.hour, c.minute, c.second)
        return copy
    }
}

public struct BirthInput: Codable, Sendable, Hashable {
    public var year: Int
    public var month: Int
    public var day: Int
    public var hour: Int
    public var minute: Int
    public var second: Int
    public var lat: Double
    public var lon: Double
    public var tzOffset: Double
    public var place: String
    public var ayanamsa: String
    public var nodeType: String
}

public struct Kundli: Codable, Sendable, Hashable {
    public var engineVersion: Int
    public var name: String
    public var gender: String
    public var birthInput: BirthInput
    public var julianDay: Double
    public var ayanamsaName: String
    public var ayanamsaValue: Double
    public var ayanamsaDms: String
    public var siderealTime: String
    public var ascendant: Ascendant
    public var planets: [String: Planet]
    public var panchang: Panchang
    public var vargas: [String: VargaChart]
    public var chalit: Chalit
    public var dashas: Dashas
    public var ashtakavarga: Ashtakavarga
    public var mangalDosha: MangalDosha
    public var sadeSati: SadeSati
    public var kaalSarp: KaalSarp
    public var yogas: [Yoga]
    public var narrative: [Insight]
    public var purusharthas: Purusharthas
    public var elementalGeometry: ElementalGeometry
    public var jaiminiKarakas: JaiminiKarakas
    public var signatures: Signatures
    public var lifeEvents: LifeEvents
    public var heliocentric: [String: Double]
    public var strength: Strength

    public func planet(_ name: String) -> Planet { planets[name]! }
}

func calculateFullKundli(_ b: BirthDetails, now: NaiveDateTime, lifeEvents includeLife: Bool = true) -> Kundli {
    let astro = computeChart(year: b.year, month: b.month, day: b.day, hour: b.hour, minute: b.minute, second: b.second,
                             lat: b.lat, lon: b.lon, tzOffset: b.tzOffset, ayanamsa: b.ayanamsa, nodeType: b.nodeType)
    let planets = astro.planets
    let asc = astro.ascendant
    let panchang = computePanchang(year: b.year, month: b.month, day: b.day, hour: b.hour, minute: b.minute,
                                   second: b.second, lat: b.lat, lon: b.lon, tzOffset: b.tzOffset,
                                   sunLon: planets["Sun"]!.longitude, moonLon: planets["Moon"]!.longitude)
    let vargas = computeAllVargas(ascendant: asc, planets: planets)
    let chalit = computeBhavaChalit(lagnaDeg: asc.longitude, mcDeg: astro.mcLongitude, planets: planets)
    let dashas = computeVimshottariDasha(birth: b.localDateTime, moonLongitude: planets["Moon"]!.longitude,
                                         reference: now)
    let ashtakavarga = computeAshtakavarga(ascendantSign: asc.signIndex, planets: planets)
    let mangal = checkMangalDosha(planets: planets, ascendantSign: asc.signIndex)
    let sadeSati = checkSadeSati(natalMoonSign: planets["Moon"]!.signIndex, reference: now)
    let kaalSarp = checkKaalSarp(planets: planets)
    let yogas = evaluateYogas(planets: planets, ascendantSign: asc.signIndex)
    let narrative = narrativeInsights(ascendant: asc, planets: planets)
    let purusharthas = computePurusharthas(savByHouse: ashtakavarga.sarvashtakavarga.byHouse)
    let elemental = computeElementalGeometry(planets: planets, ascendant: asc)
    let karakas = computeJaiminiKarakas(planets: planets)
    let signatures = computeSignatures(ascendant: asc, planets: planets, vargas: vargas,
                                       ayanamsaValue: astro.ayanamsaValue, birthYear: b.year)
    let lifeEvents = includeLife
        ? computeLifeEvents(birthJD: astro.julianDay, planets: planets, moonSign: planets["Moon"]!.signIndex,
                            bhriguBindu: signatures.bhriguBindu.longitude, tzOffset: b.tzOffset,
                            ayanamsa: b.ayanamsa, nodeType: b.nodeType)
        : LifeEvents(events: [], windows: [], spanYears: 0)
    let heliocentric = computeHeliocentric(astro.julianDay)
    let strength = computeStrength(planets: planets, ascendant: asc, mcLongitude: astro.mcLongitude,
                                   vargas: vargas, ashtakavarga: ashtakavarga)

    return Kundli(
        engineVersion: AstralEngine.version, name: b.name, gender: b.gender,
        birthInput: BirthInput(year: b.year, month: b.month, day: b.day, hour: b.hour, minute: b.minute,
                               second: b.second, lat: b.lat, lon: b.lon, tzOffset: b.tzOffset, place: b.place,
                               ayanamsa: b.ayanamsa, nodeType: b.nodeType),
        julianDay: astro.julianDay, ayanamsaName: astro.ayanamsaName, ayanamsaValue: astro.ayanamsaValue,
        ayanamsaDms: astro.ayanamsaDms, siderealTime: astro.siderealTime, ascendant: asc, planets: planets,
        panchang: panchang, vargas: vargas, chalit: chalit, dashas: dashas, ashtakavarga: ashtakavarga,
        mangalDosha: mangal, sadeSati: sadeSati, kaalSarp: kaalSarp, yogas: yogas, narrative: narrative,
        purusharthas: purusharthas, elementalGeometry: elemental, jaiminiKarakas: karakas, signatures: signatures,
        lifeEvents: lifeEvents, heliocentric: heliocentric, strength: strength)
}

/// The public face of the engine. Every call is synchronous and thread-safe;
/// run the heavier ones (kundli, alerts, sensitivity) off the main thread.
public enum AstralEngine {
    /// Matches ENGINE_VERSION in backend/engine/__init__.py.
    public static let version = 3

    /// Births the engine can calculate. The bundled DE440s kernel covers 1849-12-26 to
    /// 2150-01-22, and a chart looks up to a hundred years ahead of birth. Onboarding already
    /// limits dates to 1900 through today; anything accepting birth details from elsewhere, such
    /// as an import or a shared link, must check this first.
    /// The latest birth date the app accepts; the bundled ephemeris runs to 2150.
    public static let lastSupportedBirth = DateComponents(year: 2049, month: 12, day: 31)

    public static func supports(_ birth: BirthDetails) -> Bool {
        (1850...2049).contains(birth.year)
    }

    /// The full chart. `now` (local wall-clock time) decides the running dasha and Sade Sati status.
    /// The whole chart. With `lifeEvents: false` it skips the 100-year scan (most of its cost), so
    /// a screen can appear at once; fill the scan in afterwards with `lifeEvents(for:)`.
    public static func kundli(_ birth: BirthDetails, now: NaiveDateTime = .localNow(), lifeEvents: Bool = true) -> Kundli {
        Sky.serialized { calculateFullKundli(birth, now: now, lifeEvents: lifeEvents) }
    }

    /// A chart at an absolute moment: dasha arithmetic uses the birth clock, Saturn uses UTC.
    public static func kundli(_ birth: BirthDetails, at moment: Date, lifeEvents: Bool = true) -> Kundli {
        let utc = NaiveDateTime.utcNow(moment)
        return Sky.serialized {
            let chart = calculateFullKundli(birth, now: utc.adding(TimeDelta(hours: birth.tzOffset)), lifeEvents: lifeEvents)
            return currentState(chart, at: utc)
        }
    }

    /// Refreshes the running dasha and transit Saturn without recalculating natal positions.
    public static func refreshing(_ chart: Kundli, at moment: Date) -> Kundli {
        Sky.serialized { currentState(chart, at: .utcNow(moment)) }
    }

    private static func currentState(_ chart: Kundli, at utc: NaiveDateTime) -> Kundli {
        var chart = chart
        let b = chart.birthInput
        chart.dashas = computeVimshottariDasha(birth: NaiveDateTime(b.year, b.month, b.day, b.hour, b.minute, b.second),
                                              moonLongitude: chart.planet("Moon").longitude,
                                              reference: utc.adding(TimeDelta(hours: b.tzOffset)))
        let c = utc.components
        let hour = Double(c.hour) + Double(c.minute) / 60 + Double(c.second) / 3600 + Double(c.microsecond) / 3_600_000_000
        chart.sadeSati = checkSadeSati(natalMoonSign: chart.planet("Moon").signIndex, reference: utc,
                                      at: Sky.julday(c.year, c.month, c.day, hour))
        return chart
    }

    /// The 100-year scan of returns, crossings and Sade Sati for a chart.
    public static func lifeEvents(for k: Kundli) -> LifeEvents {
        Sky.serialized {
            computeLifeEvents(birthJD: k.julianDay, planets: k.planets, moonSign: k.planet("Moon").signIndex,
                                     bhriguBindu: k.signatures.bhriguBindu.longitude, tzOffset: k.birthInput.tzOffset,
                                     ayanamsa: k.birthInput.ayanamsa, nodeType: k.birthInput.nodeType)
        }
    }

    /// Just the divisional charts: fast enough to redraw while scrubbing a birth time.
    public static func vargas(_ birth: BirthDetails) -> [String: VargaChart] {
        Sky.serialized {
            let astro = computeChart(year: birth.year, month: birth.month, day: birth.day, hour: birth.hour,
                                     minute: birth.minute, second: birth.second, lat: birth.lat, lon: birth.lon,
                                     tzOffset: birth.tzOffset, ayanamsa: birth.ayanamsa, nodeType: birth.nodeType)
            return computeAllVargas(ascendant: astro.ascendant, planets: astro.planets)
        }
    }

    /// Day windows for today and a Tara Bala calendar.
    public static func daily(_ request: DailyRequest, nowUTC: NaiveDateTime = .utcNow()) -> Daily {
        Sky.serialized { computeDaily(request, nowUTC: nowUTC) }
    }

    /// Today's timing for a person, observed from `here`: the Moon's star is theirs, but sunrise,
    /// the windows and the clock belong to wherever they are now. Without `here`, the birthplace.
    public static func daily(for kundli: Kundli, here: Here? = nil, days: Int = 365, start: String? = nil,
                             nowUTC: NaiveDateTime = .utcNow()) -> Daily {
        let b = kundli.birthInput
        let at = here ?? Here(lat: b.lat, lon: b.lon, tzOffset: b.tzOffset)
        let moon = kundli.planet("Moon")
        return daily(DailyRequest(lat: at.lat, lon: at.lon, tzOffset: at.tzOffset, moonNakshatraIndex: moon.nakshatraIndex,
                                  moonSignIndex: moon.signIndex, ayanamsa: b.ayanamsa, days: days, start: start),
                     nowUTC: nowUTC)
    }

    /// Planets at a moment, counted from the natal Ascendant and Moon.
    public static func transits(for kundli: Kundli, nowUTC: NaiveDateTime = .utcNow()) -> Transits {
        Sky.serialized {
            calculateTransits(ascSign: kundli.ascendant.signIndex, moonSign: kundli.planet("Moon").signIndex,
                              nowUTC: nowUTC, lat: kundli.birthInput.lat, lon: kundli.birthInput.lon)
        }
    }

    /// Personal sky alerts for the days ahead.
    /// The six classical sources of each planet's strength, and its ratio to the required minimum.
    /// Shadbala reads only sunrise and tropical positions, which don't depend on the active
    /// ayanamsa, so it needn't wait behind a long calculation holding the lock.
    public static func shadbala(for kundli: Kundli) -> Shadbala {
        computeShadbala(kundli)
    }

    /// How well each house is supported, and each planet's role for this Ascendant.
    public static func houseStrength(for kundli: Kundli, shadbala: Shadbala? = nil) -> HouseStrength {
        computeHouseStrength(kundli, shadbala: shadbala ?? AstralEngine.shadbala(for: kundli))
    }

    /// Dates are calendar days where the person is now (`here`), else at the birthplace.
    public static func alerts(for kundli: Kundli, here: Here? = nil, startUTC: NaiveDateTime = .utcNow(),
                              days: Int = 365) -> Alerts {
        Sky.serialized { computeAlerts(kundli, startUTC: startUTC, days: days, tzOffset: here?.tzOffset) }
    }

    /// How much the chart depends on the exact birth time.
    public static func sensitivity(_ birth: BirthDetails, windowMinutes: Int = 60,
                                   now: NaiveDateTime = .localNow()) -> Sensitivity {
        Sky.serialized { computeSensitivity(birth, windowMinutes: windowMinutes, now: now) }
    }

    /// Birth-time sensitivity at an absolute moment, including the running dasha factor.
    public static func sensitivity(_ birth: BirthDetails, windowMinutes: Int = 60, at moment: Date) -> Sensitivity {
        sensitivity(birth, windowMinutes: windowMinutes,
                    now: NaiveDateTime.utcNow(moment).adding(TimeDelta(hours: birth.tzOffset)))
    }

    /// Guna Milan plus what the score misses.
    public static func compatibility(_ a: Kundli, _ b: Kundli, nameA: String, nameB: String)
        -> (gunaMilan: GunaMilan, insights: CompatibilityInsights) {
        (computeGunaMilan(boy: a.planets, girl: b.planets), computeCompatibilityInsights(a, b, nameA: nameA, nameB: nameB))
    }
}
