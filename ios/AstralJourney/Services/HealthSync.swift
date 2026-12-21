import Foundation
import HealthKit

/// Two-way mood sync with Apple Health's State of Mind (iOS 18+).
/// Moods logged in Health by any app (the Health app, Mindfulness on Apple Watch, journaling
/// apps) appear in the journal, and moods logged here are saved to Health, so nobody logs twice.
final class HealthSync: @unchecked Sendable {
    static let shared = HealthSync()
    private let store = HKHealthStore()
    private let type = HKSampleType.stateOfMindType()

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    func requestAuthorization() async -> Bool {
        guard isAvailable else { return false }
        do {
            try await store.requestAuthorization(toShare: [type], read: [type])
            return true
        } catch {
            return false
        }
    }

    /// Whether moods may be written to Health. Health never says whether reading was allowed.
    var canSave: Bool { isAvailable && store.authorizationStatus(for: type) == .sharingAuthorized }

    /// Saves a journal entry as a daily mood. Returns the Health sample's id.
    func save(_ entry: JournalEntry) async -> UUID? {
        guard isAvailable, store.authorizationStatus(for: type) == .sharingAuthorized,
              let day = Date.fromDayKey(entry.date) else { return nil }
        let when = Calendar.current.isDateInToday(day) ? Date() : day
        let sample = HKStateOfMind(date: when, kind: .dailyMood, valence: entry.mood.valence,
                                   labels: Self.labels(for: entry.mood),
                                   associations: entry.tags.compactMap { Self.associations[$0] })
        do {
            try await store.save(sample)
            return sample.uuid
        } catch {
            return nil
        }
    }

    struct DayMood: Sendable {
        var id: UUID
        var day: String
        var valence: Double
    }

    /// One mood per day from Health: the daily mood if there is one, else the average of momentary emotions.
    func recentMoods(days: Int) async -> [DayMood] {
        guard isAvailable else { return [] }
        let start = Calendar.current.date(byAdding: .day, value: -days, to: Date())!
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.stateOfMind(HKQuery.predicateForSamples(withStart: start, end: nil))],
            sortDescriptors: [SortDescriptor(\.startDate)])
        guard let samples = try? await descriptor.result(for: store) else { return [] }
        var byDay: [String: [HKStateOfMind]] = [:]
        for s in samples { byDay[s.startDate.dayKey, default: []].append(s) }
        return byDay.map { day, list in
            if let daily = list.last(where: { $0.kind == .dailyMood }) {
                return DayMood(id: daily.uuid, day: day, valence: daily.valence)
            }
            let mean = list.map(\.valence).reduce(0, +) / Double(list.count)
            return DayMood(id: list[0].uuid, day: day, valence: mean)
        }.sorted { $0.day < $1.day }
    }

    static func labels(for mood: Mood) -> [HKStateOfMind.Label] {
        switch mood {
        case .heavy: [.sad, .drained]
        case .low: [.discouraged]
        case .okay: [.indifferent]
        case .good: [.content]
        case .radiant: [.joyful]
        }
    }

    static let associations: [String: HKStateOfMind.Association] = [
        "Work": .work, "Love": .partner, "Family": .family, "Health": .health,
        "Sleep": .selfCare, "Social": .friends, "Creative": .hobbies, "Money": .money,
    ]
}
