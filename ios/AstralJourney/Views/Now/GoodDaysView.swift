import AstralEngine
import SwiftUI
import TipKit

struct GoodDaysView: View {
    let chart: Kundli
    @Environment(AppModel.self) private var model
    @State private var selectedDate: String?
    @State private var lastToday: String?
    @State private var sheetDay: CalendarDay?
    @State private var monthToReveal: String?
    @State private var revealRequest = 0
    @State private var collections = CalendarCollections()
    @State private var events = CalendarEvents()
    @State private var visibleMonths: Set<String> = []
    @State private var selectionFeedback = 0
    @Environment(\.horizontalSizeClass) private var size
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isSimple) private var simple
    /// Every pratyantardasha, for the Detailed overlay (FB-05).
    @State private var chapters: [Dashas.Day] = []

    private func chapter(_ day: CalendarDay) -> Dashas.Day? { simple ? nil : Dashas.running(on: day.date, in: chapters) }

    var body: some View {
        ScrollViewReader { proxy in
            // One column at every width (FB-08): a chosen day opens in a sheet.
            standardCalendar
            .onChange(of: revealRequest) { _, _ in
                if let monthToReveal { proxy.scrollTo(monthToReveal, anchor: .top) }
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if collections.byDate[model.today] != nil,
                   !todayMonthVisible || chosenDay?.date != model.today {
                    Button("Today", systemImage: "calendar.badge.clock", action: chooseToday)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selectionFeedback)
        .task(id: chart.birthInput) { chapters = chart.dashas.days }
        .sheet(item: $sheetDay) { day in
            ScrollView { DayDetail(day: day, chapter: chapter(day)) }
                .presentationDetents([.medium, .large])
                .environment(\.isSimple, simple)
        }
        .onChange(of: model.daily?.calendar, initial: true) { oldDays, days in
            collections = CalendarCollections(days ?? [])
            if let day = sheetDay {
                let date = day.date == oldDays?.first?.date ? model.today : day.date
                sheetDay = collections.byDate[date]
            }
        }
        .onChange(of: model.daily?.today.date, initial: true) { _, date in
            guard date != nil else { return }
            let today = model.today
            if selectedDate == nil || selectedDate == lastToday { selectedDate = today }
            if let day = sheetDay, day.date == lastToday {
                sheetDay = model.daily?.calendar.first { $0.date == today }
            }
            lastToday = today
            refreshEvents()
        }
        .onChange(of: model.alerts?.alerts, initial: true) { _, alerts in
            events = CalendarEvents(alerts ?? [], now: AppClock.now)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refreshEvents() }
        }
        .onChange(of: model.clockRevision) { _, _ in refreshEvents() }
    }

    private var standardCalendar: some View {
        Screen(title: "Calendar", about: calendarAbout) {
            skyEvents
            if model.daily != nil {
                golden
                calendarMonths
                if model.yearReady { calendarExport }
            } else {
                Placeholder(symbol: "calendar", title: "Scoring the year's sunrises…")
            }
        }
    }

    private var calendarAbout: String {
        "Each sunrise, scored by Tara Bala (the Moon's star from yours) and Chandra Bala (its sign from your Moon), and the sky events that touch your chart. A day runs from sunrise to sunrise."
    }

    private var calendarMonths: some View {
        VStack(alignment: .leading, spacing: 18) {
            legend
            TipView(DateTip()).tipBackground(Theme.card)
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .top)], spacing: 16) {
                // Months appear as they are scored; the rest hold their place quietly.
                ForEach(model.calendarMonths, id: \.id) { month in
                    Group {
                        if collections.byDate[month.last] != nil, let days = collections.byMonth[month.id] {
                            MonthGrid(title: month.id, days: days, selectedDate: chosenDay?.date,
                                      chapters: simple ? [] : chapters, onSelect: choose)
                        } else {
                            UnscoredMonth(title: month.id)
                        }
                    }
                    .id(month.id)
                    .onScrollVisibilityChange(threshold: 0.01) { visible in
                        if visible { visibleMonths.insert(month.id) }
                        else { visibleMonths.remove(month.id) }
                    }
                }
            }
        }
    }

    private var chosenDay: CalendarDay? {
        selectedDate.flatMap { collections.byDate[$0] }
            ?? collections.byDate[model.today]
            ?? collections.first
    }

    private var todayMonthVisible: Bool { visibleMonths.contains(String(model.today.prefix(7))) }

    private func choose(_ day: CalendarDay) {
        if chosenDay?.date != day.date { selectionFeedback += 1 }
        selectedDate = day.date
        sheetDay = day
        refreshEvents()
        DateTip().invalidate(reason: .actionPerformed)
    }

    private func chooseGolden(_ day: CalendarDay) {
        choose(day)
        monthToReveal = String(day.date.prefix(7))
        revealRequest += 1
    }

    private func chooseToday() {
        guard let today = collections.byDate[model.today] else { return }
        if chosenDay?.date != today.date { selectionFeedback += 1 }
        selectedDate = today.date
        sheetDay = nil
        monthToReveal = String(today.date.prefix(7))
        revealRequest += 1
        refreshEvents()
        DateTip().invalidate(reason: .actionPerformed)
    }

    private func refreshEvents() {
        events = CalendarEvents(model.alerts?.alerts ?? [], now: AppClock.now)
    }

    private var calendarExport: some View {
        ShareLink(item: ICSFile(name: "Golden days", events: collections.goldenEvents),
                  preview: SharePreview("Golden days calendar")) {
            Label("Add golden days to Calendar", systemImage: "calendar.badge.plus")
                .fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(.bordered)
    }

    private var legend: some View { LevelLegend() }

    /// The next events that touch the chart, with the full list one tap away.
    @ViewBuilder private var skyEvents: some View {
        Card {
            calendarHeader("Sky events", kicker: "\(events.upcomingCount) this year")
            if model.alerts == nil {
                Text("Finding the year's events…").font(.subheadline).foregroundStyle(Theme.muted)
            } else if events.next.isEmpty {
                Text("Nothing notable coming up. Smaller events are in the full list.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
            }
            ForEach(events.next) { a in
                BadgeRow {
                    DateBadge(date: Date.fromDayKey(a.date) ?? a.moment)
                    Text(a.title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            NavigationLink(value: Destination.alerts) {
                HStack {
                    Text("All sky events").font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.matchaDark)
        }
    }

    private var golden: some View {
        Card {
            calendarHeader("Next golden days", kicker: model.yearReady ? "\(collections.goldenCount) this year" : nil)
            if collections.nextGolden.isEmpty, model.yearReady {
                Text("None in the next twelve months. The months below still mark every supportive day.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
            }
            ForEach(collections.nextGolden) { d in
                Button { chooseGolden(d) } label: {
                    // The plain words in both depths (FB-05); Detailed adds the Tara and the Moon's star.
                    VStack(alignment: .leading, spacing: 2) {
                        goldenDate(d)
                        goldenCaption(d)
                        if !simple {
                            Text("\(DailyTables.taras[d.tara - 1].name) · Moon in \(d.nakshatra)")
                                .font(.caption2).foregroundStyle(Theme.faint)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder private func calendarHeader(_ title: String, kicker: String?) -> some View {
        if type.isAccessibilitySize {
            CardHeader(title: title)
            if let kicker { Eyebrow(kicker, color: Theme.faint) }
        } else {
            CardHeader(title: title, kicker: kicker)
        }
    }

    @ViewBuilder private func goldenDate(_ day: CalendarDay) -> some View {
        if let date = Date.fromDayKey(day.date) {
            Text(date, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated))
                .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
        }
    }

    private func goldenCaption(_ day: CalendarDay) -> some View {
        Text(goldenWords(day)).font(.caption).foregroundStyle(Theme.muted)
    }

}

/// Rebuilt when the scored calendar changes, rather than when a day or layout is selected.
private struct CalendarCollections {
    var byMonth: [String: [CalendarDay]] = [:]
    var byDate: [String: CalendarDay] = [:]
    var first: CalendarDay?
    var goldenCount = 0
    var nextGolden: [CalendarDay] = []
    var goldenEvents: [ICSFile.Event] = []

    init(_ days: [CalendarDay] = []) {
        first = days.first
        for day in days {
            byDate[day.date] = day
            byMonth[String(day.date.prefix(7)), default: []].append(day)
            if day.level == 3 {
                goldenCount += 1
                if nextGolden.count < 5 { nextGolden.append(day) }
                goldenEvents.append(.init(id: "golden-\(day.date)", day: day.date, title: "Golden day",
                                          detail: "\(DailyTables.taras[day.tara - 1].name) Tara and Chandra Bala both support you. Moon in \(day.nakshatra)."))
            }
        }
    }
}

private struct CalendarEvents {
    var upcomingCount = 0
    var next: [SkyAlert] = []

    init(_ alerts: [SkyAlert] = [], now: Date = AppClock.now) {
        for alert in alerts where alert.moment > now {
            upcomingCount += 1
            if alert.intensity >= 2, next.count < 2 { next.append(alert) }
        }
    }
}

/// Why a golden day is good, in plain words: kept in both depths (FB-05).
func goldenWords(_ day: CalendarDay) -> String {
    "Traditionally good for \(PlainWords.taraUses[DailyTables.taras[day.tara - 1].name] ?? "new starts")"
}

/// What the shading and the star mean; wraps at large text sizes.
struct LevelLegend: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FlowLayout(spacing: 12) {
                ForEach(0..<4) { i in
                    HStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 3).fill(Theme.levelColors[i]).frame(width: 12, height: 12)
                            .overlay { Image(systemName: Theme.levelSymbols[i]).font(.system(size: 7, weight: .bold)).foregroundStyle(Theme.levelInk[i]) }
                        Text(Theme.levelNames[i]).font(.caption).foregroundStyle(Theme.muted)
                    }
                }
                Label("Your birth star", systemImage: "star.fill").font(.caption).foregroundStyle(Theme.muted)
            }
            Text("Days run from sunrise to sunrise.").font(.caption).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A month: its name, in Detailed the dashas that run through it, and its days.
private struct MonthGrid: View {
    let title: String
    let days: [CalendarDay]
    let selectedDate: String?
    var chapters: [Dashas.Day] = []
    var onSelect: (CalendarDay) -> Void

    var body: some View {
        let first = Date.fromDayKey(days[0].date) ?? AppClock.now
        Card(padding: 14) {
            Text(first, format: .dateTime.month(.wide).year()).font(.serif(.headline, weight: .semibold))
            if let line = chapterLine {
                Text(line).font(.caption).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
            }
            DayGrid(days: days, selectedDate: selectedDate, chapters: chapters, onSelect: onSelect)
        }
    }

    /// "Venus–Ketu–Mars 1–12, Venus–Ketu–Rahu 13–31": mahadasha, antardasha and pratyantardasha.
    private var chapterLine: String? {
        var runs: [(Dashas.Day, Int, Int)] = []
        for d in days {
            guard let c = Dashas.running(on: d.date, in: chapters) else { continue }
            let n = Int(d.date.suffix(2)) ?? 0
            if let last = runs.last, last.0 == c { runs[runs.count - 1].2 = n } else { runs.append((c, n, n)) }
        }
        guard !runs.isEmpty else { return nil }
        return "Dasha: " + runs.map { c, a, b in
            "\(c.mahadasha)–\(c.antardasha)–\(c.pratyantardasha) \(a == b ? "\(a)" : "\(a)–\(b)")"
        }.joined(separator: ", ")
    }
}

/// A month not scored yet: its name, and a quiet note in the grid's place.
private struct UnscoredMonth: View {
    let title: String

    var body: some View {
        Card(padding: 14) {
            if let first = Date.fromDayKey(title + "-01") {
                Text(first, format: .dateTime.month(.wide).year()).font(.serif(.headline, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            Text("Scoring its sunrises…").font(.caption).foregroundStyle(Theme.faint)
                .frame(maxWidth: .infinity, minHeight: 88, alignment: .center)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Days on a seven-column grid, Sunday first, each shaded by its level. With `chapters` (Detailed),
/// each day carries its pratyantardasha as a bar in its planet's colour.
struct DayGrid: View {
    let days: [CalendarDay]
    let selectedDate: String?
    @Environment(AppModel.self) private var model
    var chapters: [Dashas.Day] = []
    /// Name the month on its first day, for a run of days that crosses months.
    var marksMonths = false
    var onSelect: (CalendarDay) -> Void
    /// A full 44 pt touch target on every device (seven across leaves each cell about as wide).
    @ScaledMetric(relativeTo: .caption) private var cellHeight: CGFloat = 44
    @ScaledMetric(relativeTo: .caption2) private var starSize: CGFloat = 6

    var body: some View {
        let lead = days.first?.weekday ?? 0  // Sunday = 0
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 7), spacing: 5) {
            ForEach(["S", "M", "T", "W", "T", "F", "S"].indices, id: \.self) { i in
                Text(["S", "M", "T", "W", "T", "F", "S"][i]).font(.caption2).foregroundStyle(Theme.faint)
                    .accessibilityHidden(true)
            }
            ForEach(0..<lead, id: \.self) { _ in Color.clear.frame(height: cellHeight).accessibilityHidden(true) }
            ForEach(days) { d in
                let chapter = chapters.isEmpty ? nil : Dashas.running(on: d.date, in: chapters)
                Button { onSelect(d) } label: {
                    VStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Theme.levelColors[d.level])
                            .frame(height: cellHeight)
                            .overlay {
                                VStack(spacing: 1) {
                                    Text(String(Int(d.date.suffix(2)) ?? 0))
                                        .font(.caption.weight(d.taraCount == 1 ? .semibold : .regular))
                                        .lineLimit(1).minimumScaleFactor(0.75)
                                    if d.taraCount == 1 {
                                        Image(systemName: "star.fill").font(.system(size: starSize, weight: .bold))
                                    } else if marksMonths, d.date.hasSuffix("-01"), let date = Date.fromDayKey(d.date) {
                                        Text(date, format: .dateTime.month(.abbreviated)).font(.caption2)
                                    }
                                }
                                .foregroundStyle(Theme.levelInk[d.level])
                            }
                            .overlay {
                                if d.date == model.today {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Theme.ink.opacity(0.75), lineWidth: 1.5)
                                }
                            }
                            .overlay {
                                if d.date == selectedDate {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(Theme.matchaDark, lineWidth: 2).padding(-3)
                                }
                            }
                        // Beneath the day, on the card: a planet's text colour there is 5:1 or more in
                        // both appearances, where inside the day's shading it could fall to 1:1.
                        if !chapters.isEmpty {
                            Capsule().fill(chapter.map { Theme.planetInk($0.pratyantardasha) } ?? .clear)
                                .frame(height: 3).padding(.horizontal, 6)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(Date.fromDayKey(d.date)?.formatted(.dateTime.weekday(.wide).day().month(.wide).year()) ?? d.date), \(Theme.levelNames[d.level])\(d.date == model.today ? ", today" : "")\(d.taraCount == 1 ? ", your birth star" : "")\(chapter.map { ", dasha \($0.mahadasha), \($0.antardasha), \($0.pratyantardasha)" } ?? "")")
                .accessibilityAddTraits(d.date == selectedDate ? .isSelected : [])
            }
        }
    }
}

private struct DayDetailCard: View {
    let day: CalendarDay
    var chapter: Dashas.Day?
    @ScaledMetric(relativeTo: .headline) private var levelDiameter: CGFloat = 14
    @Environment(\.isSimple) private var simple

    var body: some View {
        let tara = DailyTables.taras[day.tara - 1]
        Card {
            if let date = Date.fromDayKey(day.date) {
                Text(date, format: .dateTime.weekday(.wide).day().month(.wide).year())
                    .font(.serif(.title2, weight: .semibold)).foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
            }
            HStack(spacing: 8) {
                Circle().fill(Theme.levelColors[day.level]).frame(width: levelDiameter, height: levelDiameter)
                    .accessibilityHidden(true)
                Text(Theme.levelNames[day.level]).font(.headline).foregroundStyle(Theme.ink)
            }
            Text(Theme.levelNotes[day.level]).foregroundStyle(Theme.muted)
            Divider()
            if simple {
                // Simple keeps what the day's star means; the four facts are in Detailed.
                Text(tara.meaning).font(.subheadline).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                reason("Tara Bala", value: "\(tara.name) (\(tara.english))")
                Text(tara.meaning).font(.subheadline).foregroundStyle(Theme.muted)
                reason("Chandra Bala", value: "\(ordinal(day.chandraHouse)) from your Moon · \(day.chandraGood ? "supportive" : "not supportive")")
                reason("Moon at sunrise", value: "\(day.nakshatra), \(day.moonSign)")
                reason("Tithi", value: day.tithiName)
                if let chapter {
                    reason("Dasha (maha · antar · pratyantar)",
                           value: "\(chapter.mahadasha) · \(chapter.antardasha) · \(chapter.pratyantardasha)")
                }
            }
            Label(day.taraCount == 1 ? "Your birth star returns today." : "\(ordinal(day.taraCount)) star from your birth star.",
                  systemImage: day.taraCount == 1 ? "star.fill" : "star")
                .font(.subheadline).foregroundStyle(day.taraCount == 1 ? Theme.matchaDark : Theme.muted)
        }
    }

    private func reason(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(Theme.muted)
            Text(value).font(.subheadline).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

struct DayDetail: View {
    let day: CalendarDay
    var chapter: Dashas.Day?
    @Environment(\.isSimple) private var simple
    var body: some View {
        let tara = DailyTables.taras[day.tara - 1]
        VStack(alignment: .leading, spacing: 14) {
            if let date = Date.fromDayKey(day.date) {
                Text(date, format: .dateTime.weekday(.wide).day().month(.wide).year()).font(.serif(.title2, weight: .semibold))
            }
            HStack {
                Circle().fill(Theme.levelColors[day.level]).frame(width: 14, height: 14)
                Text(Theme.levelNames[day.level]).font(.headline)
            }
            Text(Theme.levelNotes[day.level]).foregroundStyle(Theme.muted)
            Divider()
            if simple {
                Text(tara.meaning).font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                LabeledContent("Tara Bala", value: "\(tara.name) (\(tara.english))")
                Text(tara.meaning).font(.subheadline).foregroundStyle(Theme.muted)
                LabeledContent("Chandra Bala", value: "\(ordinal(day.chandraHouse)) from your Moon · \(day.chandraGood ? "supportive" : "not supportive")")
                LabeledContent("Moon at sunrise", value: "\(day.nakshatra), \(day.moonSign)")
                LabeledContent("Tithi", value: day.tithiName)
                if let chapter {
                    LabeledContent("Dasha", value: "\(chapter.mahadasha) · \(chapter.antardasha) · \(chapter.pratyantardasha)")
                }
            }
            if day.taraCount == 1 {
                Label("Your birth star returns today.", systemImage: "star.fill").foregroundStyle(Theme.gold)
            }
            Spacer()
        }
        .padding(24)
    }
}

/// A minimal iCalendar file for all-day events, with reminders.
nonisolated struct ICSFile: Transferable {
    struct Event {
        var id: String
        var day: String      // YYYY-MM-DD
        var title: String
        var detail: String
        var major = false
    }
    let name: String
    let events: [Event]

    var text: String {
        func esc(_ s: String) -> String {
            s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: ",", with: "\\,")
                .replacingOccurrences(of: ";", with: "\\;").replacingOccurrences(of: "\n", with: "\\n")
        }
        var lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Astral Journey//iOS//EN", "X-WR-CALNAME:\(esc(name))"]
        for e in events {
            let start = e.day.replacingOccurrences(of: "-", with: "")
            let next = NaiveDateTime.fromISODate(e.day)?.addingDays(1).isoDate
                .replacingOccurrences(of: "-", with: "") ?? start
            lines += ["BEGIN:VEVENT", "UID:\(e.id)@astraljourney", "DTSTAMP:20260101T000000Z",
                      "DTSTART;VALUE=DATE:\(start)", "DTEND;VALUE=DATE:\(next)",
                      "SUMMARY:\(esc(e.title))", "DESCRIPTION:\(esc(e.detail))",
                      "BEGIN:VALARM", "ACTION:DISPLAY", "DESCRIPTION:\(esc(e.title))", "TRIGGER:-PT15H", "END:VALARM"]
            if e.major {
                lines += ["BEGIN:VALARM", "ACTION:DISPLAY", "DESCRIPTION:\(esc(e.title))", "TRIGGER:-P7D", "END:VALARM"]
            }
            lines.append("END:VEVENT")
        }
        lines.append("END:VCALENDAR")
        return lines.joined(separator: "\r\n")
    }

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .calendarEvent) { Data($0.text.utf8) }
            .suggestedFileName("astral-journey.ics")
    }
}
