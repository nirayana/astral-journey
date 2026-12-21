import AstralEngine
import Foundation

nonisolated enum Relation: String, Codable, CaseIterable, Identifiable {
    case me, partner, family, friend, other
    var id: String { rawValue }
    var label: String {
        switch self {
        case .me: "Me"
        case .partner: "Partner"
        case .family: "Family"
        case .friend: "Friend"
        case .other: "Other"
        }
    }
}

nonisolated enum TimeAccuracy: String, Codable, CaseIterable, Identifiable {
    case exact, approx, unknown, rectified
    var id: String { rawValue }
    var label: String {
        switch self {
        case .exact: "Exact"
        case .approx: "Approximate"
        case .unknown: "Unknown"
        case .rectified: "Rectified"
        }
    }
    var note: String {
        switch self {
        case .exact: "From a birth certificate or hospital record."
        case .approx: "Remembered or rounded, within about an hour."
        case .unknown: "We'll use noon and show what depends on the time."
        case .rectified: "Fine-tuned in Birth Time."
        }
    }
    /// The Birth Time window that suits how much the time is trusted.
    var scrubWindow: Int {
        switch self {
        case .unknown: 120
        case .approx: 60
        default: 30
        }
    }
    var isUncertain: Bool { self == .approx || self == .unknown }
}

/// A person whose chart lives on this device.
nonisolated struct Profile: Codable, Identifiable, Hashable {
    var id = UUID()
    var relation: Relation = .me
    var timeAccuracy: TimeAccuracy = .exact
    var birth: BirthDetails
    var createdAt = Date()
    /// Ascendant, Moon and Sun signs, cached for lists.
    var summary: Summary?

    struct Summary: Codable, Hashable {
        var ascendant: String
        var moon: String
        var sun: String
    }

    var name: String { birth.name }
    var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        return parts.map { String($0.prefix(1)) }.joined().uppercased()
    }

    var birthDate: Date {
        var c = DateComponents()
        (c.year, c.month, c.day, c.hour, c.minute) = (birth.year, birth.month, birth.day, birth.hour, birth.minute)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: Int(birth.tzOffset * 3600)) ?? .gmt
        return cal.date(from: c) ?? Date()
    }

    var bornLabel: String {
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        let time = String(format: "%02d:%02d", birth.hour, birth.minute)
        return "\(birth.day) \(months[birth.month - 1]) \(birth.year), \(time)"
    }
}

nonisolated enum Mood: Int, Codable, CaseIterable, Identifiable {
    case heavy = 1, low, okay, good, radiant
    var id: Int { rawValue }
    var label: String { ["Heavy", "Low", "Okay", "Good", "Radiant"][rawValue - 1] }
    var hex: UInt32 { [0xB5715F, 0xD9A48F, 0xCFC9BC, 0x9CB690, 0x4E7A46][rawValue - 1] }
    var symbol: String {
        ["cloud.rain", "cloud", "cloud.sun", "sun.max", "sparkles"][rawValue - 1]
    }
    /// HealthKit valence, -1 … 1.
    var valence: Double { Double(rawValue - 3) / 2 }

    init(valence: Double) {
        self = Mood(rawValue: min(5, max(1, Int((valence * 2 + 3).rounded())))) ?? .okay
    }
}

nonisolated struct JournalEntry: Codable, Identifiable, Hashable {
    var date: String   // YYYY-MM-DD, local
    var mood: Mood
    var energy: Int?   // 0 low, 1 steady, 2 high
    var tags: [String] = []
    var note = ""
    var source: Source = .app
    /// The Health sample this entry mirrors, so syncing never duplicates.
    var healthID: UUID?

    enum Source: String, Codable { case app, health }
    var id: String { date }

    static let tags = ["Work", "Love", "Family", "Health", "Sleep", "Social", "Creative", "Money"]
    static let energyLabels = ["Low", "Steady", "High"]
}

nonisolated struct Preferences: Codable, Hashable {
    var alertsMajorOnly = true
    var alertKinds: Set<String> = []          // empty = all kinds
    var notifyMajorAlerts = false
    var remindedAlertIDs: Set<String> = []
    var healthSync = false
    var chartStyle = ChartStyle.north
    var defaultAyanamsa = "lahiri"
    /// Where today's timings are for, when chosen by hand. Nil follows the device.
    var todayPlace: SavedPlace?
    /// The device's last known place, so timings are right at launch and offline.
    var lastLocated: SavedPlace?
    /// How much a chart screen shows at first. Optional so files saved before it existed still
    /// load; those read as Detailed, so existing readers keep what they had. New installs start
    /// in Simple.
    var readingDepth: ReadingDepth? = .simple

    enum ChartStyle: String, Codable, CaseIterable { case north, south }
}

/// Simple leads with plain meaning; Detailed adds the working. Presentation only: both show the
/// same facts and the same numbers.
nonisolated enum ReadingDepth: String, Codable, CaseIterable { case simple, detailed }

/// Everything the app persists, in one file.
nonisolated struct AppData: Codable {
    var profiles: [Profile] = []
    var activeID: UUID?
    var journal: [UUID: [JournalEntry]] = [:]
    var prefs = Preferences()
}

nonisolated extension Date {
    /// YYYY-MM-DD in the device's zone, always Gregorian.
    var dayKey: String {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: self)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    static func fromDayKey(_ key: String) -> Date? {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return Calendar(identifier: .gregorian).date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
    }
}
