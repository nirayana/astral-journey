import AstralEngine
import SwiftUI

/// Today's one-tap mood check-in, shared by Today and Journal.
struct MoodCheckIn: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var title = "How's today?"

    var body: some View {
        let today = model.civilToday
        let logged = model.entry(on: today)
        let viewingSomeoneElse = model.active?.id != model.owner?.id
        Card {
            CardHeader(title: viewingSomeoneElse ? "How's your day?" : title,
                       kicker: viewingSomeoneElse ? "Your journal" : (logged == nil ? "Journal" : "Logged"))
            MoodRow(selected: logged?.mood) { mood in
                var entry = logged ?? JournalEntry(date: today, mood: mood)
                entry.mood = mood
                entry.source = .app
                withAnimation(reduceMotion ? nil : .snappy) { model.log(entry) }
            }
            if let logged, logged.source == .health {
                Label("From Apple Health", systemImage: "heart.fill").font(.caption).foregroundStyle(Theme.danger)
            }
        }
    }
}

struct MoodRow: View {
    let selected: Mood?
    let onPick: (Mood) -> Void
    @Environment(\.dynamicTypeSize) private var type
    @ScaledMetric(relativeTo: .title3) private var moodSize = 46

    var body: some View {
        // Five across breaks the labels mid-word at the largest text sizes; wrap them instead.
        Group {
            if type.isAccessibilitySize {
                FlowLayout(spacing: 12) { moods(wrapping: true) }
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { moods(wrapping: false) }
                    FlowLayout(spacing: 12) { moods(wrapping: true) }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selected)
    }

    private func moods(wrapping: Bool) -> some View {
            ForEach(Mood.allCases) { mood in
                let isOn = selected == mood
                Button { onPick(mood) } label: {
                    VStack(spacing: 6) {
                        Image(systemName: mood.symbol).font(.title3)
                            .foregroundStyle(isOn ? mood.onColor : mood.color)
                            .frame(width: moodSize, height: moodSize)
                            .background(isOn ? mood.color : mood.color.opacity(0.16), in: Circle())
                            .scaleEffect(isOn ? 1.08 : 1)
                        Text(mood.label).font(.caption2.weight(isOn ? .semibold : .regular))
                            .foregroundStyle(isOn ? Theme.ink : Theme.muted)
                    }
                    .frame(maxWidth: wrapping ? nil : .infinity)
                    .fixedSize(horizontal: wrapping, vertical: false)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(mood.label)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
    }
}

struct JournalView: View {
    let chart: Kundli
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var size
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var dayControlSize = 44
    @Environment(\.isSimple) private var simple
    @State private var dayKey = AppClock.now.dayKey
    @State private var daySky: CalendarDay?
    @State private var insight: MoodInsight?
    @State private var syncing = false
    @State private var syncNote: String?

    private var day: Date { Date.fromDayKey(dayKey) ?? AppClock.now }

    private struct SkyRequest: Hashable {
        let date: String
        let owner: Profile?
        let place: SavedPlace?
        let clockRevision: Int
    }

    private struct InsightRequest: Hashable {
        let entries: [JournalEntry]
        let sky: SkyRequest
    }

    /// What the entries show so far. Observational only: every figure carries its day count, and
    /// no comparison is drawn from fewer than `enough` days in a group.
    struct MoodInsight {
        static let enough = 5
        var entries: Int
        var good: [Double]
        var hard: [Double]
        var bestTara: (name: String, days: Int)?
    }

    var body: some View {
        ScrollViewReader { scroll in
            Screen(title: "Journal") {
                if let owner = model.owner, model.active?.id != owner.id {
                    Label("This is \(owner.relation == .me ? "your" : "\(owner.name)'s") journal. Moods are always logged here, whoever's chart you're viewing.",
                          systemImage: "person.crop.circle")
                        .font(.footnote).foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                editor.id("journal-editor")
                MoodGrid(entries: model.journal(), selected: day) { picked in
                    dayKey = picked.dayKey
                    if size != .regular || type.isAccessibilitySize {
                        withAnimation(reduceMotion ? nil : .snappy) {
                            scroll.scrollTo("journal-editor", anchor: .top)
                        }
                    }
                }
            } secondary: {
                daySkyCard
                insightCard
                healthCard
            }
        }
        .task(id: InsightRequest(entries: model.journal(),
                                 sky: SkyRequest(date: model.civilToday, owner: model.owner, place: model.here,
                                                 clockRevision: model.clockRevision))) { await computeInsight() }
        .onChange(of: model.civilToday) { old, today in
            if dayKey == old { dayKey = today }
        }
        .task(id: SkyRequest(date: dayKey, owner: model.owner, place: model.here, clockRevision: model.clockRevision)) {
            await computeDaySky()
        }
    }

    // MARK: Editor

    private var editor: some View {
        let key = dayKey
        let entry = model.entry(on: key)
        let today = dayKey == model.civilToday
        return Card {
            Group {
                if type.isAccessibilitySize {
                    VStack(spacing: 8) {
                        dayHeading
                        HStack {
                            previousDay
                            Spacer()
                            nextDay
                        }
                    }
                } else {
                    HStack {
                        previousDay
                        Spacer()
                        dayHeading
                        Spacer()
                        nextDay
                    }
                }
            }
            .buttonStyle(.borderless)

            if model.journal().isEmpty {
                Text("How did \(today ? "today" : "this day") feel? Choose a mood to start your journal.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            }
            MoodRow(selected: entry?.mood) { mood in
                var e = entry ?? JournalEntry(date: key, mood: mood)
                e.mood = mood
                e.source = .app
                model.log(e)
            }

            if let entry {
                VStack(alignment: .leading, spacing: 10) {
                    // Energy: three pills in the chips' style; tap the chosen one again to clear it.
                    Group {
                        if type.isAccessibilitySize {
                            FlowLayout(spacing: 8) { energyPills(entry) }
                        } else {
                            HStack(spacing: 8) { energyPills(entry) }
                        }
                    }
                    .sensoryFeedback(.selection, trigger: entry.energy)

                    FlowLayout(spacing: 6) {
                        ForEach(JournalEntry.tags, id: \.self) { tag in
                            let on = entry.tags.contains(tag)
                            Button {
                                var e = entry
                                if on { e.tags.removeAll { $0 == tag } } else { e.tags.append(tag) }
                                model.log(e, writeToHealth: false)
                            } label: { Chip(text: tag, selected: on) }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }

                    TextField("A line about the day", text: Binding(
                        get: { entry.note },
                        set: { var e = entry; e.note = $0; model.log(e, writeToHealth: false) }), axis: .vertical)
                        .lineLimit(2...5)
                        .padding(10)
                        .background(Theme.sunken, in: RoundedRectangle(cornerRadius: 12))

                    HStack {
                        if entry.source == .health {
                            Label("From Apple Health", systemImage: "heart.fill").font(.caption).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        // Clearing a day sits behind a menu: two deliberate taps, never a stray red word.
                        Menu {
                            Button("Clear this day", systemImage: "trash", role: .destructive) { model.deleteEntry(key) }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Theme.muted)
                                .frame(width: 36, height: 36)
                                .background(Theme.secondary, in: Circle())
                        }
                        .accessibilityLabel("More options for this day")
                    }
                }
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(reduceMotion ? nil : .snappy, value: entry == nil)
    }

    private var dayHeading: some View {
        VStack(spacing: 2) {
            Text(day, format: .dateTime.weekday(.wide).day().month(.wide))
                .font(.serif(.headline, weight: .semibold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if dayKey == model.civilToday { Eyebrow("Today") }
        }
        .frame(maxWidth: .infinity)
    }

    private var previousDay: some View {
        Button { shift(-1) } label: {
            Image(systemName: "chevron.left")
                .frame(minWidth: dayControlSize, minHeight: dayControlSize)
        }
        .accessibilityLabel("Previous day")
    }

    private var nextDay: some View {
        Button { shift(1) } label: {
            Image(systemName: "chevron.right")
                .frame(minWidth: dayControlSize, minHeight: dayControlSize)
        }
        .accessibilityLabel("Next day")
        .disabled(dayKey >= model.civilToday)
    }

    private func energyPills(_ entry: JournalEntry) -> some View {
        ForEach(0..<3) { i in
            let on = entry.energy == i
            Button {
                var e = entry
                e.energy = on ? nil : i
                model.log(e, writeToHealth: false)
            } label: {
                Label(JournalEntry.energyLabels[i], systemImage: ["battery.25percent", "battery.50percent", "battery.100percent"][i])
                    .font(.subheadline.weight(on ? .semibold : .regular))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: type.isAccessibilitySize ? nil : .infinity)
                    .padding(.horizontal, type.isAccessibilitySize ? 12 : 0)
                    .padding(.vertical, 9)
                    .foregroundStyle(on ? Theme.onAccent : Theme.ink)
                    .background(on ? Theme.matcha : Theme.secondary, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(JournalEntry.energyLabels[i]) energy")
            .accessibilityAddTraits(on ? .isSelected : [])
        }
    }

    private func shift(_ days: Int) {
        guard let next = Calendar.current.date(byAdding: .day, value: days, to: day), next.dayKey <= model.civilToday else { return }
        withAnimation(reduceMotion ? nil : .snappy) { dayKey = next.dayKey }
    }

    // MARK: Chosen day's sky

    private var daySkyCard: some View {
        Card {
            CardHeader(title: "This day's sky")
            Text(day, format: .dateTime.weekday(.wide).day().month(.wide).year())
                .font(.subheadline).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            if let sky = daySky, sky.date == day.dayKey {
                Label("\(Theme.levelNames[sky.level]) day", systemImage: Theme.levelSymbols[sky.level])
                    .font(.serif(.title2, weight: .semibold))
                    .foregroundStyle(Theme.levelInk[sky.level])
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .background(Theme.levelColors[sky.level], in: RoundedRectangle(cornerRadius: 12))
                let tara = DailyTables.taras[sky.tara - 1]
                if simple {
                    // Simple: what the level means; the four facts behind it are in Detailed.
                    Text(Theme.levelNotes[sky.level]).font(.subheadline).foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    skyRow("Tara Bala", value: "\(tara.name), the star of \(tara.english.lowercased().hasSuffix("friend") ? "a " : "")\(tara.english.lowercased())")
                    skyRow("Chandra Bala", value: "\(sky.chandraGood ? "Favourable" : "Not favourable") · Moon \(ordinal(sky.chandraHouse)) from yours")
                    skyRow("Moon nakshatra at sunrise", value: sky.nakshatra)
                    skyRow("Moon sign at sunrise", value: sky.moonSign)
                }
                if let place = model.here {
                    Label(place.name, systemImage: "location")
                        .font(.caption).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                ProgressView("Reading this day's sky")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func skyRow(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption).foregroundStyle(Theme.muted)
            Text(value).font(.subheadline.weight(.medium))
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func computeDaySky() async {
        let key = dayKey
        daySky = nil
        guard let owner = model.owner, let ownerChart = await model.kundli(for: owner.id),
              !Task.isCancelled else { return }
        let here = await model.timingPlace()?.here(on: key)
        guard !Task.isCancelled else { return }
        let sky = await Task.detached(priority: .userInitiated) {
            AstralEngine.daily(for: ownerChart, here: here, days: 1, start: key,
                               nowUTC: AppClock.utcNow).calendar.first
        }.value
        guard !Task.isCancelled, dayKey == key else { return }
        daySky = sky
    }

    // MARK: Insight

    @ViewBuilder private var insightCard: some View {
        let count = model.journal().count
        Card {
            CardHeader(title: "Mood and sky", kicker: "Insight")
            if count < 10 {
                Text("After ten days, this sets your moods beside the sky's, and says plainly when there's no pattern.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Meter(value: Double(count) / 10, color: Theme.gold)
                Text("\(count) of 10 days").font(.caption).foregroundStyle(Theme.faint)
            } else if let insight {
                Group {
                    if type.isAccessibilitySize {
                        VStack(spacing: 12) {
                            stat(insight.good, "on good days")
                            stat(insight.hard, "on harder days")
                        }
                    } else {
                        HStack(spacing: 12) {
                            stat(insight.good, "on good days")
                            stat(insight.hard, "on harder days")
                        }
                    }
                }
                let enough = MoodInsight.enough
                if insight.good.count < enough || insight.hard.count < enough {
                    Text("Too early to tell. A comparison needs \(enough) days of each.")
                        .font(.subheadline)
                } else if let good = mean(insight.good), let hard = mean(insight.hard) {
                    Text(good - hard >= 0.3 ? "So far, your mood runs higher on good days."
                         : hard - good >= 0.3 ? "So far, your mood runs higher on harder days."
                         : "So far, your mood looks much the same either way.")
                        .font(.subheadline)
                }
                if let tara = insight.bestTara {
                    Text(simple ? Self.plainBest(tara.name, days: tara.days)
                         : "So far, your highest average is under **\(tara.name)** Tara, over \(tara.days) days.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                }
                Text("\(insight.entries) entries · mood 1 to 5")
                    .font(.caption).foregroundStyle(Theme.faint)
            } else {
                ProgressView()
            }
        }
    }

    /// The best Tara in everyday words: how tradition reads those days, not their name.
    private static func plainBest(_ name: String, days: Int) -> LocalizedStringKey {
        switch DailyTables.taras.first(where: { $0.name == name })?.quality {
        case "good": "So far, your highest average falls on days tradition reads as **supportive**, over \(days) days."
        case "bad": "So far, your highest average falls on days tradition reads as **harder**, over \(days) days."
        default: "So far, your highest average falls on your **birth-star days**, over \(days) days."
        }
    }

    private func mean(_ xs: [Double]) -> Double? { xs.isEmpty ? nil : xs.reduce(0, +) / Double(xs.count) }

    private func stat(_ values: [Double], _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(mean(values).map { String(format: "%.1f", $0) } ?? "–").font(.serif(.largeTitle, weight: .semibold))
            Text("\(label) · \(values.count) \(values.count == 1 ? "day" : "days")").font(.caption).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Theme.sunken, in: RoundedRectangle(cornerRadius: 14))
    }

    private func computeInsight() async {
        let entries = model.journal()
        guard entries.count >= 10, let first = entries.first?.date,
              let start = NaiveDateTime.fromISODate(first),
              let today = NaiveDateTime.fromISODate(model.civilToday) else { insight = nil; return }
        let days = Int((today.micros - start.micros) / 86_400_000_000) + 1
        // Moods are the owner's, so they're compared with the owner's sky, not the chart on screen.
        guard let owner = model.owner, let ownerChart = await model.kundli(for: owner.id) else { insight = nil; return }
        guard !Task.isCancelled else { return }
        let here = await model.timingPlace()?.here(on: first)
        guard !Task.isCancelled else { return }
        let calendar = await Task.detached {
            AstralEngine.daily(for: ownerChart, here: here, days: min(days, 730), start: first,
                               nowUTC: AppClock.utcNow).calendar
        }.value
        guard !Task.isCancelled else { return }
        let byDate = Dictionary(uniqueKeysWithValues: calendar.map { ($0.date, $0) })
        var good: [Double] = [], hard: [Double] = []
        var byTara: [Int: [Double]] = [:]
        for e in entries {
            guard let d = byDate[e.date] else { continue }
            let v = Double(e.mood.rawValue)
            if d.level >= 2 { good.append(v) } else { hard.append(v) }
            byTara[d.tara, default: []].append(v)
        }
        let compared = byTara.filter { $0.value.count >= MoodInsight.enough }
        let best = compared.count < 2 ? nil : compared.max { mean($0.value)! < mean($1.value)! }
        insight = MoodInsight(entries: entries.count, good: good, hard: hard,
                              bestTara: best.map { (DailyTables.taras[$0.key - 1].name, $0.value.count) })
    }

    // MARK: Health

    private var connected: Bool { model.prefs.healthSync && HealthSync.shared.canSave }

    private var healthCard: some View {
        Card {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "heart.text.square.fill").font(.largeTitle).foregroundStyle(Theme.danger)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Apple Health").font(.headline)
                    // Health's own answer, not our preference: after "Don't Allow" nothing syncs.
                    Text(connected
                         ? "Moods sync to Apple Health."
                         : "Bring in moods from Health and Apple Watch.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                }
            }
            if model.owner?.relation != .me {
                Text("Apple Health connects to the profile marked \u{201C}Me\u{201D}. Edit a profile in People to set it.")
                    .font(.caption).foregroundStyle(Theme.faint)
            } else {
                Button {
                    Task {
                        syncing = true
                        if !connected {
                            guard await HealthSync.shared.requestAuthorization() else {
                                syncNote = "Health isn't available here."
                                syncing = false
                                return
                            }
                            model.prefs.healthSync = true
                        }
                        let n = await model.importFromHealth()
                        syncNote = n > 0 ? "Imported \(n) \(n == 1 ? "day" : "days")."
                            : HealthSync.shared.canSave ? "Up to date."
                            : "The journal works without Apple Health. You can allow it later in the Health app."
                        syncing = false
                    }
                } label: {
                    if syncing { ProgressView() } else {
                        Label(connected ? "Sync now" : "Connect Apple Health", systemImage: "arrow.triangle.2.circlepath")
                    }
                }
                .buttonStyle(.bordered)
                if let syncNote { Text(syncNote).font(.caption).foregroundStyle(Theme.muted) }
            }
        }
    }
}

/// Twelve weeks of moods, one square a day.
struct MoodGrid: View {
    let entries: [JournalEntry]
    let selected: Date
    let onPick: (Date) -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var type
    @ScaledMetric(relativeTo: .caption2) private var legendSize = 14

    var body: some View {
        let byDate = Dictionary(entries.map { ($0.date, $0) }, uniquingKeysWith: { $1 })
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date.fromDayKey(model.civilToday) ?? AppClock.now)
        // Start on the Monday 11 weeks before this week's Monday
        let weekday = (cal.component(.weekday, from: today) + 5) % 7
        let start = cal.date(byAdding: .day, value: -(weekday + 77), to: today)!
        Card {
            if type.isAccessibilitySize {
                CardHeader(title: "Twelve weeks")
                Eyebrow("\(entries.count) entries", color: Theme.faint)
            } else {
                CardHeader(title: "Twelve weeks", kicker: "\(entries.count) entries")
            }
            if entries.isEmpty {
                Text("Each day you log fills a square.").font(.caption).foregroundStyle(Theme.muted)
            }
            Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                ForEach(0..<7, id: \.self) { row in
                    GridRow {
                        Text(["M", "T", "W", "T", "F", "S", "S"][row]).font(.caption2).foregroundStyle(Theme.faint)
                            // Capped: at the largest sizes the letters ran under the squares.
                            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                            .fixedSize()
                            .accessibilityHidden(true)
                        ForEach(0..<12, id: \.self) { col in
                            let d = cal.date(byAdding: .day, value: col * 7 + row, to: start)!
                            let entry = byDate[d.dayKey]
                            let chosen = cal.isDate(d, inSameDayAs: selected)
                            let isToday = cal.isDate(d, inSameDayAs: today)
                            Button { onPick(d) } label: {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(entry.map { $0.mood.color }
                                          ?? (chosen ? Theme.matchaPale : Theme.secondary.opacity(d > today ? 0 : 1)))
                                    .aspectRatio(1, contentMode: .fit)
                                    .overlay {
                                        // Each mood's own symbol, so the grid doesn't rest on colour alone.
                                        if let entry {
                                            GeometryReader { g in
                                                Image(systemName: entry.mood.symbol)
                                                    .font(.system(size: g.size.width * 0.5, weight: .semibold))
                                                    .foregroundStyle(entry.mood.onColor.opacity(0.85))
                                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                            }
                                            .accessibilityHidden(true)
                                        } else if isToday {
                                            // Today, unlogged: a small dot rather than a second outline.
                                            Circle().fill(Theme.ink).frame(width: 5, height: 5)
                                        }
                                    }
                                    // Selection: the cell lifts inside a ring with a gap, the way a
                                    // chosen swatch looks, so it reads as chosen and never as a stray box.
                                    .overlay {
                                        if chosen {
                                            RoundedRectangle(cornerRadius: 6)
                                                .strokeBorder(Theme.card, lineWidth: 2)
                                                .padding(-2)
                                            RoundedRectangle(cornerRadius: 7)
                                                .strokeBorder(Theme.ink, lineWidth: 2)
                                                .padding(-4)
                                        }
                                    }
                                    .zIndex(chosen ? 1 : 0)
                                    .contentShape(RoundedRectangle(cornerRadius: 4))
                            }
                            .buttonStyle(.plain)
                            .disabled(d > today)
                            .accessibilityLabel("\(isToday ? "Today, " : "")\(d.formatted(.dateTime.weekday(.wide).day().month(.wide).year())), \(d > today ? "Future day" : entry?.mood.label ?? "Not logged")")
                            .accessibilityHint(d > today ? "" : "Opens this day in the editor")
                            .accessibilityAddTraits(chosen ? .isSelected : [])
                        }
                    }
                }
            }
            Group {
                if type.isAccessibilitySize {
                    FlowLayout(spacing: 10) { legend }
                } else {
                    HStack(spacing: 10) { legend }
                }
            }
            // No second day chooser here: the entry card's arrows already choose a day at a full
            // touch size, and the squares stay a quick way to jump.
        }
    }


    private func weekDays(_ week: Date, today: Date, entries: [String: JournalEntry]) -> some View {
        let cal = Calendar.current
        return ForEach(0..<7, id: \.self) { offset in
            let date = cal.date(byAdding: .day, value: offset, to: week)!
            let entry = entries[date.dayKey]
            let chosen = cal.isDate(date, inSameDayAs: selected)
            Button { onPick(date) } label: {
                VStack(spacing: 4) {
                    Text(date, format: .dateTime.weekday(.abbreviated).day())
                        .font(.subheadline.weight(.semibold))
                    Text(date > today ? "Future day" : entry?.mood.label ?? "Not logged")
                        .font(.caption)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(minWidth: 44, maxWidth: type.isAccessibilitySize ? .infinity : nil, minHeight: 44)
                .padding(10)
                .foregroundStyle(chosen ? Theme.onAccent : Theme.ink)
                .background(chosen ? Theme.matcha : Theme.secondary, in: RoundedRectangle(cornerRadius: 12))
                .contentShape(RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .disabled(date > today)
            .accessibilityLabel("\(date.formatted(.dateTime.weekday(.wide).day().month(.wide).year())), \(date > today ? "Future day" : entry?.mood.label ?? "Not logged")")
            .accessibilityHint(date > today ? "" : "Opens this day in the editor")
            .accessibilityAddTraits(chosen ? .isSelected : [])
        }
    }

    private var legend: some View {
        ForEach(Mood.allCases) { mood in
            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 3).fill(mood.color).frame(width: legendSize, height: legendSize)
                    .overlay {
                        Image(systemName: mood.symbol).font(.system(size: legendSize * 0.5, weight: .semibold))
                            .foregroundStyle(mood.onColor.opacity(0.85))
                    }
                    .accessibilityHidden(true)
                Text(mood.label).font(.caption2).foregroundStyle(Theme.muted)
            }
        }
    }
}
