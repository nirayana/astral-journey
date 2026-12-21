import SwiftUI

struct Avatar: View {
    let profile: Profile
    var size: CGFloat = 32
    var body: some View {
        Text(profile.initials.isEmpty ? "?" : profile.initials)
            .font(.system(size: size * 0.38, weight: .semibold, design: .serif))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(LinearGradient(colors: [Theme.matcha, Theme.matchaDeep], startPoint: .topLeading,
                                       endPoint: .bottomTrailing), in: Circle())
    }
}

/// The toolbar avatar: switch person, add someone, edit, settings.
struct PersonMenu: View {
    @Environment(\.isWideLayout) private var wide
    /// Just a switch control, for where the name is already shown (the iPad sidebar's header).
    var compact = false
    @Environment(AppModel.self) private var model
    @State private var showSettings = false

    var body: some View {
        Menu {
            Section("People") {
                ForEach(model.profiles) { p in
                    Button {
                        Task { await model.activate(p.id) }
                    } label: {
                        if p.id == model.active?.id { Label(p.name, systemImage: "checkmark") } else { Text(p.name) }
                    }
                }
            }
            Button("Add someone", systemImage: "person.badge.plus") { model.showOnboarding = true }
            if let active = model.active {
                Button("Edit \(active.name)", systemImage: "pencil") { model.editingProfile = active }
            }
            // Compare lives with the people (FB-08 C6): the person shown, with anyone else.
            let others = model.profiles.filter { $0.id != model.active?.id }
            if let active = model.active, !others.isEmpty {
                Menu("Compare \(active.firstName) with…", systemImage: "person.2") {
                    ForEach(others) { p in Button(p.name) { model.openCompare(with: p, wide: wide) } }
                }
            }
            Divider()
            // Simple or Detailed is a setting for the whole app, so it lives here, not in every
            // screen's bar (Apple's Duo guidance: keep text buttons in bars to a minimum).
            Toggle("Detailed", systemImage: "text.magnifyingglass", isOn: Binding(
                get: { model.depth == .detailed },
                set: { on in withAnimation(.snappy) { model.prefs.readingDepth = on ? .detailed : .simple } }))
            Button("Settings", systemImage: "gearshape") { showSettings = true }
        } label: {
            if compact {
                Image(systemName: "chevron.up.chevron.down")
                    .font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted)
                    .frame(width: 32, height: 32)
                    .background(Theme.secondary, in: Circle())
            } else if let active = model.active {
                // Not a Label: toolbars render a Label's icon as a template, which erases the avatar.
                HStack(spacing: 6) {
                    Avatar(profile: active, size: 26)
                    Text(active.name.split(separator: " ").first.map(String.init) ?? active.name)
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                }
            } else {
                Image(systemName: "person.crop.circle")
            }
        }
        .accessibilityLabel(model.active.map { "\($0.name). People and settings" } ?? "People and settings")
        .help("People and settings")
        .sheet(isPresented: $showSettings) { NavigationStack { SettingsView() } }
    }
}

struct SettingsButton: View {
    @State private var show = false
    var body: some View {
        Button("Settings", systemImage: "gearshape") { show = true }
            .help("Settings")
            .sheet(isPresented: $show) { NavigationStack { SettingsView() } }
    }
}

/// Sidebar header: who the app is showing right now.
struct PersonHeader: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let p = model.active {
            // Beside the avatar where it fits; in a narrow sidebar (the open Duo), the details go
            // under the avatar row at full width, so no word is cut or split.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    Avatar(profile: p, size: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(p.name).font(.serif(.headline, weight: .semibold)).lineLimit(1)
                        details(p)
                    }
                    Spacer(minLength: 0)
                    PersonMenu(compact: true)
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        Avatar(profile: p, size: 44)
                        Text(p.name).font(.serif(.headline, weight: .semibold))
                        Spacer(minLength: 0)
                        PersonMenu(compact: true)
                    }
                    details(p)
                }
            }
            .padding(.vertical, 4)
        } else {
            Button("Add your birth details") { model.showOnboarding = true }
        }
    }

    @ViewBuilder private func details(_ p: Profile) -> some View {
        if let s = p.summary {
            Text("\(s.ascendant) rising · Moon \(s.moon)").font(.caption).foregroundStyle(Theme.muted).lineLimit(1)
        }
        if p.timeAccuracy.isUncertain {
            Text("Time \(p.timeAccuracy.label.lowercased())").font(.caption2.weight(.semibold))
                .foregroundStyle(Theme.warning).lineLimit(1)
        }
    }
}

struct PeopleView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.isWideLayout) private var wide
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.fold) private var fold
    @State private var pendingDelete: Profile?

    var body: some View {
        List {
            // On the Duo the title goes at the top of the page, as on every other screen (`Screen`).
            if fold != .flat {
                Section {
                    Text("People").font(.largeTitle.weight(.bold)).foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                }
                .listSectionSpacing(12)
            }
            Section {
                ForEach(model.profiles) { p in
                    Button {
                        Task { await model.activate(p.id) }
                    } label: {
                        // At the largest text the avatar sits above, so the words keep the width.
                        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                                                              : AnyLayout(HStackLayout(spacing: 12))
                        layout {
                            Avatar(profile: p, size: 40).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                ViewThatFits(in: .horizontal) {
                                    HStack {
                                        Text(p.name).font(.headline).foregroundStyle(Theme.ink)
                                        Text(p.relation.label).font(.caption).foregroundStyle(Theme.muted)
                                    }
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(p.name).font(.headline).foregroundStyle(Theme.ink)
                                        Text(p.relation.label).font(.caption).foregroundStyle(Theme.muted)
                                    }
                                }
                                Text("\(p.bornLabel) · \(p.birth.place)").font(.caption).foregroundStyle(Theme.muted)
                                    .fixedSize(horizontal: false, vertical: true)
                                if let s = p.summary {
                                    Text("\(s.ascendant) rising, Moon in \(s.moon), Sun in \(s.sun)")
                                        .font(.caption).foregroundStyle(Theme.faint)
                                }
                            }
                            if !type.isAccessibilitySize { Spacer() }
                            if p.id == model.active?.id {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.matcha)
                                    .accessibilityLabel("Showing now")
                            }
                        }
                    }
                    // On the row, so the confirmation points at the person being deleted.
                    .confirmationDialog("Delete \(p.name)?", isPresented: Binding(get: { pendingDelete?.id == p.id },
                                                                               set: { if !$0 { pendingDelete = nil } }),
                                        titleVisibility: .visible) {
                        Button("Delete chart and journal", role: .destructive) {
                            model.delete(p.id)
                            pendingDelete = nil
                        }
                        Button("Cancel", role: .cancel) { pendingDelete = nil }
                    } message: {
                        Text("Their chart and journal will be removed.")
                    }
                    // Explicit tints: the app-wide matcha tint otherwise paints Delete green.
                    .swipeActions {
                        Button("Delete", systemImage: "trash", role: .destructive) { pendingDelete = p }.tint(.red)
                        Button("Edit", systemImage: "pencil") { model.editingProfile = p }.tint(Theme.matcha)
                    }
                    .swipeActions(edge: .leading) {
                        if let active = model.active, active.id != p.id {
                            Button("Compare", systemImage: "person.2") { model.openCompare(with: p, wide: wide) }.tint(Theme.matchaDark)
                        }
                    }
                    .contextMenu {
                        if let active = model.active, active.id != p.id {
                            Button("Compare with \(active.firstName)", systemImage: "person.2") { model.openCompare(with: p, wide: wide) }
                        }
                        Button("Edit", systemImage: "pencil") { model.editingProfile = p }
                    }
                    .accessibilityAction(named: "Edit") { model.editingProfile = p }
                    .accessibilityAction(named: "Delete") { pendingDelete = p }
                }
            } footer: {
                Text("On this device only.")
            }
            if let active = model.active, model.profiles.count > 1 {
                Section {
                    ForEach(model.profiles.filter { $0.id != active.id }) { p in
                        Button("\(active.firstName) and \(p.firstName)", systemImage: "person.2") { model.openCompare(with: p, wide: wide) }
                    }
                } header: {
                    Text("Compare charts")
                }
            }
            Section {
                Button("Add someone", systemImage: "person.badge.plus") { model.showOnboarding = true }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(fold == .flat ? "People" : "")
    }
}

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var healthMessage: String?

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                Toggle("Detailed", isOn: Binding(get: { model.depth == .detailed },
                                                 set: { model.prefs.readingDepth = $0 ? .detailed : .simple }))
            } header: {
                Text("Reading")
            } footer: {
                Text("Off, the chart screens lead with what each number means. On, they add the working, the specialist points, and the full calendar with your dashas. Both show the same chart.")
            }

            Section {
                Toggle("Major sky events", isOn: Binding(
                    get: { model.prefs.notifyMajorAlerts },
                    set: { on in
                        Task {
                            if on { _ = await Notifications.shared.requestAuthorization() }
                            model.prefs.notifyMajorAlerts = on
                            await model.refreshTiming()
                        }
                    }))
            } header: {
                Text("Notifications")
            } footer: {
                Text("Eclipses and new dashas a week ahead, everything else the day before.")
            }

            SunriseSettingsSection()

            Section {
                Toggle("Sync moods to Apple Health", isOn: Binding(
                    get: { model.prefs.healthSync },
                    set: { on in
                        Task {
                            if on {
                                let granted = await HealthSync.shared.requestAuthorization()
                                if !granted {
                                    healthMessage = "Health isn't available on this device."
                                    return
                                }
                            }
                            model.prefs.healthSync = on
                            if on {
                                let n = await model.importFromHealth()
                                healthMessage = n > 0 ? "Imported \(n) days from Health." : "Connected."
                            }
                        }
                    }))
                if let healthMessage { Text(healthMessage).font(.footnote).foregroundStyle(Theme.muted) }
            } header: {
                Text("Journal")
            } footer: {
                Text("Only for your own chart.")
            }

            Section("Charts") {
                Picker("Chart style", selection: $model.prefs.chartStyle) {
                    Text("North Indian").tag(Preferences.ChartStyle.north)
                    Text("South Indian").tag(Preferences.ChartStyle.south)
                }
                Picker("Zodiac for new people", selection: $model.prefs.defaultAyanamsa) {
                    ForEach(AyanamsaOption.all) { Text($0.label).tag($0.id) }
                }
            }

            Section {
                ShareLink(item: ExportFile(data: model.exportJSON()), preview: SharePreview("Astral Journey data")) {
                    Label("Export my data", systemImage: "square.and.arrow.up")
                }
            } header: {
                Text("Your data")
            } footer: {
                Text("Calculated on this device. Nothing leaves it.")
            }

            Section("About") {
                LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                Link(destination: URL(string: "https://sidc.ai/astral/privacy/")!) {
                    Label("Privacy policy", systemImage: "hand.raised")
                }
                Link(destination: URL(string: "https://sidc.ai/astral/support/")!) {
                    Label("Help and support", systemImage: "questionmark.circle")
                }
                NavigationLink {
                    HowCalculatedView()
                } label: {
                    Label("How this was calculated", systemImage: "function")
                }
                NavigationLink {
                    AcknowledgementsView()
                } label: {
                    Label("Acknowledgements", systemImage: "text.book.closed")
                }
                Text("Planetary positions from NASA JPL's DE440 ephemeris through Nirayana (MIT). Earth orientation from ERFA, derived from the IAU's SOFA (BSD-3). Places from GeoNames (CC BY 4.0).")
                    .font(.footnote).foregroundStyle(Theme.muted)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Settings")
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }
}

nonisolated struct ExportFile: Transferable {
    let data: Data
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { $0.data }
            .suggestedFileName("astral-journey.json")
    }
}

struct AyanamsaOption: Identifiable {
    let id: String
    let label: String
    static let all = [
        AyanamsaOption(id: "lahiri", label: "Lahiri (standard Vedic)"),
        AyanamsaOption(id: "krishnamurti", label: "Krishnamurti (KP)"),
        AyanamsaOption(id: "raman", label: "Raman"),
        AyanamsaOption(id: "tropical", label: "Tropical (Western)"),
    ]
}

/// The licence notices the app's libraries and data ask to travel with it.
struct AcknowledgementsView: View {
    private let text: String = Bundle.main.url(forResource: "Acknowledgements", withExtension: "txt")
        .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""

    var body: some View {
        ScrollView {
            Text(text)
                .font(.footnote.monospaced())
                .foregroundStyle(Theme.ink.opacity(0.85))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Acknowledgements")
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension Profile {
    /// The name as people are addressed in a menu: the first word.
    var firstName: String { name.split(separator: " ").first.map(String.init) ?? name }
}

extension AppModel {
    /// Compare charts for the person shown and another, opened wherever Compare lives in this
    /// layout: the sidebar's row when `wide` (iPad, the open Duo), else pushed in the Chart tab.
    func openCompare(with other: Profile, wide: Bool) {
        compareIDs = (active?.id ?? owner?.id, other.id)
        if wide {
            root = .synastry
        } else {
            root = .chart
            chartPane = .tool(.synastry)
            chartPath = NavigationPath([ChartPane.tool(.synastry)])
        }
    }
}
