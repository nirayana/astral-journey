import SwiftUI

/// Every screen in the app, grouped the way the web app's left rail groups them.
enum Destination: String, CaseIterable, Identifiable, Hashable {
    case today, goodDays, alerts, journal
    case chart, explained, blueprint
    case charts, panchang
    case dashas, birthTime
    case synastry, people

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: "Today"
        case .goodDays: "Calendar"
        case .alerts: "Sky Alerts"
        case .journal: "Journal"
        case .chart: "Chart"
        case .explained: "Your chart, explained"
        case .blueprint: "Strength"
        case .charts: "Charts"
        case .panchang: "Birth panchang"
        case .dashas: "Dashas"
        case .birthTime: "Birth time"
        case .synastry: "Compare charts"
        case .people: "People"
        }
    }

    /// The tab's name: "Calendar" and "Chart" are also screen titles.
    var tabTitle: String { title }

    var symbol: String {
        switch self {
        case .today: "sun.horizon"
        case .goodDays: "calendar"
        case .alerts: "bell.badge"
        case .journal: "book.closed"
        case .chart: "circle.hexagongrid"
        case .explained: "text.quote"
        case .blueprint: "chart.bar.xaxis"
        case .charts: "square.grid.3x3"
        case .panchang: "tablecells"
        case .dashas: "waveform.path"
        case .birthTime: "clock.arrow.2.circlepath"
        case .synastry: "person.2"
        case .people: "person.crop.circle"
        }
    }

    var blurb: String {
        switch self {
        case .today: "Right now"
        case .goodDays: "The year, day by day"
        case .alerts: "The sky ahead"
        case .journal: "Your moods"
        case .chart: "Your kundli, made clear"
        case .explained: "What your chart says, in plain words"
        case .blueprint: "Planet and house strength"
        case .charts: "All sixteen vargas"
        case .panchang: "The five limbs of your birth day"
        case .dashas: "Your life's chapters"
        case .birthTime: "What moves if the minute does"
        case .synastry: "Guna Milan, and beyond the score"
        case .people: "Everyone you've added"
        }
    }

    #if DEBUG
    /// `-AJScreen blueprint` opens a screen directly, for design review and store screenshots.
    static var launchScreen: Destination? { UserDefaults.standard.string(forKey: "AJScreen").flatMap(Destination.init) }
    #else
    static var launchScreen: Destination? { nil }
    #endif

    /// Debug-only `-AJTab <tab>`: the tab view, opened on that tab (and, for a Chart tool, with the
    /// tool in the Chart tab's second pane).
    #if DEBUG
    static var launchTab: Destination? { UserDefaults.standard.string(forKey: "AJTab").flatMap(Destination.init) }
    #else
    static var launchTab: Destination? { nil }
    #endif

    /// The chart and its tools.

    /// The screens Simple and Detailed apply to: everything but Today, which stays as it is, and People.

    /// The iPhone's tabs. Simple has no Calendar tab: Today opens to the next month instead (FB-05).
    static func tabs(simple: Bool) -> [Destination] { simple ? [.today, .chart, .journal] : [.today, .goodDays, .chart, .journal] }

    /// The iPad sidebar for a depth: Simple has no Calendar, and Sky Alerts sit under Today.
    static func sidebar(simple: Bool) -> [(String, [Destination])] {
        guard simple else { return sections }
        return sections.compactMap { title, items in
            title == "Calendar" ? nil : (title, title == "Today" ? [.today, .alerts] : items)
        }
    }

    /// The iPad sidebar, under the same four headings as the iPhone's tabs.
    static let sections: [(String, [Destination])] = [
        ("Today", [.today]),
        ("Calendar", [.goodDays, .alerts]),
        ("Chart", [.chart, .explained, .charts, .blueprint, .panchang, .dashas, .birthTime, .synastry]),
        ("Journal", [.journal]),
        ("People", [.people]),
    ]

}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        @Bindable var model = model
        Group {
            if let screen = Destination.launchScreen {
                // Debug screenshots: one screen, no tabs or sidebar. On iPad it is a wide screen, so
                // the reference pairing shows as it does in the sidebar's detail.
                NavigationStack { DestinationView(destination: screen).withDestinations() }
                    .environment(\.isWideLayout, width == .regular)
            } else {
                AdaptiveRoot()
            }
        }
        .environment(\.isSimple, model.depth == .simple)
        .sensoryFeedback(.success, trigger: model.personSaveRevision)
        .sheet(isPresented: $model.showOnboarding) {
            OnboardingView(mode: model.profiles.isEmpty ? .first : .add)
                .interactiveDismissDisabled(model.profiles.isEmpty)
        }
        .sheet(item: $model.editingProfile) { profile in
            OnboardingView(mode: .edit(profile))
        }
        .fullScreenCover(isPresented: Binding(get: { model.fullChart != nil }, set: { if !$0 { model.fullChart = nil } })) {
            if let chart = model.activeKundli {
                ChartCanvas(chart: chart, code: Binding(get: { model.fullChart ?? "D1" }, set: { model.fullChart = $0 }))
            }
        }
        #if DEBUG
        // `-AJReveal` shows the first-run reveal for the active person, for design review.
        .sheet(isPresented: .constant(ProcessInfo.processInfo.arguments.contains("-AJReveal") && model.activeKundli != nil)) {
            if let p = model.active, let k = model.activeKundli { RevealView(profile: p, chart: k, onFineTune: {}, onDone: { _ in }) }
        }
        #endif
    }
}

/// Publishes the hinge, then picks the layout. Kept above both layouts so the fold (real or
/// simulated) survives the switch between them.
private struct AdaptiveRoot: View {
    #if DEBUG
    /// `-AJFold`: start wide, as the open Duo, and go narrow six seconds later, as when it folds.
    /// Device Hub can't fold the simulator reliably, and this is the same change for our code.
    @State private var simulatedWide = ProcessInfo.processInfo.arguments.contains("-AJFold")
    /// `-AJUnfold`: the reverse, narrow for fifteen seconds (time to open a tool), then wide.
    private var unfolds: Bool { ProcessInfo.processInfo.arguments.contains("-AJUnfold") }
    #endif

    var body: some View {
        LayoutSwitch()
            #if DEBUG
            // Inside the fold observer, so the simulation's hinge wins.
            .modifier(SimulatedFold(wide: simulatedWide))
            #endif
            .observingFold()
            #if DEBUG
            .task {
                if unfolds {
                    guard (try? await Task.sleep(for: .seconds(15))) != nil else { return }
                    simulatedWide = true
                } else {
                    guard simulatedWide, (try? await Task.sleep(for: .seconds(6))) != nil else { return }
                    simulatedWide = false
                }
            }
            #endif
    }
}

/// One wide model (FB-08): iPad and the open iPhone Duo get the sidebar switcher and one screen;
/// an iPhone, and the Duo folded, get the tabs. Folding or unfolding keeps the screen and the
/// person: screens that aren't tabs live in the Chart tab's stack on the narrow layout.
private struct LayoutSwitch: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.verticalSizeClass) private var height

    /// Wide when there is room both ways: iPad and the open Duo. A phone turned sideways is short,
    /// so it stays narrow; an iPad in a narrow split gets the tabs.
    private var wide: Bool { width == .regular && height == .regular }

    var body: some View {
        Group {
            if wide { SplitRoot() } else { AppTabs() }
        }
        .onChange(of: wide) { _, wide in
            var quiet = Transaction()
            quiet.disablesAnimations = true
            withTransaction(quiet) { wide ? toWide() : toNarrow() }
        }
        .onAppear {
            #if DEBUG
            if let v = UserDefaults.standard.string(forKey: "AJTab"), v.hasPrefix("planet:") {
                model.root = .chart
                model.chartPane = .planet(String(v.dropFirst(7)))
            }
            #endif
            if let tab = Destination.launchTab { model.root = tab }
            wide ? toWide() : toNarrow()
        }
        // A screen that goes away with Simple (Calendar) hands over to Today.
        .onChange(of: model.depth, initial: true) {
            if model.depth == .simple, model.root == .goodDays { model.root = .today }
        }
    }

    /// Sidebar to tabs: a tab stays itself; any other screen opens in the Chart tab's stack.
    private func toNarrow() {
        let root = model.root
        if root == .chart {
            model.chartPath = NavigationPath(model.chartPane.map { [$0] } ?? [])
        } else if Destination.tabs(simple: model.depth == .simple).contains(root) {
            model.chartPane = nil
            model.chartPath = NavigationPath()
        } else if root == .goodDays {
            model.root = .today
        } else {
            model.root = .chart
            model.chartPane = .tool(root)
            model.chartPath = NavigationPath([ChartPane.tool(root)])
        }
    }

    /// Tabs to sidebar: a screen open in the Chart tab becomes the sidebar's selection; a planet
    /// in full stays pushed over the chart.
    private func toWide() {
        if model.root == .chart, case .tool(let d)? = model.chartPane {
            model.chartPane = nil
            model.chartPath = NavigationPath()
            model.root = d
        } else if model.root == .chart, let pane = model.chartPane {
            model.chartPath = NavigationPath([pane])
        } else {
            model.chartPane = nil
            model.chartPath = NavigationPath()
        }
    }
}

/// iPad and the open iPhone Duo: the switcher on the left (the person, then every screen by
/// name) and one screen on the right. One labelled control hides the switcher for full screen.
private struct SplitRoot: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The sidebar widens with the text size, so labels like "Strength" don't break mid-word.
    @ScaledMetric(relativeTo: .body) private var sidebarWidth = 300.0
    /// Full screen: the switcher hidden. Kept between launches.
    @AppStorage("wideFullScreen") private var fullScreen = false
    /// Half open like a book, the switcher fills the left page up to the fold.
    @Environment(\.foldDivision) private var division

    var body: some View {
        @Bindable var model = model
        let selection = Binding<Destination?>(get: { model.root }, set: { new in
            model.chartPane = nil
            model.chartPath = NavigationPath()
            model.root = new ?? .today
        })
        let visibility = Binding<NavigationSplitViewVisibility>(
            get: { fullScreen ? .detailOnly : .all },
            set: { fullScreen = $0 == .detailOnly }
        )
        NavigationSplitView(columnVisibility: visibility) {
            List(selection: selection) {
                Section {
                    PersonHeader()
                }
                ForEach(Destination.sidebar(simple: model.depth == .simple), id: \.0) { title, items in
                    Section {
                        ForEach(items) { d in
                            Label(d.title, systemImage: d.symbol).tag(d)
                        }
                    } header: {
                        // A heading over one row of the same name only repeats it.
                        if items.count > 1 || items.first?.title != title { Text(title) }
                    }
                }
            }
            .navigationTitle("Astral Journey")
            .toolbar { ToolbarItem { SettingsButton() } }
            .toolbar(removing: .sidebarToggle)
            .navigationSplitViewColumnWidth(min: 240, ideal: division?.maxX ?? min(sidebarWidth, 440),
                                            max: max(460, division?.maxX ?? 0))
        } detail: {
            NavigationStack(path: $model.chartPath) {
                DestinationView(destination: model.root)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) { fullScreenButton }
                    }
                    .withDestinations()
            }
            // Each screen starts fresh: at its top, with its title showing, even if the last one
            // was scrolled far enough to tuck the bar away.
            .id(model.root)
        }
        .navigationSplitViewStyle(.balanced)
        .environment(\.isWideLayout, true)
        // A jump from inside a screen (Today's "Calendar" link) starts the new screen at its top.
        .onChange(of: model.root) { old, new in
            if old != new, new != .chart { model.chartPath = NavigationPath() }
        }
        // Back at a root screen: nothing is pushed, so nothing to carry across a fold.
        .onChange(of: model.chartPath.count) { _, count in
            if count == 0 { model.chartPane = nil }
        }
    }

    private var fullScreenButton: some View {
        Button {
            withAnimation(reduceMotion ? nil : .snappy) { fullScreen.toggle() }
        } label: {
            // Symbol and title both shown: a toolbar Label would collapse to its icon.
            HStack(spacing: 6) {
                Image(systemName: fullScreen ? "sidebar.left" : "arrow.up.left.and.arrow.down.right")
                    .accessibilityHidden(true)
                Text(fullScreen ? "Show screens" : "Full screen")
            }
            .fixedSize()
        }
        .accessibilityLabel(fullScreen ? "Show screens" : "Full screen")
        .accessibilityHint(fullScreen ? "Shows the list of screens beside this one." : "Hides the list of screens.")
    }
}

/// iPhone, and the iPhone Duo folded: three or four tabs. The bar sits at the bottom on iPhone
/// and on the side of the folded Duo.
private struct AppTabs: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.root) {
            ForEach(Destination.tabs(simple: model.depth == .simple)) { d in
                Tab(d.tabTitle, systemImage: d.symbol, value: d) {
                    if d == .chart {
                        ChartTab()
                    } else {
                        NavigationStack { DestinationView(destination: d).withDestinations() }
                    }
                }
            }
        }
    }
}

/// The Chart tab: a stack from the chart overview. Its path is the model's, so a fold in either
/// direction lands on the same tool or planet.
private struct ChartTab: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.chartPath) {
            DestinationView(destination: .chart).withDestinations()
        }
        // Back at the overview: nothing is being looked at.
        .onChange(of: model.chartPath.count) { _, count in
            if count == 0 { model.chartPane = nil }
        }
    }
}

/// A chart tool or a planet in full, pushed. It records itself as what's being looked at, so a
/// fold of the Duo keeps it.
struct ChartPaneView: View {
    let pane: ChartPane
    var records = false
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            switch pane {
            case .tool(let d): DestinationView(destination: d)
            case .planet(let name):
                if let chart = model.activeKundli { PlanetDetailView(chart: chart, planet: name) }
            }
        }
        .onAppear { if records { model.chartPane = pane } }
    }
}

extension View {
    /// Declares where `Destination`, `PlanetRef` and `ChartPane` links go. Apply once, at the root of each
    /// navigation stack.
    func withDestinations() -> some View {
        navigationDestination(for: Destination.self) { DestinationView(destination: $0) }
            .navigationDestination(for: PlanetRef.self) { PlanetScreen(name: $0.name) }
            .navigationDestination(for: ChartPane.self) { ChartPaneView(pane: $0, records: true) }
    }
}

/// A planet in full, pushed on a phone.
private struct PlanetScreen: View {
    let name: String
    @Environment(AppModel.self) private var model

    var body: some View {
        if let chart = model.activeKundli { PlanetDetailView(chart: chart, planet: name) }
    }
}

/// Routes a destination to its screen, with the person switcher in every toolbar.
struct DestinationView: View {
    @Environment(AppModel.self) private var model
    let destination: Destination

    /// False where a screen is shown inside another, so the person switcher appears once per screen.
    @Environment(\.showsPersonMenu) private var showsPersonMenu
    @Environment(\.isWideLayout) private var wide
    @AppStorage("wideFullScreen") private var fullScreen = false

    var body: some View {
        paired
            .toolbar {
                // On the wide layout the sidebar already shows the person; the bar repeats it only
                // in full screen, where the sidebar is hidden.
                if showsPersonMenu && (!wide || fullScreen) { ToolbarItem(placement: .topBarLeading) { PersonMenu() } }
                // Once per screen, beside the info button.
            }
    }

    /// The one pairing on wide layouts: the chart for reference beside the reading.
    @ViewBuilder private var paired: some View {
        if wide && (destination == .explained || destination == .dashas) {
            ReferenceSplit { content }
        } else {
            content
        }
    }

    @ViewBuilder private var content: some View {
        if destination == .people {
            PeopleView()
        } else if model.active == nil {
            Screen(title: destination.title) {
                Placeholder(symbol: "person.crop.circle.badge.plus", title: "Add your birth details",
                            message: "Worked out on this device. We never see it.")
            }
        } else if let chart = model.activeKundli {
            switch destination {
            case .today: TodayView(chart: chart)
            case .goodDays: GoodDaysView(chart: chart)
            case .alerts: AlertsView(chart: chart)
            case .journal: JournalView(chart: chart)
            case .chart: ChartHomeView(chart: chart)
            case .explained: ExplainedView(chart: chart)
            case .blueprint: BlueprintView(chart: chart)
            case .charts: ChartsView(chart: chart)
            case .panchang: PanchangView(chart: chart)
            case .dashas: DashasView(chart: chart)
            case .birthTime: BirthTimeView(chart: chart)
            case .synastry: SynastryView()
            case .people: PeopleView()
            }
        } else {
            Screen(title: destination.title) {
                Placeholder(symbol: "sparkles", title: "Reading the sky…")
            }
        }
    }
}

extension EnvironmentValues {
    @Entry var showsPersonMenu = true
    /// True in the wide layout's detail (iPad, the open Duo), where reference and reading pair.
    @Entry var isWideLayout = false
}

#if DEBUG
private struct SimulatedFold: ViewModifier {
    let wide: Bool
    func body(content: Content) -> some View {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-AJFold") || args.contains("-AJUnfold") {
            content.environment(\.horizontalSizeClass, wide ? .regular : .compact)
        } else {
            content
        }
    }
}
#endif
