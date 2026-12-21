import CryptoKit
import Foundation

// The year of scored sunrises, filled month by month and kept on disk, so the calendar opens at
// once (FB-08). Scores are computed only by `computeCalendar`; this file stores and reloads them.

public extension AstralEngine {
    /// The sunrise calendar alone, without today's windows. Each row is the same one
    /// `daily(for:here:days:start:)` returns for that date.
    static func calendar(for kundli: Kundli, here: Here? = nil, start: String, days: Int) -> [CalendarDay] {
        guard days > 0, let first = NaiveDateTime.fromISODate(start) else { return [] }
        let b = kundli.birthInput
        let at = here ?? Here(lat: b.lat, lon: b.lon, tzOffset: b.tzOffset)
        let moon = kundli.planet("Moon")
        return Sky.serialized {
            computeCalendar(start: first, days: days, lat: at.lat, lon: at.lon, tzOffset: at.tzOffset,
                            natalNakshatra: moon.nakshatraIndex, natalMoonSign: moon.signIndex, ayanamsa: b.ayanamsa)
        }
    }
}

/// Scored days on disk, one file per set of inputs a score depends on: the observer's place and
/// UTC offset, the natal Moon's nakshatra and sign, the ayanamsa, and `version`. Days are stored
/// by date, so a new day or a new year reuses everything still in the window.
public struct CalendarCache: Sendable {
    /// Bump whenever the scoring in `computeCalendar` or `CalendarDay` changes.
    public static let version = 1
    /// Files kept: enough for several people and places.
    static let keep = 12

    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    /// The app's cache folder; the system may empty it, which only costs a recomputation.
    public static var standard: CalendarCache {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return CalendarCache(directory: caches.appendingPathComponent("CalendarCache", isDirectory: true))
    }

    public static func key(for kundli: Kundli, here: Here?) -> String {
        let b = kundli.birthInput
        let at = here ?? Here(lat: b.lat, lon: b.lon, tzOffset: b.tzOffset)
        let moon = kundli.planet("Moon")
        return "v\(version)|\(at.lat)|\(at.lon)|\(at.tzOffset)|\(moon.nakshatraIndex)|\(moon.signIndex)|\(b.ayanamsa)"
    }

    private func url(_ key: String) -> URL {
        let digest = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return directory.appendingPathComponent(digest + ".json")
    }

    private struct File: Codable {
        var key: String
        var days: [CalendarDay]
    }

    /// Scored days by date; empty when nothing is stored or the file is unreadable.
    public func load(_ key: String) -> [String: CalendarDay] {
        guard let raw = try? Data(contentsOf: url(key)),
              let file = try? JSONDecoder().decode(File.self, from: raw), file.key == key else { return [:] }
        return Dictionary(file.days.map { ($0.date, $0) }, uniquingKeysWith: { a, _ in a })
    }

    /// Stores the days from `from` onwards (earlier ones are past) and prunes the oldest files.
    public func save(_ key: String, days: [String: CalendarDay], from: String) {
        let kept = days.values.filter { $0.date >= from }.sorted { $0.date < $1.date }
        guard !kept.isEmpty, let data = try? JSONEncoder().encode(File(key: key, days: kept)) else { return }
        let fm = FileManager.default
        try? fm.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: url(key), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        let files = (try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        guard files.count > Self.keep else { return }
        func modified(_ u: URL) -> Date { (try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast }
        for old in files.sorted(by: { modified($0) > modified($1) }).dropFirst(Self.keep) { try? fm.removeItem(at: old) }
    }
}
