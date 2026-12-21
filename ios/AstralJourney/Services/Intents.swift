import AppIntents
import AstralEngine
import Foundation

// Siri, Shortcuts and Spotlight. Each answer is also returned as text, so a shortcut can pass
// it on to Apple Intelligence, ChatGPT, Claude or any other app. Everything is computed on the
// device, and the phone must be unlocked because the answers come from personal data.

enum AstralIntentError: Error, CustomLocalizedStringResourceConvertible {
    case noChart
    var localizedStringResource: LocalizedStringResource { "Add your birth details in Astral Journey first." }
}

/// The person marked as "me", or the active person when nobody is.
@MainActor
private func myChart() async throws -> (Profile, Kundli) {
    let model = AppModel.shared
    model.reload()
    guard let person = model.profiles.first(where: { $0.relation == .me }) ?? model.active,
          let chart = await model.kundli(for: person.id) else { throw AstralIntentError.noChart }
    return (person, chart)
}

private func today(for chart: Kundli) async -> DayWindows {
    let here = await AppModel.shared.timingPlace()?.here
    let now = AppClock.utcNow
    return await Task.detached { AstralEngine.daily(for: chart, here: here, days: 1, nowUTC: now).today }.value
}

nonisolated struct TodayIntent: AppIntent {
    static let title: LocalizedStringResource = "How's My Day"
    static let description = IntentDescription("Today's quality, planetary hour and windows, from your chart.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let (_, chart) = try await myChart()
        let text = AIContext.today(await today(for: chart))
        return .result(value: text, dialog: "\(text)")
    }
}

nonisolated struct PlanetaryHourIntent: AppIntent {
    static let title: LocalizedStringResource = "Current Planetary Hour"
    static let description = IntentDescription("The planetary hour you're in and what it favours.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let (_, chart) = try await myChart()
        let day = await today(for: chart)
        let text = AIContext.hour(day).map { "\($0.ruler) hour until \($0.endLabel). Good for \($0.quality)." }
            ?? "The first hour begins at sunrise, \(day.sunrise.startLabel)."
        return .result(value: text, dialog: "\(text)")
    }
}

nonisolated struct NextSkyEventIntent: AppIntent {
    static let title: LocalizedStringResource = "Next Sky Event"
    static let description = IntentDescription("The next major transit, eclipse or dasha change for your chart.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let (_, chart) = try await myChart()
        let here = await AppModel.shared.timingPlace()?.here
        let now = AppClock.utcNow
        let alerts = await Task.detached { AstralEngine.alerts(for: chart, here: here, startUTC: now, days: 365).alerts }.value
        let text = alerts.first { $0.intensity >= 2 && $0.moment > AppClock.now }.map(AIContext.alert)
            ?? "A quiet year ahead: no major events."
        return .result(value: text, dialog: "\(text)")
    }
}

nonisolated struct ChartForAIIntent: AppIntent {
    static let title: LocalizedStringResource = "Get My Chart for AI"
    static let description = IntentDescription("Your chart as a ready-made prompt for ChatGPT, Claude or any AI you use. No remedies.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let (person, chart) = try await myChart()
        let strength = await AppModel.shared.strength(for: chart)
        return .result(value: AIContext.readingPrompt(chart, accuracy: person.timeAccuracy, strength: strength),
                       dialog: "Here's \(person.birth.name.isEmpty ? "your" : person.birth.name + "'s") chart.")
    }
}

nonisolated enum MoodChoice: Int, AppEnum {
    case heavy = 1, low, okay, good, radiant

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Mood"
    static let caseDisplayRepresentations: [MoodChoice: DisplayRepresentation] = [
        .heavy: DisplayRepresentation(title: "Heavy", image: .init(systemName: "cloud.rain")),
        .low: DisplayRepresentation(title: "Low", image: .init(systemName: "cloud")),
        .okay: DisplayRepresentation(title: "Okay", image: .init(systemName: "cloud.sun")),
        .good: DisplayRepresentation(title: "Good", image: .init(systemName: "sun.max")),
        .radiant: DisplayRepresentation(title: "Radiant", image: .init(systemName: "sparkles")),
    ]
}

struct LogMoodIntent: AppIntent {
    static let title: LocalizedStringResource = "Log Mood"
    static let description = IntentDescription("Log today's mood in your journal, and in Health if it's connected.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication

    @Parameter(title: "Mood")
    var mood: MoodChoice

    static var parameterSummary: some ParameterSummary { Summary("Log a \(\.$mood) day") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let (person, _) = try await myChart()
        let model = AppModel.shared
        let day = AppClock.now.dayKey
        let value = Mood(rawValue: mood.rawValue) ?? .okay
        var entry = model.journal(for: person.id).first { $0.date == day } ?? JournalEntry(date: day, mood: value)
        entry.mood = value
        model.log(entry, for: person.id)
        return .result(dialog: "Logged a \(value.label.lowercased()) day.")
    }
}

nonisolated struct AstralShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: TodayIntent(), phrases: [
            "How's my day in \(.applicationName)",
            "What's my day like in \(.applicationName)",
        ], shortTitle: "My Day", systemImageName: "sun.horizon")
        AppShortcut(intent: PlanetaryHourIntent(), phrases: [
            "What's the planetary hour in \(.applicationName)",
            "Which hora is it in \(.applicationName)",
        ], shortTitle: "Planetary Hour", systemImageName: "clock")
        AppShortcut(intent: NextSkyEventIntent(), phrases: [
            "What's next in the sky in \(.applicationName)",
            "Next sky event in \(.applicationName)",
        ], shortTitle: "Next Sky Event", systemImageName: "sparkles")
        AppShortcut(intent: LogMoodIntent(), phrases: [
            "Log my mood in \(.applicationName)",
            "Log a \(\.$mood) day in \(.applicationName)",
        ], shortTitle: "Log Mood", systemImageName: "face.smiling")
        AppShortcut(intent: ChartForAIIntent(), phrases: [
            "Get my chart from \(.applicationName)",
            "Share my chart from \(.applicationName)",
        ], shortTitle: "Chart for AI", systemImageName: "text.bubble")
    }
}
