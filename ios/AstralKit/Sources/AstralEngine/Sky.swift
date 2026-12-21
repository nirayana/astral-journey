import Foundation
import Nirayana

/// The engine's window onto the sky: planetary positions, angles, sidereal time, sunrise and
/// sunset, and eclipses, computed from NASA JPL's DE440 ephemeris through Nirayana.
///
/// It keeps the small call-by-call interface the engine was written against, so replacing the
/// ephemeris left the astrology untouched. Nirayana holds no global state; the one piece kept
/// here is the active ayanamsa, set per calculation and read under the same lock.
///
/// The bundled kernel covers 1849-12-26 to 2150-01-22. `AstralEngine.supports(_:)` guards birth
/// dates before they reach this file.
enum Sky {
    private static let lock = NSRecursiveLock()
    nonisolated(unsafe) private static var activeAyanamsa = Ayanamsas.lahiri

    /// Every engine entry point runs inside this, so the active ayanamsa can't change mid-chart.
    static func serialized<T>(_ body: () throws -> T) rethrows -> T {
        lock.lock()
        defer { lock.unlock() }
        return try body()
    }

    /// DE440s, opened once and shared: Nirayana's ephemeris is immutable and thread-safe.
    static let ephemeris: Nirayana.Ephemeris = {
        guard let url = Bundle.module.url(forResource: "de440s", withExtension: "bsp") else {
            fatalError("de440s.bsp is missing from the AstralEngine bundle")
        }
        do {
            return try Nirayana.Ephemeris(url: url)
        } catch {
            fatalError("Cannot open de440s.bsp: \(error)")
        }
    }()

    static let firstSupportedJD = 2396758.5     // 1849-12-26
    static let lastSupportedJD = 2506331.5      // 2150-01-22
    /// The last day any scan may reach, leaving room for searches that look a day or two past it.
    static let lastScanJD = lastSupportedJD - 5

    // Bodies, by the codes the engine's tables use
    static let sun: Int32 = 0, moon: Int32 = 1, mercury: Int32 = 2, venus: Int32 = 3, mars: Int32 = 4
    static let jupiter: Int32 = 5, saturn: Int32 = 6, uranus: Int32 = 7, neptune: Int32 = 8, pluto: Int32 = 9
    static let meanNode: Int32 = 10, trueNode: Int32 = 11
    private static let bodies: [Nirayana.Body] = [.sun, .moon, .mercury, .venus, .mars, .jupiter, .saturn,
                                                  .uranus, .neptune, .pluto, .meanNode, .trueNode]

    // Flags
    static let flagHeliocentric: Int32 = 8
    static let flagSpeed: Int32 = 256
    static let flagSidereal: Int32 = 64 * 1024

    static let calcRise: Int32 = 1
    static let calcSet: Int32 = 2

    static let eclipseTotal: Int32 = 4
    static let eclipseAnnular: Int32 = 8
    static let eclipsePartial: Int32 = 16
    static let eclipseHybrid: Int32 = 32
    static let eclipsePenumbral: Int32 = 64

    /// Sunrise is the moment the Sun's upper limb meets the horizon, with standard refraction
    /// at sea-level pressure and 0 C: the convention the app has always used.
    private static let riseOptions = EventOptions(disc: .upperLimb, refraction: .bennett,
                                                  pressureHpa: 1013.25, temperatureC: 0.0)

    /// Nirayana's published delta T model, passed explicitly everywhere. Leaving it out of an
    /// event search makes Nirayana 1.1.1 convert the event's time with delta T fixed at the
    /// search start rather than at the event, which moved 2027's eclipses by up to half a second.
    private static let deltaT: any DeltaTModel = {
        do {
            return try DefaultDeltaT()
        } catch {
            fatalError("Delta T model unavailable: \(error)")
        }
    }()

    private static func instant(_ jdUT: Double) -> Instant {
        do {
            return try Instant(ut: jdUT, deltaT: deltaT)
        } catch {
            fatalError("Invalid moment \(jdUT): \(error)")
        }
    }

    // MARK: Calendar

    static func julday(_ year: Int, _ month: Int, _ day: Int, _ hour: Double) -> Double {
        if let jd = try? CalendarDate(year: year, month: month, day: day, hour: hour).toJulianDate().value {
            return jd
        }
        // A date that doesn't exist on the calendar (a day past the month's end, as date
        // arithmetic can produce) rolls forward, as the Gregorian formula itself does.
        let y = month <= 2 ? year - 1 : year, m = month <= 2 ? month + 12 : month
        let a = (Double(y) / 100).rounded(.down), b = 2 - a + (a / 4).rounded(.down)
        return (365.25 * Double(y + 4716)).rounded(.down) + (30.6001 * Double(m + 1)).rounded(.down)
            + Double(day) + b - 1524.5 + hour / 24
    }

    /// (year, month, day, decimal hour) for a Julian day, Gregorian calendar.
    static func revjul(_ jd: Double) -> (year: Int, month: Int, day: Int, hour: Double) {
        do {
            let date = try JulianDate(jd).toCalendar()
            return (date.year, date.month, date.day, date.hour)
        } catch {
            fatalError("Invalid Julian day \(jd): \(error)")
        }
    }

    // MARK: Positions

    /// Sidereal mode by the engine's codes: 0 Fagan-Bradley, 1 Lahiri, 3 Raman,
    /// 5 Krishnamurti, 7 Yukteshwar.
    static func setSiderealMode(_ mode: Int32) {
        activeAyanamsa = Ayanamsas.byCode[mode] ?? Ayanamsas.lahiri
    }

    static func ayanamsa(_ jdUT: Double) -> Double {
        activeAyanamsa.degrees(at: instant(jdUT))
    }

    /// Longitude, latitude, distance and their daily speeds.
    static func calc(_ jdUT: Double, _ body: Int32, _ flags: Int32) -> [Double] {
        let zodiac: Nirayana.Zodiac = flags & flagSidereal != 0 ? .sidereal(activeAyanamsa) : .tropical
        let options = PositionOptions(origin: flags & flagHeliocentric != 0 ? .heliocentric : .geocentric)
        do {
            let p = try ephemeris.position(bodies[Int(body)], at: instant(jdUT), zodiac: zodiac, options: options)
            return [p.longitude, p.latitude, p.distance, p.longitudeSpeed, p.latitudeSpeed, p.distanceSpeed]
        } catch {
            fatalError("Position of body \(body) failed at \(jdUT): \(error)")
        }
    }

    // MARK: Angles

    /// Ascendant and MC. At the geographic poles the Ascendant is undefined, so the chart is
    /// cast a fraction of a metre toward the equator; at the instant the ecliptic is tangent to
    /// the horizon, one second later. Both are imperceptible and keep every chart defined.
    static func houses(_ jdUT: Double, lat: Double, lon: Double, flags: Int32) -> (asc: Double, mc: Double) {
        let zodiac: Nirayana.Zodiac = flags & flagSidereal != 0 ? .sidereal(activeAyanamsa) : .tropical
        let latitude = abs(lat) >= 90 ? (lat > 0 ? 89.99999 : -89.99999) : lat
        for nudge in [0.0, 1.0 / 86400] {
            if let result = try? ephemeris.angles(at: instant(jdUT + nudge), latitude: latitude,
                                                  longitude: lon, zodiac: zodiac) {
                return (result.ascendant, result.mc)
            }
        }
        fatalError("No Ascendant at \(jdUT), latitude \(lat)")
    }

    /// Greenwich apparent sidereal time, in hours.
    static func siderealTime(_ jdUT: Double) -> Double {
        do {
            return try ephemeris.siderealTime(at: instant(jdUT), kind: .apparent)
        } catch {
            fatalError("Sidereal time failed at \(jdUT): \(error)")
        }
    }

    // MARK: Events

    /// The next sunrise or sunset within two days of `jdUT`. Returns 0 when the Sun doesn't
    /// rise or set in that span (polar day or night), and nil only if the search itself fails.
    static func riseTrans(_ jdUT: Double, _ body: Int32, _ event: Int32, lat: Double, lon: Double) -> Double? {
        guard let observer = try? Observer(latitude: lat, longitude: lon),
              let result = try? (event == calcRise ? ephemeris.nextRise : ephemeris.nextSet)(
                  bodies[Int(body)], instant(jdUT), observer, 2.0, riseOptions, deltaT)
        else { return nil }
        if case .event(let moment) = result { return moment.ut.value }
        return 0
    }

    /// The next global solar eclipse after `jdUT`: (type flags, time of greatest eclipse).
    static func nextSolarEclipse(after jdUT: Double) -> (type: Int32, max: Double) {
        nextEclipse(after: jdUT) { try ephemeris.nextSolarEclipse(after: $0, windowDays: 370, deltaT: deltaT) }
    }

    /// The next lunar eclipse after `jdUT`: (type flags, time of maximum).
    static func nextLunarEclipse(after jdUT: Double) -> (type: Int32, max: Double) {
        nextEclipse(after: jdUT) { try ephemeris.nextLunarEclipse(after: $0, windowDays: 370, deltaT: deltaT) }
    }

    /// Nirayana searches a window of at most 370 days; eclipses come at least twice a year, so
    /// stepping window by window finds "the next one, whenever it is" in one step in practice.
    private static func nextEclipse(after jdUT: Double,
                                    _ search: (Instant) throws -> Nirayana.Eclipse?) -> (type: Int32, max: Double) {
        var cursor = jdUT
        for _ in 0..<4 {
            if let eclipse = try? search(instant(cursor)) {
                let bits: Int32 = switch eclipse.kind {
                case .total: eclipseTotal
                case .annular: eclipseAnnular
                case .hybrid: eclipseHybrid
                case .partial: eclipsePartial
                case .penumbral: eclipsePenumbral
                }
                return (bits, eclipse.time.ut.value)
            }
            cursor += 370
        }
        return (0, 0)
    }
}

/// The five ayanamsas the app offers, anchored to reproduce the established values at J2000.
private enum Ayanamsas {
    static let lahiri = make(.lahiri)
    static let byCode: [Int32: Nirayana.Ayanamsa] = [
        0: make(.faganBradley), 1: lahiri, 3: make(.raman), 5: make(.krishnamurti), 7: make(.yukteshwar),
    ]

    private static func make(_ name: Nirayana.AyanamsaName) -> Nirayana.Ayanamsa {
        do {
            return try Nirayana.Ayanamsa(name, anchorMode: .referenceJ2000)
        } catch {
            fatalError("Ayanamsa \(name): \(error)")
        }
    }
}
