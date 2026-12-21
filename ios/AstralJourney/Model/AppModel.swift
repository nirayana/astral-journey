import AstralEngine
import Foundation
import Observation
import SwiftUI
import UIKit
import os

/// Shared by every strength view and assistant; neither calculation runs in a view body.
nonisolated struct ChartStrength: Sendable, Hashable {
    let shadbala: Shadbala
    let houses: HouseStrength
}

/// App state: people, their charts, today's timing, alerts and the journal.
/// All astrology runs on-device through AstralEngine, off the main thread.
@Observable
final class AppModel {
    /// The one model the app, Siri and Shortcuts share, so nothing writes over anything else.
    static let shared = AppModel()

    private(set) var data: AppData
    private var charts: [UUID: Kundli] = [:]
    @ObservationIgnored private var currentGeneration = UUID()
    @ObservationIgnored private var chartTasks: [UUID: (BirthDetails, Task<Kundli, Never>)] = [:]
    @ObservationIgnored private var strengths: [BirthInput: ChartStrength] = [:]
    @ObservationIgnored private var strengthTasks: [BirthInput: (UUID, Task<ChartStrength, Never>)] = [:]
    @ObservationIgnored private var strengthGeneration = UUID()
    @ObservationIgnored private var lifeScans: [UUID: BirthInput] = [:]
    @ObservationIgnored private var startTask: Task<Void, Never>?
    @ObservationIgnored private var timingTask: Task<Void, Never>?
    @ObservationIgnored private var timingKey: TimingKey?
    @ObservationIgnored private var timingGeneration = UUID()
    @ObservationIgnored private var firstContentWaiters: [() -> Void] = []
    @ObservationIgnored private var resolvedPlaceKey: PlaceKey?
    @ObservationIgnored private var clockObservers: [NSObjectProtocol] = []
    @ObservationIgnored private var rolloverTask: Task<Void, Never>?
    private var fallbackPlace: SavedPlace?
    private(set) var personSaveRevision = 0
    private static let performance = OSSignposter(subsystem: "ai.sidc.astraljourney", category: "Launch")

    private struct TimingKey: Equatable {
        let person: UUID?
        let birth: BirthInput
        let place: SavedPlace?
        let day: String
    }

    private struct PlaceKey: Equatable {
        let birth: BirthDetails?
        let chosen: SavedPlace?
        let located: SavedPlace?
        let zone: String
    }

    private(set) var daily: Daily?
    /// The Vedic day at the timing place; the journal keeps the device's civil day.
    var today: String { daily?.today.date ?? NaiveDateTime.localNow(AppClock.now, timeZone: here?.zone ?? .current).isoDate }
    private(set) var civilToday = AppClock.now.dayKey
    private(set) var clockRevision = 0
    /// False until every day of the calendar is scored; months fill in from today's onwards.
    private(set) var yearReady = false
    /// The months the calendar covers, scored or not, so unscored ones can hold their place.
    private(set) var calendarMonths: [CalendarMonth] = []
    /// The place `daily` was timed for.
    private(set) var dailyPlace: String?
    private(set) var alerts: Alerts?
    private(set) var isComputing = false
    var showOnboarding = false
    /// The root screen: the iPhone's tab, the iPad's sidebar selection. Set it to jump there.
    var root: Destination = .today
    /// The chart tool or planet being looked at, if any. On the open Duo it fills the Chart tab's
    /// second pane; folded, it's the screen pushed on the Chart stack. Kept here so a fold in either
    /// direction lands on the same thing.
    var chartPane: ChartPane?
    /// The folded Chart tab's navigation, rebuilt from `chartPane` when the Duo folds.
    var chartPath = NavigationPath()
    /// How far down each paired screen is scrolled, by title, so a fold keeps your place: the
    /// open Duo's first pane and the folded single column start with the same content.
    var scrollOffsets: [String: CGFloat] = [:]
    /// The comparison pair stays the same when the folded and open layouts trade places.
    var compareIDs: (a: UUID?, b: UUID?) = (nil, nil)
    var editingProfile: Profile?
    /// The division shown full screen (`ChartCanvas`), or nil. Kept here, not in a view, so the
    /// chart stays open while the Duo folds or unfolds and the layout underneath is rebuilt.
    var fullChart: String?
    var toast: String?

    private let store = Store()
    /// False until the store has been read. While the device is locked the file is encrypted,
    /// and that must never be mistaken for an empty store and saved over.
    private var isLoaded = false

    init(preview: Bool = false) {
        data = AppData()
        if preview {
            data = AppModel.sample
            isLoaded = true
        } else {
            reload()
            for name in [UIApplication.significantTimeChangeNotification, .NSSystemTimeZoneDidChange] {
                clockObservers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    Task { @MainActor [weak self] in await self?.clockChanged() }
                })
            }
            scheduleRollover()
        }
    }

    isolated deinit {
        rolloverTask?.cancel()
        for observer in clockObservers { NotificationCenter.default.removeObserver(observer) }
    }

    private func clockChanged() async {
        NSTimeZone.resetSystemTimeZone()
        civilToday = AppClock.now.dayKey
        clockRevision += 1
        fallbackPlace = nil
        resolvedPlaceKey = nil
        invalidateTiming()
        await refreshTiming()
        scheduleRollover()
        await locate(ask: false)
    }

    private func scheduleRollover() {
        rolloverTask?.cancel()
        let now = AppClock.now
        let calendar = Calendar.current
        guard let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) else { return }
        var next = midnight
        if let sunrise = daily?.today.nextSunrise.start {
            let date = Date(timeIntervalSince1970: Double(sunrise) / 1000 + 3)
            next = min(next, max(date, now.addingTimeInterval(1)))
        }
        for zone in [TimeZone.current, here?.zone].compactMap({ $0 }) {
            if let transition = zone.nextDaylightSavingTimeTransition(after: now) { next = min(next, transition) }
        }
        if let chart = activeKundli,
           let change = AstralEngine.dashaPeriods(for: chart).first(where: { $0.end > now })?.end {
            next = min(next, change.addingTimeInterval(1))
        }
        rolloverTask = Task { [weak self] in
            guard (try? await Task.sleep(for: .seconds(next.timeIntervalSince(now)))) != nil else { return }
            await self?.clockChanged()
        }
    }

    /// Reads the store if it hasn't been read yet. Called again when the app comes forward.
    func reload() {
        guard !isLoaded, case .loaded(let value) = store.load() else { return }
        data = value
        isLoaded = true
        if data.profiles.isEmpty { showOnboarding = true }
    }

    // MARK: People

    var profiles: [Profile] { data.profiles }
    var prefs: Preferences {
        get { data.prefs }
        set {
            if data.prefs.defaultAyanamsa != newValue.defaultAyanamsa { invalidateStrength() }
            if data.prefs.todayPlace != newValue.todayPlace || data.prefs.lastLocated != newValue.lastLocated {
                invalidateTiming()
                fallbackPlace = nil
            }
            data.prefs = newValue
            save()
        }
    }

    var active: Profile? {
        data.profiles.first { $0.id == data.activeID } ?? data.profiles.first
    }

    var activeKundli: Kundli? { active.flatMap { charts[$0.id] } }

    /// Simple or Detailed. Debug-only `-AJDepth simple|detailed` overrides it, for captures.
    var depth: ReadingDepth {
        #if DEBUG
        if let d = UserDefaults.standard.string(forKey: "AJDepth").flatMap(ReadingDepth.init) { return d }
        #endif
        return prefs.readingDepth ?? .detailed
    }

    func profile(_ id: UUID) -> Profile? { data.profiles.first { $0.id == id } }

    /// Adds or updates a person, computes their chart and makes them active.
    @discardableResult
    func save(profile: Profile, activate: Bool = true) async -> Kundli {
        var p = profile
        let chart = await Self.compute(p.birth)
        invalidateStrength()
        let updatesActive = activate || active?.id == p.id || active == nil
        if updatesActive { clearTiming() }
        lifeScans[p.id] = nil
        chartTasks[p.id] = nil
        p.summary = .init(ascendant: chart.ascendant.sign, moon: chart.planet("Moon").sign, sun: chart.planet("Sun").sign)
        charts[p.id] = chart
        if let i = data.profiles.firstIndex(where: { $0.id == p.id }) {
            data.profiles[i] = p
        } else {
            data.profiles.append(p)
        }
        if activate { data.activeID = p.id }
        save()
        personSaveRevision += 1
        if updatesActive { await refreshTiming() }
        else { scanLife(for: p.id, chart) }
        return chart
    }

    func delete(_ id: UUID) {
        let wasActive = active?.id == id
        data.profiles.removeAll { $0.id == id }
        data.journal[id] = nil
        charts[id] = nil
        chartTasks[id] = nil
        lifeScans[id] = nil
        invalidateStrength()
        if wasActive { clearTiming() }
        if data.activeID == id { data.activeID = data.profiles.first?.id }
        save()
        Task {
            if let id = active?.id { _ = await kundli(for: id) }
            await refreshTiming()
        }
        if data.profiles.isEmpty { showOnboarding = true }
    }

    func activate(_ id: UUID) async {
        guard data.activeID != id else { return }
        data.activeID = id
        invalidateStrength()
        clearTiming()
        save()
        _ = await kundli(for: id)
        await refreshTiming()
    }

    /// Natal positions are computed once per launch; the running state follows the clock.
    func kundli(for id: UUID) async -> Kundli? {
        if let cached = charts[id] { return cached }
        // A profile from outside the bundled ephemeris (only possible by editing the data file)
        // shows no chart rather than crashing.
        guard let p = profile(id), AstralEngine.supports(p.birth) else { return nil }
        let task: Task<Kundli, Never>
        if let pending = chartTasks[id], pending.0 == p.birth {
            task = pending.1
        } else {
            task = Task { await Self.compute(p.birth) }
            chartTasks[id] = (p.birth, task)
        }
        let chart = await task.value
        guard profile(id)?.birth == p.birth else { return nil }
        chartTasks[id] = nil
        charts[id] = chart
        if id != active?.id { scanLife(for: id, chart) }
        if p.summary == nil, let i = data.profiles.firstIndex(where: { $0.id == id }) {
            data.profiles[i].summary = .init(ascendant: chart.ascendant.sign, moon: chart.planet("Moon").sign,
                                             sun: chart.planet("Sun").sign)
            save()
        }
        return charts[id]
    }

    /// Loads the active chart and today's timing.
    func start() async {
        if let startTask { await startTask.value; return }
        let task = Task { await loadToday() }
        startTask = task
        await task.value
        startTask = nil
    }

    private func loadToday() async {
        guard let p = active else { return }
        let interval = Self.performance.beginInterval("Start to Today", id: Self.performance.makeSignpostID())
        var ended = false
        defer { if !ended { Self.performance.endInterval("Start to Today", interval) } }
        isComputing = true
        async let place = timingPlace()
        _ = await kundli(for: p.id)
        isComputing = false
        _ = await place
        await refreshTiming(firstContent: {
            guard !ended else { return }
            Self.performance.endInterval("Start to Today", interval)
            ended = true
        })
        await locate(ask: false)
    }

    /// One in-flight task per birth chart, including its ayanamsa and location, shared by all callers.
    func strength(for chart: Kundli) async -> ChartStrength {
        let key = chart.birthInput
        if let cached = strengths[key] { return cached }
        let generation = strengthGeneration
        let token: UUID
        let task: Task<ChartStrength, Never>
        if let pending = strengthTasks[key] {
            token = pending.0
            task = pending.1
        } else {
            token = UUID()
            task = Task.detached(priority: .userInitiated) {
                let shadbala = AstralEngine.shadbala(for: chart)
                return ChartStrength(shadbala: shadbala, houses: AstralEngine.houseStrength(for: chart, shadbala: shadbala))
            }
            strengthTasks[key] = (token, task)
        }
        let result = await task.value
        if generation == strengthGeneration {
            strengths[key] = result
        }
        if strengthTasks[key]?.0 == token { strengthTasks[key] = nil }
        return result
    }

    private func invalidateStrength() {
        strengthGeneration = UUID()
        strengths.removeAll()
        // A running task remains shareable: its immutable birth key cannot become stale.
    }

    // MARK: Where you are

    private let locator = Locator()
    var locationDenied: Bool { locator.isDenied }
    var followsDevice: Bool { prefs.todayPlace == nil }

    /// Where today's timings are for: a place chosen by hand, else the device's last known place,
    /// else the birthplace if the device keeps its time, else the largest town in the device's
    /// time zone. Sunrise follows where you live, not where you were born.
    var here: SavedPlace? {
        if let place = prefs.todayPlace { return place }
        let zone = TimeZone.current.identifier
        if let place = prefs.lastLocated, place.timeZone == zone { return place }
        return fallbackPlace?.timeZone == zone ? fallbackPlace : nil
    }

    /// Gazetteer loading and nearest-place search must not hold up the main actor at launch.
    func timingPlace() async -> SavedPlace? {
        while true {
            let prefs = prefs, birth = active?.birth, zone = TimeZone.current.identifier
            let key = PlaceKey(birth: birth, chosen: prefs.todayPlace, located: prefs.lastLocated, zone: zone)
            if resolvedPlaceKey == key { return here }
            let place = await Task.detached(priority: .userInitiated) {
                Self.resolvePlace(prefs: prefs, birth: birth, zone: zone)
            }.value
            guard active?.birth == birth, self.prefs.todayPlace == prefs.todayPlace,
                  self.prefs.lastLocated == prefs.lastLocated, TimeZone.current.identifier == zone else { continue }
            fallbackPlace = place
            resolvedPlaceKey = key
            return place
        }
    }

    nonisolated private static func resolvePlace(prefs: Preferences, birth: BirthDetails?, zone: String) -> SavedPlace? {
        if let place = prefs.todayPlace { return place }
        if let place = prefs.lastLocated, place.timeZone == zone { return place }
        guard let b = birth else { return nil }
        let born = Gazetteer.shared.nearest(lat: b.lat, lon: b.lon)
        if born?.tz == zone || born == nil {
            return SavedPlace(name: b.place.components(separatedBy: ",").first ?? b.place, lat: b.lat, lon: b.lon,
                              timeZone: zone)
        }
        return Gazetteer.shared.largest(in: zone).map(SavedPlace.init)
    }

    /// Reads the device's location (asking the first time only if `ask`) and retimes the day when
    /// it has moved more than a few kilometres or crossed a time zone.
    func locate(ask: Bool) async {
        guard followsDevice, let location = await locator.locate(ask: ask) else { return }
        let c = location.coordinate
        let nearest = await Task.detached(priority: .utility) { Gazetteer.shared.nearest(lat: c.latitude, lon: c.longitude) }.value
        let found = SavedPlace(name: nearest?.name ?? "your location", lat: c.latitude, lon: c.longitude,
                               timeZone: TimeZone.current.identifier)
        if let last = prefs.lastLocated, last.timeZone == found.timeZone, last.distance(to: found) < 5 { return }
        prefs.lastLocated = found
        await refreshTiming()
    }

    /// Pins today's timings to a place, or follows the device again with nil.
    func setTodayPlace(_ place: SavedPlace?) async {
        prefs.todayPlace = place
        if place == nil { await locate(ask: true) }
        await refreshTiming()
    }

    /// Today's windows, the next year of good days, and alerts. Cheap enough to run on every foreground.
    /// In stages, so the screen never waits for the slow parts: today and the next week first
    /// (tens of milliseconds), with whatever of the year is already stored on disk; then the rest
    /// of this month, the year's alerts, and the remaining months one at a time, each shown as it
    /// lands and stored for the next launch.
    func refreshTiming(firstContent: (() -> Void)? = nil) async {
        civilToday = AppClock.now.dayKey
        await refreshCurrentCharts()
        guard let chart = activeKundli else { return }
        let person = active?.id
        let place = await timingPlace()
        guard active?.id == person, activeKundli?.birthInput == chart.birthInput else { return }
        let key = TimingKey(person: person, birth: chart.birthInput, place: place, day: AppClock.now.dayKey)
        if let task = timingTask, timingKey == key {
            if let firstContent {
                if daily != nil { firstContent() } else { firstContentWaiters.append(firstContent) }
            }
            await task.value
            return
        }
        invalidateTiming()
        let generation = UUID()
        timingGeneration = generation
        timingKey = key
        if let firstContent { firstContentWaiters.append(firstContent) }
        let task = Task { await computeTiming(chart, place: place, generation: generation) }
        timingTask = task
        await task.value
        if timingGeneration == generation { timingTask = nil }
    }

    private func invalidateTiming() {
        Notifications.shared.clear()
        timingTask?.cancel()
        timingTask = nil
        timingKey = nil
        timingGeneration = UUID()
        firstContentWaiters.removeAll()
    }

    private func clearTiming() {
        invalidateTiming()
        Notifications.shared.clearSunrise()
        fallbackPlace = nil
        resolvedPlaceKey = nil
        daily = nil
        alerts = nil
        dailyPlace = nil
        yearReady = false
        calendarMonths = []
    }

    private func computeTiming(_ chart: Kundli, place: SavedPlace?, generation: UUID) async {
        let here = place?.here
        let now = AppClock.utcNow
        let cache = CalendarCache.standard, key = CalendarCache.key(for: chart, here: here)
        // The stored year loads beside today's windows, without the engine lock.
        async let stored = Task.detached(priority: .userInitiated) { cache.load(key) }.value
        let week = await Task.detached(priority: .userInitiated) { AstralEngine.daily(for: chart, here: here, days: 8, nowUTC: now) }.value
        var scored = await stored
        guard !Task.isCancelled, timingGeneration == generation,
              let first = NaiveDateTime.fromISODate(week.today.date) else { return }
        // Today's verdict comes from this week's sunrise rows, so the calendar shows those same rows.
        for day in week.calendar { scored[day.date] = day }
        let dates = (0..<Self.calendarDays).map { first.addingDays($0).isoDate }
        let months = Self.months(dates)
        var newDays = false
        func publish() {
            var days = week
            days.calendar = dates.prefix { scored[$0] != nil }.compactMap { scored[$0] }
            daily = days
            calendarMonths = months
            yearReady = days.calendar.count == dates.count
            if yearReady { LaunchClock.mark("year") }
        }
        defer {
            // Even a cancelled run keeps what it scored: each file holds one set of inputs.
            if newDays {
                let days = scored, from = week.today.date
                Task.detached(priority: .utility) { cache.save(key, days: days, from: from) }
            }
        }
        publish()
        LaunchClock.mark("today")
        if daily?.calendar.contains(where: { $0.date == months[0].last }) == true { LaunchClock.mark("month") }
        scheduleRollover()
        let waiters = firstContentWaiters
        firstContentWaiters.removeAll()
        for waiter in waiters { waiter() }
        dailyPlace = place?.name
        // Month by month from today's, each published as it lands; alerts and the life scan
        // wait for the first, since they hold the engine lock for longer.
        for (index, month) in months.enumerated() {
            let missing = dates.filter { $0.hasPrefix(month.id) && scored[$0] == nil }
            if let start = missing.first {
                let count = dates.firstIndex(of: month.last)! - dates.firstIndex(of: start)! + 1
                let chunk = await Task.detached(priority: .userInitiated) {
                    AstralEngine.calendar(for: chart, here: here, start: start, days: count)
                }.value
                guard !Task.isCancelled, timingGeneration == generation else { return }
                for day in chunk { scored[day.date] = day }
                newDays = true
                publish()
                if index == 0 { LaunchClock.mark("month") }
            }
            if index == 0 {
                if let id = active?.id { scanLife(for: id, chart) }
                let alerts = await Task.detached(priority: .utility) { AstralEngine.alerts(for: chart, here: here, startUTC: now, days: 365) }.value
                guard !Task.isCancelled, timingGeneration == generation else { return }
                self.alerts = alerts
                // Never wait on the notification centre: it can stall, and the calendar must not.
                let prefs = prefs, person = active?.name ?? ""
                Task { await Notifications.shared.sync(alerts: alerts, prefs: prefs, person: person) }
                Task { await Notifications.shared.syncSunrise(chart: chart, place: place, person: person) }
            }
        }
    }

    /// The calendar's length, from today's sunrise.
    nonisolated static let calendarDays = 365

    /// The calendar's months, each with its last day in the window.
    nonisolated private static func months(_ dates: [String]) -> [CalendarMonth] {
        var months: [CalendarMonth] = []
        for date in dates {
            let id = String(date.prefix(7))
            if months.last?.id == id { months[months.count - 1].last = date }
            else { months.append(CalendarMonth(id: id, last: date)) }
        }
        return months
    }

    /// The chart without its 100-year scan, which then fills in behind it: the chart appears in
    /// milliseconds instead of a second or more.
    nonisolated static func compute(_ birth: BirthDetails) async -> Kundli {
        await Task.detached(priority: .userInitiated) { AstralEngine.kundli(birth, at: AppClock.now, lifeEvents: false) }.value
    }

    private func refreshCurrentCharts() async {
        let cached = charts, now = AppClock.now, revision = clockRevision, generation = UUID()
        currentGeneration = generation
        let refreshed = await Task.detached(priority: .userInitiated) {
            cached.mapValues { AstralEngine.refreshing($0, at: now) }
        }.value
        guard revision == clockRevision, currentGeneration == generation else { return }
        for (id, chart) in refreshed where charts[id]?.birthInput == chart.birthInput {
            charts[id]?.dashas = chart.dashas
            charts[id]?.sadeSati = chart.sadeSati
        }
    }

    private func scanLife(for id: UUID, _ chart: Kundli) {
        guard lifeScans[id] != chart.birthInput else { return }
        lifeScans[id] = chart.birthInput
        Task {
            let events = await Task.detached(priority: .utility) { AstralEngine.lifeEvents(for: chart) }.value
            if charts[id]?.birthInput == chart.birthInput { charts[id]?.lifeEvents = events }
        }
    }

    // MARK: Journal

    /// The device owner: the "Me" profile, or the first person added. The journal and Apple Health are
    /// always theirs, whoever's chart is being viewed; viewing Mum's chart must not log moods to her.
    var owner: Profile? { profiles.first { $0.relation == .me } ?? profiles.first }

    func journal(for id: UUID? = nil) -> [JournalEntry] {
        guard let id = id ?? owner?.id else { return [] }
        return data.journal[id] ?? []
    }

    func entry(on day: String) -> JournalEntry? { journal().first { $0.date == day } }

    /// Logs a mood for a person: the owner unless given.
    func log(_ entry: JournalEntry, for person: UUID? = nil, writeToHealth: Bool = true) {
        guard let id = person ?? owner?.id else { return }
        var list = data.journal[id] ?? []
        if let i = list.firstIndex(where: { $0.date == entry.date }) { list[i] = entry } else { list.append(entry) }
        list.sort { $0.date < $1.date }
        data.journal[id] = list
        save()
        if writeToHealth && prefs.healthSync && entry.source == .app && profile(id)?.relation == .me {
            Task {
                if let healthID = await HealthSync.shared.save(entry) {
                    self.markHealthID(healthID, for: entry.date, person: id)
                }
            }
        }
    }

    func deleteEntry(_ day: String) {
        guard let id = owner?.id else { return }
        data.journal[id]?.removeAll { $0.date == day }
        save()
    }

    private func markHealthID(_ healthID: UUID, for day: String, person id: UUID) {
        guard let i = data.journal[id]?.firstIndex(where: { $0.date == day }) else { return }
        data.journal[id]?[i].healthID = healthID
        save()
    }

    /// Pulls moods logged in Health (by any app) into the journal of the "me" profile.
    func importFromHealth() async -> Int {
        // Health holds the device owner's moods, so only a profile marked as "me" takes them.
        guard prefs.healthSync, let me = owner, me.relation == .me else { return 0 }
        let samples = await HealthSync.shared.recentMoods(days: 120)
        var imported = 0
        var list = data.journal[me.id] ?? []
        for s in samples {
            if list.contains(where: { $0.healthID == s.id }) { continue }
            if let i = list.firstIndex(where: { $0.date == s.day }) {
                // The journal entry for that day wins; just remember the link.
                if list[i].healthID == nil && list[i].source == .health { list[i].healthID = s.id }
                continue
            }
            list.append(JournalEntry(date: s.day, mood: Mood(valence: s.valence), source: .health, healthID: s.id))
            imported += 1
        }
        list.sort { $0.date < $1.date }
        data.journal[me.id] = list
        save()
        return imported
    }

    // MARK: Persistence

    private func save() {
        if isLoaded { store.save(data) }
    }

    func exportJSON() -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return (try? encoder.encode(data)) ?? Data()
    }

    /// A sample person so the app has something to show before onboarding finishes.
    static let benchmark = BirthDetails(name: "Sample chart", year: 1995, month: 5, day: 12, hour: 7, minute: 35,
                                        lat: 18.5196, lon: 73.8554, tzOffset: 5.5, place: "Pune, India")

    static var sample: AppData {
        let p = Profile(birth: benchmark)
        return AppData(profiles: [p], activeID: p.id)
    }
}

/// A month of the calendar ("2026-10") and its last day inside the calendar's window.
struct CalendarMonth: Hashable, Sendable {
    let id: String
    var last: String
}

/// Debug-only launch timing, from process start, for FB-08's calendar measurements.
enum LaunchClock {
    #if DEBUG
    static let start: Date = {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&mib, 4, &info, &size, nil, 0) == 0 else { return Date() }
        let t = info.kp_proc.p_starttime
        return Date(timeIntervalSince1970: Double(t.tv_sec) + Double(t.tv_usec) / 1_000_000)
    }()
    #endif

    static func mark(_ what: String) {
        #if DEBUG
        print("AJTiming \(what): \(Int(Date().timeIntervalSince(start) * 1000)) ms")
        #endif
    }
}

/// JSON file in Application Support. Small, atomic, and entirely on-device.
struct Store {
    private var url: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("astral.json")
    }

    enum Result {
        case loaded(AppData)
        /// The file exists but is still encrypted because the device hasn't been unlocked.
        case locked
    }

    func load() -> Result {
        let url = self.url
        guard FileManager.default.fileExists(atPath: url.path) else { return .loaded(AppData()) }
        guard let raw = try? Data(contentsOf: url) else { return .locked }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let value = try? decoder.decode(AppData.self, from: raw) { return .loaded(value) }
        // A file this version can't read is kept aside, never overwritten.
        let aside = url.deletingLastPathComponent()
            .appendingPathComponent("astral-unreadable-\(Int(Date().timeIntervalSince1970)).json")
        try? FileManager.default.copyItem(at: url, to: aside)
        return .loaded(AppData())
    }

    func save(_ value: AppData) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(value) else { return }
        try? data.write(to: url, options: [.atomic, .completeFileProtection])
    }
}

/// The Chart tab's second pane: a tool, or one planet in full.
enum ChartPane: Hashable {
    case tool(Destination)
    case planet(String)
}
