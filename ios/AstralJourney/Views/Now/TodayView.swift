import AstralEngine
import SwiftUI
import TipKit

struct TodayView: View {
    let chart: Kundli
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var clock = TodayClock()
    @State private var choosingPlace = false


    var body: some View {
        // Where two columns fit: the verdict and the hours on the left; the day's windows, the mood
        // check-in, what's coming and the month on the right. One column on a phone or a narrow pane.
        Screen(title: "Today", about: "The day's quality comes from Tara Bala and Chandra Bala at sunrise. A day runs from sunrise to sunrise. The Moon's position and planetary hour show the sky now.") {
            if let daily = model.daily {
                HeroSlot(today: daily.today, place: model.dailyPlace, side: .primary)
            } else {
                Placeholder(symbol: "sun.horizon", title: "Reading today's sky…")
            }
        } secondary: {
            if let daily = model.daily {
                // On the open Duo the hours face the verdict across the fold.
                HeroSlot(today: daily.today, place: model.dailyPlace, side: .secondary)
                DayTimeline(today: daily.today, place: model.dailyPlace)
                // Side by side on iPad, as in 3.3; one above the other in a half pane or on a phone.
                SideBySide(minWidth: 620) {
                    MoodCheckIn().frame(maxWidth: .infinity)
                    ComingUp(chart: chart).frame(maxWidth: .infinity)
                }
                WeekAhead(days: Array(daily.calendar.prefix(30)), nextGolden: daily.calendar.dropFirst().first { $0.level == 3 })
                placeRow
            }
        }
        .environment(clock)
        .toolbar {
            if let today = model.daily?.today {
                ToolbarItem(placement: .topBarTrailing) { DayCardShareButton(today: today, place: model.dailyPlace) }
            }
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            await clock.run()
        }
        .task(id: scenePhase == .active ? model.daily?.today.nakshatraChange?.at : nil) {
            guard scenePhase == .active, let today = model.daily?.today,
                  let change = today.nakshatraChange, today.now < change.at else { return }
            let delay = max(0, date(ms: change.at).timeIntervalSince(AppClock.now)) + 1
            guard (try? await Task.sleep(for: .seconds(delay))) != nil,
                  scenePhase == .active, model.daily?.today.nakshatraChange?.at == change.at else { return }
            await model.refreshTiming()
            // A refresh already in progress may have sampled the Moon before the change.
            if let snapshot = model.daily?.today, snapshot.now < change.at,
               snapshot.nakshatraChange?.at == change.at {
                guard (try? await Task.sleep(for: .seconds(1))) != nil,
                      scenePhase == .active, model.daily?.today.nakshatraChange?.at == change.at else { return }
                await model.refreshTiming()
            }
        }
        // Ask for location once the first run is over, not over the reveal.
        .task(id: model.showOnboarding) {
            guard !model.showOnboarding else { return }
            await model.locate(ask: true)
        }
        .sheet(isPresented: $choosingPlace) { HereSheet() }
    }

    /// Where the times are for. With no place from the device or chosen by hand, it says so and
    /// offers to choose one.
    private var placeRow: some View {
        let place = model.dailyPlace ?? "the birthplace"
        let located = !model.followsDevice || model.prefs.lastLocated != nil
        return Button { choosingPlace = true } label: {
            if located {
                Label("Times for \(place)", systemImage: "location")
                    .font(.caption).foregroundStyle(Theme.faint)
            } else {
                Label {
                    Text("Times for \(place). ") + Text("Choose a place").bold().foregroundColor(Theme.matchaDark)
                        + Text(" to calculate today's local times.")
                } icon: { Image(systemName: "location.slash") }
                    .font(.caption).foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(.plain)
    }
}

nonisolated func ordinal(_ n: Int) -> String {
    let key = n < 20 ? n : n % 10
    return "\(n)" + ([1: "st", 2: "nd", 3: "rd"][key] ?? "th")
}

/// Unix milliseconds to a Date.
func date(ms: Int) -> Date { Date(timeIntervalSince1970: Double(ms) / 1000) }

/// The next seven sunrises at a glance. In Detailed it opens the Calendar tab, which has the
/// reasons, the legend and the dashas. Simple has no Calendar tab (FB-05): the card opens in
/// place to the next month, each golden day said in plain words.
private struct WeekAhead: View {
    /// The next month of sunrises, today first.
    let days: [CalendarDay]
    let nextGolden: CalendarDay?
    @Environment(AppModel.self) private var model
    @Environment(\.isSimple) private var simple
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false
    @State private var sheetDay: CalendarDay?

    var body: some View {
        if simple {
            Card {
                HStack(alignment: .firstTextBaseline) {
                    Text(expanded ? "The next month" : "This week").font(.serif(.title3, weight: .semibold)).foregroundStyle(Theme.ink)
                    Spacer()
                    Button {
                        withAnimation(reduceMotion ? nil : .snappy) { expanded.toggle() }
                    } label: {
                        HStack(spacing: 4) {
                            Text(expanded ? "This week" : "Next month")
                            Image(systemName: expanded ? "chevron.up" : "chevron.down").font(.caption.weight(.semibold))
                        }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.matchaDark)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(expanded ? "Show this week" : "Show the next month")
                }
                if expanded {
                    LevelLegend()
                    DayGrid(days: days, selectedDate: nil, marksMonths: true) { sheetDay = $0 }
                    let golden = days.filter { $0.level == 3 }
                    if golden.isEmpty {
                        Text("No golden days this month. The shading still marks every supportive day.")
                            .font(.caption).foregroundStyle(Theme.muted)
                    }
                    ForEach(golden) { g in
                        Button { sheetDay = g } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                if let date = Date.fromDayKey(g.date) {
                                    Text(date, format: .dateTime.weekday(.wide).day().month(.wide))
                                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                                }
                                Text(goldenWords(g)).font(.caption).foregroundStyle(Theme.muted)
                            }
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } else {
                    week
                    Text("Days run from sunrise to sunrise.").font(.caption).foregroundStyle(Theme.muted)
                    golden
                }
            }
            .sheet(item: $sheetDay) { day in
                ScrollView { DayDetail(day: day) }
                    .presentationDetents([.medium, .large])
                    .environment(\.isSimple, true)
            }
        } else {
            Button { model.root = .goodDays } label: {
                Card {
                    HStack(alignment: .firstTextBaseline) {
                        Text("This week").font(.serif(.title3, weight: .semibold)).foregroundStyle(Theme.ink)
                        Spacer()
                        HStack(spacing: 4) {
                            Text("Calendar")
                            Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                        }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.matchaDark)
                    }
                    week
                    golden
                }
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the calendar")
        }
    }

    private var week: some View {
        HStack(spacing: 6) {
            ForEach(Array(days.prefix(7).enumerated()), id: \.element.id) { i, d in
                VStack(spacing: 5) {
                    Text(["S", "M", "T", "W", "T", "F", "S"][d.weekday]).font(.caption2).foregroundStyle(Theme.muted)
                    Text(String(Int(d.date.suffix(2)) ?? 0)).font(.subheadline.weight(i == 0 ? .bold : .regular))
                        .foregroundStyle(Theme.ink)
                    Capsule().fill(Theme.levelColors[d.level]).frame(height: 6).padding(.horizontal, 4)
                    Image(systemName: Theme.levelSymbols[d.level]).font(.caption2).foregroundStyle(Theme.levelColors[d.level])
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Date.fromDayKey(d.date).map { $0.formatted(.dateTime.weekday(.wide).day().month(.wide)) } ?? d.date)
                .accessibilityValue(Theme.levelNames[d.level])
            }
        }
    }

    @ViewBuilder private var golden: some View {
        if let g = nextGolden, let date = Date.fromDayKey(g.date) {
            VStack(alignment: .leading, spacing: 2) {
                (Text("Next golden day · ") + Text(date, format: .dateTime.weekday(.wide).day().month(.abbreviated)).foregroundColor(Theme.ink))
                    .font(.caption).foregroundStyle(Theme.muted)
                Text(goldenWords(g)).font(.caption).foregroundStyle(Theme.faint)
            }
        }
    }
}

/// "In 2 weeks", counted from the app's clock (which a debug date can move), not the wall clock.
private func relative(_ date: Date) -> String {
    let f = RelativeDateTimeFormatter()
    f.dateTimeStyle = .named
    return f.localizedString(for: date, relativeTo: AppClock.now)
}

private struct ComingUp: View {
    let chart: Kundli
    @Environment(AppModel.self) private var model

    @Environment(\.isSimple) private var simple

    var body: some View {
        let upcoming = (model.alerts?.alerts ?? []).filter { $0.intensity >= 2 && $0.moment > AppClock.now }.prefix(3)
        // In Simple, with no Calendar tab, this is the way to the sky events, so it always shows.
        if !upcoming.isEmpty || simple {
            Card {
                CardHeader(title: "Coming up", kicker: "Sky alerts")
                if upcoming.isEmpty {
                    Text("Nothing major in your sky soon.").font(.subheadline).foregroundStyle(Theme.muted)
                }
                ForEach(Array(upcoming)) { a in
                    NavigationLink(value: Destination.alerts) {
                        BadgeRow {
                            DateBadge(date: Date.fromDayKey(a.date) ?? a.moment)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(a.title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                                    .multilineTextAlignment(.leading)
                                Text(relative(a.moment)).font(.caption).foregroundStyle(Theme.muted)
                            }
                            Spacer()
                            IntensityDots(level: a.intensity)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                if simple {
                    NavigationLink(value: Destination.alerts) {
                        HStack {
                            Text("All sky events").font(.subheadline.weight(.semibold))
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.matchaDark)
                }
            }
        }
    }
}

struct DateBadge: View {
    let date: Date
    @ScaledMetric(relativeTo: .title3) private var side = 46.0
    var body: some View {
        VStack(spacing: 0) {
            Text(date, format: .dateTime.month(.abbreviated)).font(.caption2.weight(.semibold)).textCase(.uppercase)
                .foregroundStyle(Theme.matchaDark)
            Text(date, format: .dateTime.day()).font(.serif(.title3, weight: .semibold)).foregroundStyle(Theme.ink)
        }
        .frame(minWidth: side, minHeight: side)
        .background(Theme.matchaPale.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct IntensityDots: View {
    let level: Int
    var body: some View {
        HStack(spacing: 3) {
            ForEach(1...3, id: \.self) { i in
                Circle().fill(i <= level ? Theme.gold : Theme.border).frame(width: 6, height: 6)
            }
        }
        .accessibilityLabel(["", "Gentle", "Notable", "Major"][level])
    }
}

/// The hero where it belongs: whole in one column; split across the Duo's two panes, the verdict
/// on the left and the hours on the right, each with its own card.
private struct HeroSlot: View {
    enum Side { case primary, secondary }
    let today: DayWindows
    let place: String?
    let side: Side
    private let split = false

    var body: some View {
        if split {
            if side == .primary {
                TodayHero(today: today, place: place, part: .verdict)
            } else {
                TodayHero(today: today, place: place, part: .hours)
                TipView(HoraTip(), arrowEdge: .top).tipBackground(Theme.card)
            }
        } else if side == .primary {
            TodayHero(today: today, place: place)
            TipView(HoraTip(), arrowEdge: .top).tipBackground(Theme.card)
        }
    }
}
