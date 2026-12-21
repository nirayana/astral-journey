import AstralEngine
import Foundation
import UserNotifications

extension SkyAlert {
    /// Survives recomputation: the engine's `id` ends in a list index that shifts as days pass.
    var reminderKey: String { "\(kind)|\(planet)|\(date)|\(title)" }
}

/// Local notifications for sky alerts. Nothing leaves the device: every reminder is
/// scheduled here from the on-device ephemeris.
@MainActor
final class Notifications {
    static let shared = Notifications()
    private let center = UNUserNotificationCenter.current()
    private let prefix = "alert."
    private var generation = UUID()
    private let sunrisePrefix = "sunrise."
    private var sunriseGeneration = UUID()
    /// UserDefaults key for the opt-in sunrise note (`SunriseSettingsSection`).
    nonisolated static let sunriseKey = "sunriseNote"
    /// The sunrise note covers this many days, one pending request each.
    private let sunriseDays = 7

    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    var isAuthorized: Bool {
        get async { await center.notificationSettings().authorizationStatus == .authorized }
    }

    /// Drops every alert reminder. The sunrise notes are a separate set and stay until
    /// `syncSunrise` or `clearSunrise` replaces them.
    func clear() {
        generation = UUID()
        Task { await removeStale(prefix: prefix, keeping: { $0.generation }) }
    }

    /// Removes pending requests of one kind that do not belong to that kind's current generation.
    private func removeStale(prefix: String, keeping current: @MainActor (Notifications) -> UUID) async {
        let pending = await center.pendingNotificationRequests()
        let keep = "\(prefix)\(current(self))."
        let stale = pending.map(\.identifier).filter { $0.hasPrefix(prefix) && !$0.hasPrefix(keep) }
        if !stale.isEmpty { center.removePendingNotificationRequests(withIdentifiers: stale) }
    }

    /// Replaces every scheduled alert reminder with the current set:
    /// major alerts (when switched on) and any alert the person asked to be reminded of.
    func sync(alerts: Alerts, prefs: Preferences, person: String) async {
        clear()
        let generation = generation
        guard await isAuthorized, self.generation == generation, !Task.isCancelled else { return }

        let now = Date()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let chosen = alerts.alerts.filter { alert in
            alert.moment > now && (prefs.remindedAlertIDs.contains(alert.reminderKey)
                                   || (prefs.notifyMajorAlerts && alert.intensity >= 3))
        }
        // iOS keeps at most 64 pending requests: seven are the sunrise notes, and each alert takes
        // two, soonest first, so 28 alerts (56) plus 7 stay under the limit.
        for alert in chosen.prefix(28) {
            guard self.generation == generation, !Task.isCancelled else { return }
            let week = alert.kind == "dasha" || alert.kind == "eclipse" || alert.kind == "sade_sati"
            await schedule(alert, daysBefore: week ? 7 : 1, hour: 9, person: person,
                           calendar: calendar, generation: generation)
            await schedule(alert, daysBefore: 0, hour: 8, person: person,
                           calendar: calendar, generation: generation)
        }
    }

    private func schedule(_ alert: SkyAlert, daysBefore: Int, hour: Int, person: String,
                          calendar: Calendar, generation: UUID) async {
        guard self.generation == generation, !Task.isCancelled,
              let day = calendar.date(byAdding: .day, value: -daysBefore, to: alert.moment),
              var fire = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) else { return }
        if daysBefore == 0 && fire > alert.moment { fire = alert.moment.addingTimeInterval(-2 * 3600) }
        guard fire > Date() else { return }
        let content = UNMutableNotificationContent()
        // Rescheduled whenever the zone changes, so "Tomorrow" is right where the phone is.
        content.title = "\(daysBefore == 0 ? "Today" : daysBefore == 1 ? "Tomorrow" : "In a week"): \(alert.title)"
        content.body = alert.detail
        content.subtitle = person.isEmpty ? "" : "For \(person)"
        content.sound = .default
        content.threadIdentifier = "sky-alerts"
        content.userInfo = ["alertID": alert.id]
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let trigger = UNCalendarNotificationTrigger(
            dateMatching: utc.dateComponents([.calendar, .timeZone, .year, .month, .day, .hour, .minute, .second], from: fire),
            repeats: false)
        let identifier = "\(prefix)\(generation).\(alert.reminderKey).\(daysBefore)"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        try? await center.add(request)
        if self.generation != generation || Task.isCancelled {
            center.removePendingNotificationRequests(withIdentifiers: [identifier])
        }
    }
}

// MARK: - The sunrise moment

/// One notification at each day's sunrise at the timing place: the day's level as the title and its
/// Tara as the reason. Opt-in (`sunriseKey`), scheduled for the next seven days from the engine's own
/// day windows, so nothing is fetched. Replaced whole on every sync; never touches the alert reminders.
extension Notifications {
    var sunriseEnabled: Bool { UserDefaults.standard.bool(forKey: Self.sunriseKey) }

    /// Removes every pending sunrise note.
    func clearSunrise() {
        sunriseGeneration = UUID()
        Task { await removeStale(prefix: sunrisePrefix, keeping: { $0.sunriseGeneration }) }
    }

    /// Replaces the sunrise notes. Call whenever the timing place or the chart changes, and when the
    /// setting is switched. A nil chart, a switched-off setting or missing permission leaves none.
    /// `place` is the place Today is read for (nil: the birthplace, as in `computeTiming`).
    func syncSunrise(chart: Kundli?, place: SavedPlace?, person: String) async {
        sunriseGeneration = UUID()
        let generation = sunriseGeneration
        await removeStale(prefix: sunrisePrefix, keeping: { $0.sunriseGeneration })
        guard sunriseEnabled, let chart, await isAuthorized,
              sunriseGeneration == generation, !Task.isCancelled else { return }

        let days = sunriseDays
        let notes = await Task.detached(priority: .utility) { Self.sunriseNotes(chart: chart, place: place, days: days) }.value
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        for note in notes {
            guard sunriseGeneration == generation, !Task.isCancelled else { return }
            let content = UNMutableNotificationContent()
            content.title = "A \(Theme.levelNames[min(max(note.level, 0), 3)].lowercased()) day"
            content.body = Self.sunriseReason(note.tara)
            content.subtitle = person.isEmpty ? "" : "For \(person)"
            content.sound = .default
            content.threadIdentifier = "sunrise"
            let trigger = UNCalendarNotificationTrigger(
                dateMatching: utc.dateComponents([.calendar, .timeZone, .year, .month, .day, .hour, .minute, .second], from: note.fire),
                repeats: false)
            let identifier = "\(sunrisePrefix)\(generation).\(note.date)"
            try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
            if sunriseGeneration != generation || Task.isCancelled {
                center.removePendingNotificationRequests(withIdentifiers: [identifier])
            }
        }
    }

    struct SunriseNote: Sendable { var date: String; var fire: Date; var level: Int; var tara: Tara }

    /// The coming sunrises with their verdicts. Each day is read at its own local noon, so the engine
    /// names that sunrise-to-sunrise day (FB-06), with the zone's offset in force on that date.
    nonisolated static func sunriseNotes(chart: Kundli, place: SavedPlace?, days: Int) -> [SunriseNote] {
        let now = AppClock.now
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = place?.zone ?? .current
        let start = calendar.startOfDay(for: now)
        var notes: [SunriseNote] = []
        for offset in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: offset, to: start),
                  let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) else { continue }
            let here = place?.here(on: noon.zoneKey(in: calendar.timeZone))
            let daily = AstralEngine.daily(for: chart, here: here, days: 1, nowUTC: NaiveDateTime.utcNow(noon))
            let today = daily.today
            guard let level = today.level, let tara = today.tara else { continue }
            let fire = Date(timeIntervalSince1970: Double(today.sunrise.start) / 1000 + 3)
            guard fire > now, notes.allSatisfy({ $0.date != today.date }) else { continue }
            notes.append(SunriseNote(date: today.date, fire: fire, level: level, tara: tara))
        }
        return notes
    }

    /// "Sampat, the star of wealth". The two friends read as people, not as a quality.
    nonisolated static func sunriseReason(_ tara: Tara) -> String {
        switch tara.name {
        case "Mitra": "Mitra, the star of the friend"
        case "Parama Mitra": "Parama Mitra, the star of the best friend"
        default: "\(tara.name), the star of \(tara.english.lowercased())"
        }
    }
}

private nonisolated extension Date {
    func zoneKey(in zone: TimeZone) -> String {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zone
        let p = c.dateComponents([.year, .month, .day], from: self)
        return String(format: "%04d-%02d-%02d", p.year!, p.month!, p.day!)
    }
}
