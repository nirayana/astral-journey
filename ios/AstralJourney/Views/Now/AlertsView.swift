import AstralEngine
import SwiftUI

struct AlertsView: View {
    let chart: Kundli
    @Environment(AppModel.self) private var model
    @State private var majorOnly = true
    @State private var kind: String?
    @State private var presentation = AlertPresentation()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isSimple) private var simple

    private static let kinds: [(String?, String)] = [
        (nil, "All"), ("transit", "Transits"), ("station", "Stations"), ("eclipse", "Eclipses"),
        ("ingress", "Sign changes"), ("dasha", "Dashas"), ("sade_sati", "Sade Sati"),
    ]

    var body: some View {
        Screen(title: "Sky Alerts", about: "Only what touches your chart, twelve months ahead.") {
            if model.alerts != nil {
                if let next = presentation.next { NextAlert(alert: next) }
                // Simple shows the notable and major events, with no filters to learn.
                if !simple { filters }
                if presentation.months.isEmpty, !simple || presentation.next == nil {
                    Placeholder(symbol: "moon.stars", title: "A quiet stretch",
                                message: simple ? "Nothing notable in the next twelve months." : "No events match these filters in the next twelve months.")
                    if !simple {
                        Button("Show everything") {
                            withAnimation(reduceMotion ? nil : .snappy) { majorOnly = false; kind = nil }
                        }
                            .buttonStyle(.bordered).frame(maxWidth: .infinity)
                    }
                }
                ForEach(presentation.months, id: \.0) { month, items in
                    VStack(alignment: .leading, spacing: 10) {
                        Eyebrow(month)
                        ForEach(items) { AlertRow(alert: $0) }
                    }
                }
                ShareLink(item: ICSFile(name: "Sky alerts", events: presentation.events), preview: SharePreview("Sky alerts calendar")) {
                    Label("Add to Calendar", systemImage: "calendar.badge.plus")
                }
                .buttonStyle(.bordered)
            } else {
                Placeholder(symbol: "sparkles", title: "Scanning the year ahead…")
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { NotifyToggle() }
        }
        .onChange(of: model.alerts?.alerts, initial: true) { _, _ in updatePresentation() }
        .onChange(of: model.today) { _, _ in updatePresentation() }
        .onChange(of: model.clockRevision) { _, _ in updatePresentation() }
        .onChange(of: filter) { _, _ in updatePresentation() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { updatePresentation() }
        }
    }

    /// One row: how much to show, and the kinds folded into a menu (FB-08 C4).
    private var filters: some View {
        HStack(spacing: 10) {
            Picker("Show", selection: $majorOnly) {
                Text("Notable and major").tag(true)
                Text("Everything").tag(false)
            }
            .pickerStyle(.segmented)
            Menu {
                Picker("Kind", selection: Binding(get: { kind }, set: { value in
                    withAnimation(reduceMotion ? nil : .snappy) { kind = value }
                })) {
                    ForEach(Self.kinds, id: \.1) { value, label in Text(label).tag(value) }
                }
            } label: {
                Image(systemName: kind == nil ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                    .font(.title2)
                    .foregroundStyle(Theme.matchaDark)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel("Kind")
            .accessibilityValue(Self.kinds.first { $0.0 == kind }?.1 ?? "All")
        }
    }

    /// The filters in force: Simple always shows the notable and major events of every kind.
    private var filter: AlertFilter { simple ? AlertFilter(majorOnly: true, kind: nil) : AlertFilter(majorOnly: majorOnly, kind: kind) }

    private func updatePresentation() {
        presentation = AlertPresentation(model.alerts?.alerts ?? [], filter: filter, today: model.today, now: AppClock.now)
    }
}

private struct AlertFilter: Equatable {
    var majorOnly: Bool
    var kind: String?
}

/// The sections and export follow new events, filters, today and foreground refreshes.
private struct AlertPresentation {
    var next: SkyAlert?
    var months: [(String, [SkyAlert])] = []
    var events: [ICSFile.Event] = []

    init(_ alerts: [SkyAlert] = [], filter: AlertFilter = .init(majorOnly: true), today: String = "", now: Date = AppClock.now) {
        for alert in alerts where alert.moment > now || alert.date == today {
            if alert.intensity >= 2 {
                events.append(.init(id: alert.id, day: alert.date, title: alert.title,
                                    detail: alert.detail, major: alert.intensity >= 3))
                // The featured alert is shown above the list, not again as its first row.
                if next == nil { next = alert; continue }
            }
            guard (!filter.majorOnly || alert.intensity >= 2),
                  filter.kind == nil || alert.kind == filter.kind else { continue }
            let month = Date.fromDayKey(alert.date)?.formatted(.dateTime.month(.wide).year()) ?? String(alert.date.prefix(7))
            if months.last?.0 == month {
                months[months.count - 1].1.append(alert)
            } else {
                months.append((month, [alert]))
            }
        }
    }
}

private struct NextAlert: View {
    let alert: SkyAlert
    @Environment(AppModel.self) private var model

    var body: some View {
        let day = Date.fromDayKey(alert.date) ?? alert.moment
        let days = Int(((NaiveDateTime.fromISODate(alert.date)?.micros ?? 0)
                       - (NaiveDateTime.fromISODate(model.today)?.micros ?? 0)) / 86_400_000_000)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Eyebrow("Next up", color: Theme.nightInk.opacity(0.7))
                Spacer()
                // Its reminder lives here, since the list below no longer repeats it.
                ReminderButton(alert: alert, offColor: Theme.nightInk.opacity(0.6))
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(days <= 0 ? "Today" : "\(days)")
                    .font(.system(size: 56, weight: .semibold, design: .serif))
                if days > 0 { Text(days == 1 ? "day" : "days").font(.serif(.title2)) }
            }
            .foregroundStyle(Theme.gold)
            Text(alert.title).font(.serif(.title2, weight: .semibold)).foregroundStyle(Theme.nightInk)
            Text(alert.detail).font(.subheadline).foregroundStyle(Theme.nightInk.opacity(0.8))
            Text(day, format: .dateTime.weekday(.wide).day().month(.wide)).font(.caption)
                .foregroundStyle(Theme.nightInk.opacity(0.6))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background {
            ZStack {
                Theme.night
                RadialGradient(colors: [Theme.planet(alert.planet).opacity(0.45), .clear], center: .topTrailing,
                               startRadius: 10, endRadius: 260)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

private struct AlertRow: View {
    let alert: SkyAlert
    @Environment(AppModel.self) private var model
    @State private var expanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        BadgeRow {
            DateBadge(date: Date.fromDayKey(alert.date) ?? alert.moment)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    PlanetGlyph(planet: alert.planet, size: 20)
                    Text(alert.title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                }
                Text(alert.detail).font(.footnote).foregroundStyle(Theme.muted).lineLimit(expanded ? nil : 2)
                if expanded, let passes = alert.passes, passes.count > 1 {
                    Text("Exact on \(passes.joined(separator: ", "))").font(.caption).foregroundStyle(Theme.faint)
                }
                HStack(spacing: 10) {
                    ToneBadge(tone: alert.tone)
                    IntensityDots(level: alert.intensity)
                }
            }
            Spacer(minLength: 0)
            ReminderButton(alert: alert)
        }
        .padding(14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(reduceMotion ? nil : .snappy) { expanded.toggle() } }
    }
}

/// Remind me about one alert, or cancel it.
private struct ReminderButton: View {
    let alert: SkyAlert
    var offColor = Theme.faint
    @Environment(AppModel.self) private var model

    var body: some View {
        let reminded = model.prefs.remindedAlertIDs.contains(alert.reminderKey)
        Button {
            Task { await toggle(reminded) }
        } label: {
            Image(systemName: reminded ? "bell.fill" : "bell")
                .foregroundStyle(reminded ? Theme.gold : offColor)
                .frame(width: 36, height: 36)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(reminded ? "Cancel reminder" : "Remind me")
        .sensoryFeedback(.success, trigger: reminded)
    }

    private func toggle(_ reminded: Bool) async {
        if !reminded { _ = await Notifications.shared.requestAuthorization() }
        var prefs = model.prefs
        if reminded { prefs.remindedAlertIDs.remove(alert.reminderKey) } else { prefs.remindedAlertIDs.insert(alert.reminderKey) }
        model.prefs = prefs
        if let alerts = model.alerts {
            await Notifications.shared.sync(alerts: alerts, prefs: prefs, person: model.active?.name ?? "")
        }
    }
}

private struct NotifyToggle: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let on = model.prefs.notifyMajorAlerts
        Button {
            Task {
                if !on { _ = await Notifications.shared.requestAuthorization() }
                model.prefs.notifyMajorAlerts = !on
                await model.refreshTiming()
            }
        } label: {
            Label(on ? "Major alerts on" : "Notify me", systemImage: on ? "bell.badge.fill" : "bell.badge")
        }
        .help("Notifications for major sky events")
    }
}
