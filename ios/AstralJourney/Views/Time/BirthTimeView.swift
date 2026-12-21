import AstralEngine
import SwiftUI
import TipKit

/// Scrub the birth time and watch what changes: each factor is a lane, each change a boundary.
struct BirthTimeView: View {
    let chart: Kundli
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isSimple) private var simple
    @Environment(\.dynamicTypeSize) private var type
    @State private var window = 30
    @State private var sensitivity: Sensitivity?
    @State private var offset: Double = 0          // minutes from the recorded time
    @State private var baseline: [String: VargaChart]?
    @State private var shifted: [String: VargaChart]?
    @State private var saved = false

    private var profile: Profile? { model.active }
    private var birth: BirthDetails? { profile?.birth }

    private struct Request: Hashable {
        let birth: BirthDetails?
        let window: Int
        let clockRevision: Int
    }

    var body: some View {
        Screen(title: "Birth time", about: "Recorded times are often rounded. Drag the gold line to see what changes, and when.") {
            if let s = sensitivity {
                summary(s)
                if simple {
                    plainChanges(s)
                } else {
                    TipView(TimeRangeTip()).tipBackground(Theme.card)
                    scrubber(s)
                    diff(s)
                    miniCharts
                    useButton
                }
            } else {
                Placeholder(symbol: "clock.arrow.2.circlepath", title: "Testing every minute around your birth…")
            }
        }
        .task(id: Request(birth: birth, window: window, clockRevision: model.clockRevision)) { await load() }
        .task(id: Int(offset.rounded())) { await loadShifted() }
        .onAppear { if let a = profile?.timeAccuracy { window = a.scrubWindow } }
        .onChange(of: Int(offset.rounded())) { if offset.rounded() != 0 { TimeRangeTip().invalidate(reason: .actionPerformed) } }
    }

    // MARK: Loading

    private func load() async {
        guard let birth else { return }
        let w = window
        let result = await Task.detached { AstralEngine.sensitivity(birth, windowMinutes: w, at: AppClock.now) }.value
        guard !Task.isCancelled else { return }
        sensitivity = result
        if baseline == nil { baseline = await Task.detached { AstralEngine.vargas(birth) }.value }
        offset = max(-Double(w), min(Double(w), offset))
    }

    private func loadShifted() async {
        guard let birth else { return }
        let minutes = Int(offset.rounded())
        if minutes == 0 { shifted = nil; return }
        try? await Task.sleep(for: .milliseconds(60))  // coalesce fast drags
        if Task.isCancelled { return }
        let moved = birth.shifted(bySeconds: minutes * 60)
        shifted = await Task.detached { AstralEngine.vargas(moved) }.value
    }

    // MARK: Pieces

    private func summary(_ s: Sensitivity) -> some View {
        Card {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Eyebrow("Recorded time")
                    Text(s.recordedTime).font(.serif(.largeTitle, weight: .semibold))
                }
                Spacer()
                if let a = profile?.timeAccuracy { Chip(text: a.label, selected: a.isUncertain, color: Theme.warning) }
            }
            Text(s.headline).font(.subheadline)
            Text("Each minute moves your dashas \(String(format: "%.1f", s.dashaShiftDaysPerMinute)) days.")
                .font(.caption).foregroundStyle(Theme.muted)
            windowPicker
        }
    }

    /// Segments read at default sizes; at the largest text sizes they would truncate, so a menu.
    @ViewBuilder private var windowPicker: some View {
        let picker = Picker("Window", selection: Binding(get: { window }, set: {
            window = $0
            TimeRangeTip().invalidate(reason: .actionPerformed)
        })) {
            ForEach([15, 30, 60, 120], id: \.self) { Text("±\($0) min").tag($0) }
        }
        if type.isAccessibilitySize {
            HStack {
                Text("Window").font(.subheadline)
                Spacer()
                picker.pickerStyle(.menu)
            }
        } else {
            picker.pickerStyle(.segmented)
        }
    }

    private func handleTime(_ s: Sensitivity) -> String {
        guard let birth else { return s.recordedTime }
        return birth.shifted(bySeconds: Int(offset.rounded()) * 60).localDateTime.hhmm
    }

    private func value(_ f: Sensitivity.Factor, at minutes: Double) -> String {
        f.segments.first { $0.from <= minutes && minutes <= $0.to }?.value ?? f.value
    }

    private func scrubber(_ s: Sensitivity) -> some View {
        let changedKey = s.factors.map { value($0, at: offset.rounded()) }.joined(separator: "|")
        return Card {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    scrubTime(s)
                    Spacer()
                    nudges
                }
                VStack(alignment: .leading, spacing: 8) {
                    scrubTime(s)
                    nudges
                }
            }

            Lanes(sensitivity: s, offset: $offset, value: value)
                .sensoryFeedback(.selection, trigger: changedKey)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Birth time scrubber")
                .accessibilityValue("\(handleTime(s)), \(Int(offset.rounded())) minutes from recorded")
                .accessibilityAdjustableAction { direction in
                    nudge(direction == .increment ? 1 : -1)
                }

            ViewThatFits(in: .horizontal) {
                HStack {
                    Text("−\(s.windowMinutes) min").font(.caption2).foregroundStyle(Theme.faint).fixedSize()
                    Spacer()
                    backButton(s).fixedSize()
                    Spacer()
                    Text("+\(s.windowMinutes) min").font(.caption2).foregroundStyle(Theme.faint).fixedSize()
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("−\(s.windowMinutes) min")
                        Spacer()
                        Text("+\(s.windowMinutes) min")
                    }
                    .font(.caption2).foregroundStyle(Theme.faint)
                    backButton(s)
                }
            }
        }
    }

    private func scrubTime(_ s: Sensitivity) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(handleTime(s)).font(.system(size: 44, weight: .semibold, design: .serif)).monospacedDigit()
                .contentTransition(reduceMotion ? .identity : .numericText(value: offset))
                .fixedSize()
            Text(offset.rounded() == 0 ? "as recorded" : String(format: "%+d min", Int(offset.rounded())))
                .font(.subheadline).foregroundStyle(Theme.muted)
                .fixedSize()
        }
    }

    private var nudges: some View {
        HStack(spacing: 4) {
            Button { nudge(-1) } label: { Label("One minute earlier", systemImage: "minus") }
            Button { nudge(1) } label: { Label("One minute later", systemImage: "plus") }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.bordered)
        .buttonRepeatBehavior(.enabled)
    }

    private func backButton(_ s: Sensitivity) -> some View {
        Button("Back to \(s.recordedTime)") { withAnimation(reduceMotion ? nil : .snappy) { offset = 0 } }
            .font(.caption).disabled(offset.rounded() == 0)
    }

    private func nudge(_ minutes: Double) {
        let limit = Double(sensitivity?.windowMinutes ?? window)
        withAnimation(reduceMotion ? nil : .snappy) { offset = max(-limit, min(limit, offset.rounded() + minutes)) }
    }

    /// Simple: only what could change within the chosen window, in plain words.
    private func plainChanges(_ s: Sensitivity) -> some View {
        let moving = s.factors.filter { $0.changes > 0 }
        return Card {
            CardHeader(title: moving.isEmpty ? "Nothing changes" : "What could change", kicker: "Within ±\(window) min")
            if moving.isEmpty {
                Text("Everything here holds if the time is off by up to \(window) minutes either way.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(moving) { f in
                VStack(alignment: .leading, spacing: 2) {
                    Text(f.label).font(.subheadline.weight(.semibold))
                    Text(f.stableMinutes < 2 ? "Changes if the time is off by a minute or so."
                         : "Changes if the time is off by about \(Int(f.stableMinutes)) minutes.")
                        .font(.caption).foregroundStyle(Theme.ink)
                    Text(f.meaning.prefix(1).uppercased() + f.meaning.dropFirst() + ".").font(.caption).foregroundStyle(Theme.muted)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func diff(_ s: Sensitivity) -> some View {
        let changes = s.factors.filter { value($0, at: offset.rounded()) != $0.value }
        return Card {
            CardHeader(title: offset.rounded() == 0 ? "What holds" : "At \(handleTime(s))", kicker: "\(changes.count) of \(s.factors.count) change")
            if changes.isEmpty {
                ForEach(s.factors) { f in
                    let held = VStack(alignment: type.isAccessibilitySize ? .leading : .trailing, spacing: 1) {
                        Text(f.value).font(.subheadline.weight(.semibold))
                        Text(f.band.name).font(.caption2).foregroundStyle(bandColor(f.band.name))
                    }
                    Group {
                        if type.isAccessibilitySize {
                            VStack(alignment: .leading, spacing: 2) { Text(f.label).font(.subheadline); held }
                        } else {
                            HStack(alignment: .top) { Text(f.label).font(.subheadline); Spacer(); held }
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
                }
            } else {
                ForEach(changes) { f in
                    VStack(alignment: .leading, spacing: 3) {
                        let change = HStack {
                            Text(f.value).foregroundStyle(Theme.muted).strikethrough()
                            Image(systemName: "arrow.right").font(.caption).accessibilityLabel("becomes")
                            Text(value(f, at: offset.rounded())).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.gold)
                        }
                        ViewThatFits(in: .horizontal) {
                            HStack {
                                Text(f.label).font(.subheadline.weight(.semibold))
                                Spacer()
                                change.fixedSize()
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(f.label).font(.subheadline.weight(.semibold))
                                change
                            }
                        }
                        Text(f.meaning.prefix(1).uppercased() + f.meaning.dropFirst()).font(.caption).foregroundStyle(Theme.muted)
                    }
                }
            }
        }
    }

    private func bandColor(_ name: String) -> Color {
        switch name {
        case "solid": Theme.success
        case "steady": Theme.matcha
        case "sensitive": Theme.warning
        default: Theme.danger
        }
    }

    @ViewBuilder private var miniCharts: some View {
        if let base = baseline {
            let now = shifted ?? base
            let changed = Set(["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu"].filter {
                now["D9"]?.placements[$0]?.house != base["D9"]?.placements[$0]?.house
            })
            Card {
                CardHeader(title: "The charts at this time", kicker: "D1 · D9")
                HStack(alignment: .top, spacing: 12) {
                    ForEach(["D1", "D9"], id: \.self) { code in
                        if let v = now[code] {
                            VStack(spacing: 4) {
                                ChartDiagram(chart: v, style: model.prefs.chartStyle, highlight: code == "D9" ? changed : [])
                                Text("\(code) · \(v.ascendantSign) rising").font(.caption)
                                    .foregroundStyle(v.ascendantSignIndex == base[code]?.ascendantSignIndex ? Theme.muted : Theme.gold)
                            }
                        }
                    }
                }
                .animation(reduceMotion ? nil : .snappy, value: shifted?["D9"]?.ascendantSignIndex)
            }
        }
    }

    @ViewBuilder private var useButton: some View {
        if let profile, let s = sensitivity, offset.rounded() != 0 {
            Button {
                Task {
                    var p = profile
                    p.birth = profile.birth.shifted(bySeconds: Int(offset.rounded()) * 60)
                    p.timeAccuracy = .rectified
                    await model.save(profile: p)
                    saved = true
                    offset = 0
                    baseline = nil
                    await load()
                }
            } label: {
                Label("Use \(handleTime(s)) as the birth time", systemImage: "checkmark.circle").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).foregroundStyle(Theme.onAccent)
            .controlSize(.large)
        } else if saved {
            Label("Birth time updated", systemImage: "checkmark.seal.fill")
                .font(.subheadline).foregroundStyle(Theme.success)
        }
    }
}

/// One lane per factor, its name and the value at the tested time on a line of their own above
/// it, so nothing truncates and nothing sits under the line. A draggable gold line marks the time
/// being tested; it runs behind each value written in a lane, so the line never cuts through a word.
private struct Lanes: View {
    let sensitivity: Sensitivity
    @Binding var offset: Double
    let value: (Sensitivity.Factor, Double) -> String
    @State private var width: CGFloat = 0
    @ScaledMetric(relativeTo: .caption2) private var laneHeight = 24.0

    private static let palette: [Color] = [
        Color(light: 0xDCE5D5, dark: 0x2F3D32), Color(light: 0xEADFC9, dark: 0x453C2B),
        Color(light: 0xD8E2EA, dark: 0x2B3844), Color(light: 0xEAD7DE, dark: 0x45303A),
        Color(light: 0xE2DCEC, dark: 0x3A3346), Color(light: 0xE8E1D2, dark: 0x3C382D),
    ]

    private var window: Double { Double(sensitivity.windowMinutes) }

    private func move(to x: CGFloat) {
        guard width > 0 else { return }
        let m = (Double(x) / Double(width)) * 2 * window - window
        offset = max(-window, min(window, m.rounded()))
    }

    private func x(_ minutes: Double) -> CGFloat { CGFloat((minutes + window) / (2 * window)) * width }

    private func color(_ value: String) -> Color {
        Self.palette[value.unicodeScalars.reduce(0) { $0 + Int($1.value) } % Self.palette.count]
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            rows(words: false)
            // Recorded time
            Rectangle().fill(Theme.ink.opacity(0.35)).frame(width: 1)
                .frame(maxHeight: .infinity).offset(x: x(0))
            // The handle's line
            Rectangle().fill(Theme.gold).frame(width: 2.5)
                .frame(maxHeight: .infinity)
                .offset(x: x(offset) - 1.25)
                .shadow(color: Theme.gold.opacity(0.5), radius: 4)
            // Above the line: each lane's words, on their own background.
            rows(words: true)
            // The handle's knob, above everything.
            Circle().fill(Theme.gold).frame(width: 14, height: 14)
                .shadow(color: Theme.gold.opacity(0.5), radius: 4)
                .offset(x: x(offset) - 7, y: -8)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .contentShape(Rectangle())
        .onTapGesture { location in move(to: location.x) }
        .simultaneousGesture(DragGesture(minimumDistance: 6).onChanged { g in
            // Horizontal drags move the line; vertical ones scroll the page
            guard abs(g.translation.width) > abs(g.translation.height) else { return }
            move(to: g.location.x)
        })
        .padding(.top, 8)
    }

    /// The same rows twice: once for the fills, once for the words, with the handle between.
    private func rows(words: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(sensitivity.factors) { f in
                VStack(alignment: .leading, spacing: 3) {
                    header(f).opacity(words ? 1 : 0)
                    ZStack(alignment: .leading) {
                        ForEach(Array(f.segments.enumerated()), id: \.offset) { _, seg in
                            segment(seg, words: words)
                        }
                    }
                    .frame(width: max(0, width), height: laneHeight, alignment: .leading)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func header(_ f: Sensitivity.Factor) -> some View {
        let now = value(f, offset.rounded())
        let moved = now != f.value
        let name = Text(f.label.components(separatedBy: " (")[0]).foregroundStyle(Theme.muted)
            .padding(.trailing, 3).background(Theme.card)
        let shown = Text(now).fontWeight(.semibold).foregroundStyle(moved ? Theme.gold : Theme.ink)
            .padding(.leading, 3).background(Theme.card)
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                name.fixedSize()
                Spacer(minLength: 8)
                shown.fixedSize()
            }
            VStack(alignment: .leading, spacing: 1) { name; shown }
        }
        .font(.caption)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func segment(_ seg: Sensitivity.Segment, words: Bool) -> some View {
        let x0 = x(seg.from), x1 = x(seg.to)
        let active = seg.from <= offset && offset <= seg.to
        let w = max(1, x1 - x0 - 1.5)
        if words {
            // A word only where it fits whole; the value at the line is always in the header.
            ViewThatFits(in: .horizontal) {
                Text(seg.value).font(.caption2.weight(active ? .semibold : .regular))
                    .lineLimit(1).fixedSize()
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 3)
                    .background(color(seg.value), in: RoundedRectangle(cornerRadius: 3))
                Color.clear.frame(width: 0)
            }
            .frame(width: max(0, w - 6))
            .frame(width: w)
            .offset(x: x0)
        } else {
            RoundedRectangle(cornerRadius: 6)
                .fill(color(seg.value))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(active ? Theme.gold : .clear, lineWidth: 1.5))
                .frame(width: w, height: laneHeight)
                .offset(x: x0)
        }
    }
}
