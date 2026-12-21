import Foundation

// Helpers that reproduce Python's numeric semantics, so the Swift engine returns
// exactly what the Python engine returns (the golden tests compare them leaf by leaf).

/// Python's float `%`: the result takes the sign of the divisor.
@inline(__always)
func pyMod(_ a: Double, _ b: Double) -> Double {
    var m = fmod(a, b)
    if m != 0 {
        if (b < 0) != (m < 0) { m += b }
    } else {
        m = copysign(0, b)
    }
    return m
}

/// Python's int `%` (floor modulo).
@inline(__always)
func pyMod(_ a: Int, _ b: Int) -> Int {
    let r = a % b
    return (r != 0 && (r < 0) != (b < 0)) ? r + b : r
}

/// Python's `round(x, digits)`: correctly rounded, ties to even on the exact binary value.
func pyRound(_ x: Double, _ digits: Int) -> Double {
    guard x.isFinite else { return x }
    return Double(String(format: "%.\(digits)f", x)) ?? x
}

/// Python's `round(x)`: banker's rounding to an integer.
@inline(__always)
func pyRound(_ x: Double) -> Int {
    Int(x.rounded(.toNearestOrEven))
}

/// Python's `f"{x:.Nf}"`.
func pyFixed(_ x: Double, _ digits: Int) -> String {
    String(format: "%.\(digits)f", x)
}

/// Python's `str(float)`: the shortest repr that round-trips, e.g. "2.0", "0.5", "23.5".
func pyFloatString(_ x: Double) -> String { "\(x)" }

/// Python's `f"{x:+g}"` for UTC offsets such as 5.5 → "+5.5", -4 → "-4".
func pySignedG(_ x: Double) -> String {
    let body = x == x.rounded() ? String(Int(abs(x))) : String(format: "%g", abs(x))
    return (x < 0 ? "-" : "+") + body
}

func zeroPad(_ n: Int, _ width: Int = 2) -> String {
    let s = String(abs(n))
    let padded = s.count >= width ? s : String(repeating: "0", count: width - s.count) + s
    return n < 0 ? "-" + padded : padded
}

/// A stable sort (Python's `sorted`), descending when `reverse` is true.
func stableSorted<T>(_ items: [T], reverse: Bool = false, by key: (T) -> Double) -> [T] {
    let keyed = items.enumerated().map { (index: $0.offset, key: key($0.element), item: $0.element) }
    return keyed.sorted { a, b in
        if a.key != b.key { return reverse ? a.key > b.key : a.key < b.key }
        return a.index < b.index
    }.map(\.item)
}

/// The first element with the smallest key (Python's `min(..., key=)`).
func firstMin<T>(_ items: [T], by key: (T) -> Double) -> T? {
    var best: T?
    var bestKey = Double.infinity
    for item in items {
        let k = key(item)
        if best == nil || k < bestKey {
            best = item
            bestKey = k
        }
    }
    return best
}

// MARK: - Naive datetimes (Python `datetime` without tzinfo)

/// A calendar date-time with microsecond precision and no time zone,
/// matching Python's naive `datetime` arithmetic.
public struct NaiveDateTime: Comparable, Hashable, Sendable {
    /// Microseconds since 0001-01-01 00:00:00 (proleptic Gregorian).
    public let micros: Int64

    static let microsPerSecond: Int64 = 1_000_000
    static let microsPerDay: Int64 = 86_400_000_000

    public init(micros: Int64) { self.micros = micros }

    public init(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0,
                _ second: Int = 0, _ microsecond: Int = 0) {
        let days = Int64(NaiveDateTime.ordinal(year, month, day) - 1)
        let secs = Int64(hour * 3600 + minute * 60 + second)
        micros = days * NaiveDateTime.microsPerDay + secs * NaiveDateTime.microsPerSecond + Int64(microsecond)
    }

    public static func < (a: NaiveDateTime, b: NaiveDateTime) -> Bool { a.micros < b.micros }

    // Python's date.toordinal(): 0001-01-01 is day 1.
    static func ordinal(_ year: Int, _ month: Int, _ day: Int) -> Int {
        let y = year - 1
        let daysBeforeYear = y * 365 + y / 4 - y / 100 + y / 400
        let cumulative = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334]
        var daysBeforeMonth = cumulative[month - 1]
        if month > 2 && isLeap(year) { daysBeforeMonth += 1 }
        return daysBeforeYear + daysBeforeMonth + day
    }

    static func isLeap(_ y: Int) -> Bool { y % 4 == 0 && (y % 100 != 0 || y % 400 == 0) }

    static func fromOrdinal(_ n: Int) -> (year: Int, month: Int, day: Int) {
        // Port of CPython's _ord2ymd
        var n = n - 1
        let n400 = n / 146_097; n %= 146_097
        var year = n400 * 400 + 1
        let n100 = n / 36_524; n %= 36_524
        let n4 = n / 1_461; n %= 1_461
        let n1 = n / 365; n %= 365
        year += n100 * 100 + n4 * 4 + n1
        if n1 == 4 || n100 == 4 { return (year - 1, 12, 31) }
        let leap = n1 == 3 && (n4 != 24 || n100 == 3)
        let cumulative = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334, 365]
        var month = (n + 50) >> 5
        var preceding = cumulative[month - 1] + ((month > 2 && leap) ? 1 : 0)
        if preceding > n {
            month -= 1
            preceding -= (month == 2 && leap) ? 29 : [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1]
        }
        return (year, month, n - preceding + 1)
    }

    public var components: (year: Int, month: Int, day: Int, hour: Int, minute: Int, second: Int, microsecond: Int) {
        let days = Int(micros >= 0 ? micros / NaiveDateTime.microsPerDay
                                   : (micros - NaiveDateTime.microsPerDay + 1) / NaiveDateTime.microsPerDay)
        let rest = micros - Int64(days) * NaiveDateTime.microsPerDay
        let (y, m, d) = NaiveDateTime.fromOrdinal(days + 1)
        let secs = Int(rest / NaiveDateTime.microsPerSecond)
        return (y, m, d, secs / 3600, (secs % 3600) / 60, secs % 60, Int(rest % NaiveDateTime.microsPerSecond))
    }

    public var year: Int { components.year }
    public var month: Int { components.month }
    public var day: Int { components.day }

    /// The date part at midnight.
    public var startOfDay: NaiveDateTime {
        let c = components
        return NaiveDateTime(c.year, c.month, c.day)
    }

    /// Python's `date.weekday()`: Monday = 0 … Sunday = 6.
    public var weekday: Int {
        let c = components
        return (NaiveDateTime.ordinal(c.year, c.month, c.day) + 6) % 7
    }

    public func adding(_ delta: TimeDelta) -> NaiveDateTime { NaiveDateTime(micros: micros + delta.micros) }
    public func addingDays(_ days: Int) -> NaiveDateTime { NaiveDateTime(micros: micros + Int64(days) * NaiveDateTime.microsPerDay) }

    /// "DD/MM/YYYY"
    public var dmy: String {
        let c = components
        return "\(zeroPad(c.day))/\(zeroPad(c.month))/\(zeroPad(c.year, 4))"
    }

    /// "YYYY-MM-DD"
    public var isoDate: String {
        let c = components
        return "\(zeroPad(c.year, 4))-\(zeroPad(c.month))-\(zeroPad(c.day))"
    }

    /// "HH:MM"
    public var hhmm: String {
        let c = components
        return "\(zeroPad(c.hour)):\(zeroPad(c.minute))"
    }

    /// Python's `datetime.isoformat()`.
    public var isoFormat: String {
        let c = components
        var s = "\(isoDate)T\(zeroPad(c.hour)):\(zeroPad(c.minute)):\(zeroPad(c.second))"
        if c.microsecond != 0 { s += "." + zeroPad(c.microsecond, 6) }
        return s
    }

    /// Parses "DD/MM/YYYY".
    public static func fromDMY(_ s: String) -> NaiveDateTime? {
        let parts = s.split(separator: "/").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return NaiveDateTime(parts[2], parts[1], parts[0])
    }

    /// Parses "YYYY-MM-DD".
    public static func fromISODate(_ s: String) -> NaiveDateTime? {
        let parts = s.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return NaiveDateTime(parts[0], parts[1], parts[2])
    }

    /// The current wall-clock time in UTC.
    public static func utcNow(_ date: Date = Date()) -> NaiveDateTime {
        let unixMicros = Int64((date.timeIntervalSince1970 * 1_000_000).rounded(.down))
        return NaiveDateTime(1970, 1, 1).adding(TimeDelta(micros: unixMicros))
    }

    /// The current wall-clock time in a time zone (Python's naive `datetime.now()`).
    public static func localNow(_ date: Date = Date(), timeZone: TimeZone = .current) -> NaiveDateTime {
        utcNow(date).adding(TimeDelta(seconds: Double(timeZone.secondsFromGMT(for: date))))
    }
}

/// Python's `timedelta`, built from a float the way CPython rounds it.
public struct TimeDelta: Sendable {
    public let micros: Int64

    public init(micros: Int64) { self.micros = micros }

    public init(days: Double) { micros = TimeDelta.accumulate(days, factor: NaiveDateTime.microsPerDay) }
    public init(seconds: Double) { micros = TimeDelta.accumulate(seconds, factor: NaiveDateTime.microsPerSecond) }
    public init(hours: Double) { micros = TimeDelta.accumulate(hours, factor: 3_600_000_000) }

    // CPython's delta_new/accum: whole units exactly, the fraction truncated to whole
    // microseconds, and the leftover rounded half-to-even against the running total.
    private static func accumulate(_ value: Double, factor: Int64) -> Int64 {
        let intPart = value.rounded(.towardZero)
        var sum = Int64(intPart) * factor
        let frac = value - intPart
        if frac == 0 { return sum }
        let scaled = frac * Double(factor)
        let whole = scaled.rounded(.towardZero)
        sum += Int64(whole)
        let leftover = scaled - whole
        if leftover != 0 {
            var wholeUs = leftover.rounded()
            if abs(wholeUs - leftover) == 0.5 {
                let isOdd = Double(sum & 1)
                wholeUs = 2.0 * ((leftover + isOdd) * 0.5).rounded() - isOdd
            }
            sum += Int64(wholeUs)
        }
        return sum
    }
}
