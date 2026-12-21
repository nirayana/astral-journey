import AstralEngine
import MapKit
import SwiftUI

/// Three short steps (who, when, where) and then the chart reveals itself. The first run also asks
/// how the reader reads charts, which sets Simple or Detailed (FB-05).
struct OnboardingView: View {
    enum Mode {
        case first, add, edit(Profile)
        var editing: Profile? { if case .edit(let p) = self { p } else { nil } }
    }

    let mode: Mode
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step = 0
    /// Fixed when the sheet opens: saving the first person must not turn "Welcome" into "Add someone".
    @State private var startedFirst: Bool?
    private enum Field { case name, place }
    @FocusState private var field: Field?
    @State private var name = ""
    @State private var relation: Relation = .me
    @State private var birth = Date(timeIntervalSince1970: 631_195_200)  // 1990-01-01 12:00 UTC
    @State private var accuracy: TimeAccuracy = .exact
    @State private var place: Place?
    @State private var ayanamsa = "lahiri"
    @State private var nodeType = "mean"
    @State private var manualOffset: Double?
    @State private var search = PlaceSearch()
    @State private var resolving = false
    @State private var saving = false
    @State private var revealed: (Profile, Kundli)?
    @State private var showBirthTime = false

    private static let utc = TimeZone(identifier: "UTC")!

    var body: some View {
        NavigationStack {
            Group {
                if let (profile, chart) = revealed {
                    RevealView(profile: profile, chart: chart,
                               onFineTune: { showBirthTime = true },
                               onDone: { root in
                                   if let root { model.root = root }
                                   dismiss()
                               })
                        .navigationDestination(isPresented: $showBirthTime) { BirthTimeView(chart: chart) }
                } else {
                    form
                }
            }
            .background(Theme.background.ignoresSafeArea())
        }
        .onAppear {
            if startedFirst == nil { startedFirst = isFirst }
            load()
        }
    }

    // MARK: Steps

    private var form: some View {
        VStack(alignment: .leading, spacing: 0) {
            progress.padding(.horizontal, 20).padding(.top, 12)
            TabView(selection: $step) {
                ScrollView { who.padding(20) }.tag(0)
                ScrollView { when.padding(20) }.tag(1)
                ScrollView { where_.padding(20) }.tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(reduceMotion ? nil : .snappy, value: step)
            .onChange(of: step) { field = nil }
            footer
        }
        .navigationTitle(mode.editing != nil ? "Edit details" : isFirst ? "Welcome" : "Add someone")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !isFirst {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private var progress: some View {
        HStack(spacing: 6) {
            ForEach(0..<3) { i in
                Capsule().fill(i <= step ? Theme.matcha : Theme.border).frame(height: 4)
            }
        }
    }

    private var who: some View {
        VStack(alignment: .leading, spacing: 18) {
            if isFirst {
                Text("Your sky, the moment you arrived.").font(.serif(.largeTitle, weight: .semibold))
                Text("Your Vedic chart, calculated on this device. Your details never leave it.")
                    .foregroundStyle(Theme.muted)
            }
            Text("Who is this chart for?").font(.serif(.title2, weight: .semibold))
            TextField("Name", text: $name)
                .focused($field, equals: .name)
                .textContentType(.givenName)
                .font(.title3)
                .padding(14)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
                .submitLabel(.next)
                .onSubmit { if canContinue { step = 1 } }
            ChipPicker(options: Relation.allCases.map { ($0, $0.label) }, selection: $relation)
            if isFirst {
                Text("How do you read charts?").font(.serif(.title2, weight: .semibold)).padding(.top, 8)
                ReaderChoice()
            }
        }
    }

    private var when: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("When \(relation == .me ? "were you" : "was \(firstName)") born?").font(.serif(.title2, weight: .semibold))
            Card {
                DatePicker("Date", selection: $birth, in: Self.dateRange, displayedComponents: .date)
                Divider()
                DatePicker("Time", selection: $birth, displayedComponents: .hourAndMinute)
            }
            .environment(\.timeZone, Self.utc)
            Text("How sure is the time?").font(.headline)
            ChipPicker(options: [TimeAccuracy.exact, .approx, .unknown].map { ($0, $0.label) }, selection: $accuracy)
            Text(accuracy.note).font(.footnote).foregroundStyle(Theme.muted)
            if accuracy.isUncertain {
                Label("Not sure? Birth Time will show what changes, and help you fine-tune it.",
                      systemImage: "clock.arrow.2.circlepath")
                    .font(.footnote).foregroundStyle(Theme.matchaDark)
                    .padding(12).background(Theme.matchaPale.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .onChange(of: accuracy) { _, new in
            if new == .unknown { setTime(hour: 12, minute: 0) }
        }
    }

    private var where_: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Where?").font(.serif(.title2, weight: .semibold))
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted)
                TextField("City or town", text: $search.query).autocorrectionDisabled()
                    .focused($field, equals: .place)
                if resolving { ProgressView() }
            }
            .padding(14)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))

            if let place {
                selectedPlace(place)
            }

            if !search.query.isEmpty {
                VStack(spacing: 0) {
                    ForEach(search.suggestions, id: \.self) { s in
                        suggestionRow(title: s.title, subtitle: s.subtitle) {
                            Task {
                                resolving = true
                                place = await search.resolve(s)
                                resolving = false
                                if place != nil { search.query = ""; field = nil }
                            }
                        }
                    }
                    if search.suggestions.isEmpty || search.failed {
                        ForEach(search.offline) { c in
                            suggestionRow(title: c.name, subtitle: c.detail) {
                                place = PlaceSearch.place(from: c)
                                search.query = ""
                                field = nil
                            }
                        }
                    }
                }
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
            }

            DisclosureGroup("Advanced") {
                VStack(alignment: .leading, spacing: 12) {
                    Picker("Zodiac", selection: $ayanamsa) {
                        ForEach(AyanamsaOption.all) { Text($0.label).tag($0.id) }
                    }
                    Picker("Lunar nodes", selection: $nodeType) {
                        Text("Mean").tag("mean")
                        Text("True").tag("true")
                    }
                    if place != nil {
                        Stepper("UTC offset \(pySigned(offset))", value: Binding(
                            get: { offset }, set: { manualOffset = $0 }), in: -12...14, step: 0.25)
                        if manualOffset != nil {
                            Button("Use the place's own time zone") { manualOffset = nil }.font(.footnote)
                        }
                    }
                }
                .padding(.top, 8)
            }
            .tint(Theme.muted)
        }
    }

    private func suggestionRow(title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(Theme.ink)
                Text(subtitle).font(.caption).foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14).padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func selectedPlace(_ place: Place) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "mappin.circle.fill").font(.title2).foregroundStyle(Theme.matcha)
            VStack(alignment: .leading, spacing: 4) {
                Text(place.name).font(.headline)
                Text(String(format: "%.3f°, %.3f°", place.lat, place.lon)).font(.caption).foregroundStyle(Theme.muted)
                Text(offsetNote(place)).font(.caption).foregroundStyle(Theme.muted)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.matchaPale.opacity(0.45), in: RoundedRectangle(cornerRadius: 14))
    }

    private var footer: some View {
        HStack {
            if step > 0 {
                Button("Back") { step -= 1 }.buttonStyle(.bordered)
            }
            Spacer()
            if step < 2 {
                Button("Continue") { step += 1 }
                    .buttonStyle(.borderedProminent).foregroundStyle(Theme.onAccent)
                    .disabled(!canContinue)
            } else {
                Button {
                    Task { await finish() }
                } label: {
                    if saving { ProgressView().tint(Theme.onAccent) } else { Text(mode.editing == nil ? "Reveal the chart" : "Save") }
                }
                .buttonStyle(.borderedProminent).foregroundStyle(Theme.onAccent)
                .disabled(place == nil)
                .allowsHitTesting(!saving)
            }
        }
        .controlSize(.large)
        .padding(20)
    }

    // MARK: Logic

    private var isFirst: Bool { startedFirst ?? { if case .first = mode { true } else { false } }() }
    private var firstName: String { name.split(separator: " ").first.map(String.init) ?? "they" }
    private var canContinue: Bool { step != 0 || !name.trimmingCharacters(in: .whitespaces).isEmpty }
    private static var dateRange: ClosedRange<Date> {
        var calendar = Calendar(identifier: .gregorian)
        let today = calendar.dateComponents([.year, .month, .day], from: Date())
        calendar.timeZone = utc
        let end = calendar.date(from: DateComponents(year: today.year, month: today.month, day: today.day,
                                                     hour: 23, minute: 59, second: 59)) ?? Date()
        return Date(timeIntervalSince1970: -2_208_988_800)...min(end, latestBirth)
    }
    /// 31 December 2049: the last birth the bundled ephemeris can carry through a lifetime scan.
    private static let latestBirth: Date = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        return calendar.date(from: AstralEngine.lastSupportedBirth) ?? Date()
    }()

    private var components: DateComponents {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = Self.utc
        return cal.dateComponents([.year, .month, .day, .hour, .minute], from: birth)
    }

    private var offset: Double {
        if let manualOffset { return manualOffset }
        guard let place else { return 0 }
        let c = components
        return place.offset(year: c.year!, month: c.month!, day: c.day!, hour: c.hour!, minute: c.minute!)
    }

    private func offsetNote(_ place: Place) -> String {
        if manualOffset != nil { return "UTC\(pySigned(offset)), set by hand" }
        if let tz = place.timeZone {
            let c = components
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = tz
            let date = cal.date(from: c) ?? Date()
            let dst = tz.isDaylightSavingTime(for: date) ? ", daylight saving" : ""
            return "\(tz.identifier) · UTC\(pySigned(offset)) on that date\(dst)"
        }
        return "UTC\(pySigned(offset)) standard time. If daylight saving applied, adjust it under Advanced."
    }

    private func pySigned(_ x: Double) -> String {
        let body = x == x.rounded() ? String(Int(abs(x))) : String(format: "%g", abs(x))
        return (x < 0 ? "-" : "+") + body
    }

    private func setTime(hour: Int, minute: Int) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = Self.utc
        var c = components
        (c.hour, c.minute) = (hour, minute)
        birth = cal.date(from: c) ?? birth
    }

    private func load() {
        ayanamsa = model.prefs.defaultAyanamsa
        if case .add = mode { relation = .partner }
        guard let p = mode.editing else { return }
        name = p.name
        relation = p.relation
        accuracy = p.timeAccuracy == .rectified ? .exact : p.timeAccuracy
        ayanamsa = p.birth.ayanamsa
        nodeType = p.birth.nodeType
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = Self.utc
        birth = cal.date(from: DateComponents(year: p.birth.year, month: p.birth.month, day: p.birth.day,
                                              hour: p.birth.hour, minute: p.birth.minute)) ?? birth
        place = Place(name: p.birth.place, lat: p.birth.lat, lon: p.birth.lon, timeZone: nil,
                      standardOffset: p.birth.tzOffset)
    }

    private func finish() async {
        guard let place else { return }
        saving = true
        let c = components
        let details = BirthDetails(name: name.trimmingCharacters(in: .whitespaces), year: c.year!, month: c.month!,
                                   day: c.day!, hour: c.hour!, minute: c.minute!, lat: place.lat, lon: place.lon,
                                   tzOffset: offset, place: place.name, ayanamsa: ayanamsa, nodeType: nodeType)
        var profile = mode.editing ?? Profile(birth: details)
        profile.birth = details
        profile.relation = relation
        if mode.editing == nil || accuracy != .exact || profile.timeAccuracy != .rectified {
            profile.timeAccuracy = accuracy
        }
        // Adding a partner or friend shouldn't switch whose day the app is showing
        let activate = model.profiles.isEmpty || relation == .me || mode.editing?.id == model.active?.id
        let chart = await model.save(profile: profile, activate: activate)
        saving = false
        if mode.editing != nil {
            dismiss()
        } else {
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.6)) { revealed = (model.profile(profile.id) ?? profile, chart) }
        }
    }
}

/// Who is reading: a newcomer gets Simple, an astrologer Detailed. Changeable any time in Settings
/// or with the toggle on each chart screen.
private struct ReaderChoice: View {
    @Environment(AppModel.self) private var model
    private let options: [(ReadingDepth, String, String)] = [
        (.simple, "Show me what it means", "Plain readings, the essentials first. New to astrology? Start here."),
        (.detailed, "I read charts myself", "For astrologers and students: every number and its working, and the dashas on your calendar."),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(options, id: \.0) { depth, title, note in
                let chosen = model.depth == depth
                Button { model.prefs.readingDepth = depth } label: {
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(title).font(.headline).foregroundStyle(Theme.ink)
                            Text(note).font(.subheadline).foregroundStyle(Theme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: chosen ? "checkmark.circle.fill" : "circle")
                            .font(.title3).foregroundStyle(chosen ? Theme.matcha : Theme.faint)
                            .accessibilityHidden(true)
                    }
                    .padding(14)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(chosen ? Theme.matcha : Theme.border, lineWidth: chosen ? 2 : 1)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
            Text("You can change this any time in Settings.").font(.footnote).foregroundStyle(Theme.faint)
        }
        .sensoryFeedback(.selection, trigger: model.depth)
    }
}

/// The first run: one personal reveal, then straight into the real app. Ascendant, Moon and Sun arrive
/// one after another, said to be computed here; an uncertain birth time is named, not hidden.
struct RevealView: View {
    let profile: Profile
    let chart: Kundli
    let onFineTune: () -> Void
    /// Closes the reveal, optionally opening a root screen (Today or Chart).
    let onDone: (Destination?) -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 0
    @State private var strongest: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(profile.relation == .me ? "Your chart" : "\(profile.name)'s chart")
                    .font(.serif(.largeTitle, weight: .semibold))
                Text("Calculated on this device from NASA JPL's planetary data, in the Vedic (sidereal) zodiac. It's never sent to us.")
                    .font(.callout).foregroundStyle(Theme.muted)
                big(0, title: "Rising sign", sign: chart.ascendant.signIndex, name: chart.ascendant.sign,
                    detail: "\(chart.ascendant.nakshatra) nakshatra · how \(profile.relation == .me ? "you meet" : "they meet") the world")
                big(1, title: "Moon", sign: chart.planet("Moon").signIndex, name: chart.planet("Moon").sign,
                    detail: "\(chart.planet("Moon").nakshatra) · the mind and heart")
                big(2, title: "Sun", sign: chart.planet("Sun").signIndex, name: chart.planet("Sun").sign,
                    detail: "\(chart.signatures.zodiacShift.bodies["Sun"]?.tropicalSign ?? "") in Western astrology · the core self")
                if shown >= 4, let strongest {
                    Card {
                        Eyebrow("Strongest planet")
                        HStack {
                            PlanetGlyph(planet: strongest)
                            Text(strongest).font(.serif(.title2, weight: .semibold))
                        }
                        Text("Carries \(StrengthTables.themes[strongest] ?? "").").foregroundStyle(Theme.muted)
                    }
                    .transition(reduceMotion ? .identity : .move(edge: .bottom).combined(with: .opacity))
                    if profile.timeAccuracy.isUncertain {
                        Card {
                            Label("The birth time is \(profile.timeAccuracy.label.lowercased())", systemImage: "clock.badge.questionmark")
                                .font(.subheadline.weight(.semibold))
                            Text("The rising sign moves about one sign every two hours, so it's the part most sensitive to the time. The Moon and Sun are steadier.")
                                .font(.footnote).foregroundStyle(Theme.muted)
                            Button("See what depends on the birth time", action: onFineTune).font(.footnote.weight(.semibold))
                        }
                        .transition(reduceMotion ? .identity : .opacity)
                    }
                    VStack(spacing: 10) {
                        if profile.relation == .me {
                            Button { onDone(.today) } label: { Text("See today").frame(maxWidth: .infinity) }
                                .buttonStyle(.borderedProminent).foregroundStyle(Theme.onAccent)
                            Button { onDone(.chart) } label: { Text("Explore my chart").frame(maxWidth: .infinity) }
                                .buttonStyle(.bordered)
                        } else {
                            // Adding someone doesn't switch whose chart is shown, so no jump into Chart here.
                            Button { onDone(nil) } label: { Text("Done").frame(maxWidth: .infinity) }
                                .buttonStyle(.borderedProminent).foregroundStyle(Theme.onAccent)
                        }
                    }
                    .controlSize(.large)
                    .transition(reduceMotion ? .identity : .opacity)
                }
            }
            .padding(20)
        }
        .task(id: chart.birthInput) {
            let strength = await model.strength(for: chart)
            guard !Task.isCancelled else { return }
            strongest = strength.shadbala.planets.min { $0.rank < $1.rank }?.planet
        }
        .task {
            if reduceMotion { shown = 4; return }
            for i in 1...4 {
                guard (try? await Task.sleep(for: .milliseconds(450))) != nil else { return }
                if reduceMotion { shown = 4; return }
                withAnimation(.spring(duration: 0.6, bounce: 0.25)) { shown = i }
            }
        }
        .onChange(of: reduceMotion) { _, reduced in
            if reduced {
                var quiet = Transaction()
                quiet.disablesAnimations = true
                withTransaction(quiet) { shown = 4 }
            }
        }
    }

    private func big(_ index: Int, title: String, sign: Int, name: String, detail: String) -> some View {
        HStack(spacing: 16) {
            Text(Theme.signGlyphs[sign]).font(.system(size: 34)).foregroundStyle(Theme.gold)
                .frame(width: 60, height: 60).background(Theme.night, in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Eyebrow(title)
                Text(name).font(.serif(.title, weight: .semibold))
                Text(detail).font(.footnote).foregroundStyle(Theme.muted)
            }
            Spacer()
        }
        .padding(16)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20))
        .opacity(shown > index ? 1 : 0)
        .offset(y: shown > index || reduceMotion ? 0 : 24)
    }
}
