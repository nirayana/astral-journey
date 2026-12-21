import AstralEngine
import SwiftUI
import TipKit

struct BlueprintView: View {
    let chart: Kundli
    @Environment(AppModel.self) private var model
    @State private var lens = Lens.planets
    @Environment(\.isSimple) private var simple

    enum Lens { case planets, houses }

    @State private var strength: (Shadbala, HouseStrength)?

    var body: some View {
        // Wide: the picker and what it ranks on the left, the planets' roles and elements on the right.
        Screen(title: "Strength", maxWidth: 1240) { Columns {
            Picker("Strength", selection: $lens) {
                Text("Planets").tag(Lens.planets)
                Text("Houses").tag(Lens.houses)
            }
            .pickerStyle(.segmented)
            if let (shadbala, houses) = strength {
                if lens == .planets {
                    StrengthSection(shadbala: shadbala, roles: houses.roles,
                                    tones: Dictionary(uniqueKeysWithValues: shadbala.planets.map { r in
                                        (r.planet, planetTone(chart.planet(r.planet), role: houses.roles.first { $0.planet == r.planet }, chart: chart))
                                    }))
                } else {
                    HousesSection(houses: houses)
                }
            } else {
                ProgressView().frame(maxWidth: .infinity, minHeight: 120)
            }
        } trailing: {
            InnerCouncil(chart: chart)
            if !simple { ElementalGeometryCard(chart: chart) }
        } }
        .task(id: chart.birthInput) {
            let result = await model.strength(for: chart)
            guard !Task.isCancelled else { return }
            strength = (result.shadbala, result.houses)
        }
    }
}

private struct InnerCouncil: View {
    let chart: Kundli
    @ScaledMetric(relativeTo: .body) private var tileWidth = 160.0
    @State private var width: CGFloat = 0

    var body: some View {
        let ak = chart.jaiminiKarakas.atmakaraka
        let mask = tile("The mask", chart.ascendant.sign, "Ascendant · \(chart.ascendant.dms)",
                        "How you meet the world. Lord \(chart.ascendant.signLord).", "Ascendant")
        let core = tile("The core", chart.planet("Sun").sign, "Sun · house \(chart.planet("Sun").house)",
                        "Vitality, will and purpose.", "Sun")
        let sanctuary = tile("The sanctuary", chart.planet("Moon").sign, "Moon · \(chart.planet("Moon").nakshatra)",
                             "Your inner world and what makes you feel safe.", "Moon")
        let soul = tile("Soul planet", ak.planet, "Atmakaraka · \(ak.sign)", ak.meaning ?? "", ak.planet)
        // Four across, two by two, or one column, by the width this view actually gets (half the
        // Duo, a phone, an iPad): tiles never narrower than a readable minimum, and always an even
        // split. Tiles in a row share one height, so the row reads as a set.
        let columns = width >= tileWidth * 4 + 36 ? 4 : width >= tileWidth * 2 + 12 ? 2 : 1
        Group {
            switch columns {
            case 4:
                HStack(alignment: .top, spacing: 12) { mask; core; sanctuary; soul }.fixedSize(horizontal: false, vertical: true)
            case 2:
                VStack(spacing: 12) {
                    HStack(alignment: .top, spacing: 12) { mask; core }.fixedSize(horizontal: false, vertical: true)
                    HStack(alignment: .top, spacing: 12) { sanctuary; soul }.fixedSize(horizontal: false, vertical: true)
                }
            default:
                VStack(spacing: 12) { mask; core; sanctuary; soul }
            }
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private func tile(_ eyebrow: String, _ title: String, _ sub: String, _ body: String, _ planet: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Eyebrow(eyebrow)
                Spacer()
                PlanetGlyph(planet: planet, size: 26)
            }
            Text(title).font(.serif(.title2, weight: .semibold))
            Text(sub).font(.caption).foregroundStyle(Theme.muted)
            Text(body).font(.footnote).foregroundStyle(Theme.ink.opacity(0.8)).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// Shadbala: each planet against its own required strength, with the six sources on tap.
struct StrengthSection: View {
    let shadbala: Shadbala
    var roles: [HouseStrength.Role] = []
    var tones: [String: String] = [:]
    @State private var open: String?
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isSimple) private var simple
    /// One column for "7 ● Mercury", the longest name, so all seven bars start at the same edge.
    @ScaledMetric(relativeTo: .subheadline) private var nameColumn = 112.0

    static let sources: [(key: String, label: String, typical: Double)] = [
        ("sthana", "Position", 300), ("dig", "Direction", 60), ("kala", "Time", 300),
        ("chesta", "Motion", 60), ("naisargika", "Nature", 60), ("drik", "Aspects", 30),
    ]

    var body: some View {
        let ranked = shadbala.planets.sorted { $0.rank < $1.rank }
        VStack(spacing: 12) {
            if type.isAccessibilitySize {
                VStack(spacing: 12) {
                    tile(ranked.first!, strong: true)
                    tile(ranked.last!, strong: false)
                }
            } else {
                HStack(alignment: .top, spacing: 12) {
                    tile(ranked.first!, strong: true)
                    tile(ranked.last!, strong: false)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            Card {
                CardHeader(title: "All seven, against their need", kicker: simple ? nil : "Tap for why")
                ForEach(ranked) { r in
                    VStack(alignment: .leading, spacing: 8) {
                        if simple {
                            // Simple: the bar, the number and what it means; the working is in Detailed.
                            rowLabel(r)
                                .accessibilityElement(children: .combine)
                                .accessibilityLabel("\(r.planet), rank \(r.rank) of 7, \(String(format: "%.2f", r.ratio)) times, \(StrengthWords.fromMinimum(r.ratio))")
                        } else {
                            Button {
                                withAnimation(reduceMotion ? nil : .snappy) { open = open == r.planet ? nil : r.planet }
                            } label: { rowLabel(r) }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(r.planet), rank \(r.rank) of 7, \(String(format: "%.2f", r.ratio)) times, \(StrengthWords.fromMinimum(r.ratio))")
                            .accessibilityHint(open == r.planet ? "Hides the six strength sources" : "Shows the six strength sources")
                        }
                        // What the number means comes first, then (in Detailed) the planet's tone.
                        Text([StrengthWords.fromMinimum(r.ratio), simple ? nil : tones[r.planet]].compactMap { $0 }.joined(separator: " · "))
                            .font(.caption2).foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                        if open == r.planet && !simple { detail(r).transition(.opacity) }
                    }
                }
                if let top = ranked.first {
                    Text("1.00× is what each planet needs: its own classical minimum, from BPHS. \(top.planet), at \(String(format: "%.2f×", top.ratio)), is \(StrengthWords.fromMinimum(top.ratio)). Strength measures force, not luck or the chance of an outcome.")
                        .font(.caption).foregroundStyle(Theme.faint)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder private func rowLabel(_ r: Shadbala.Planet) -> some View {
        if type.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 10) {
                rankingLabel(r)
                ratioLabel(r)
                RatioBar(ratio: r.ratio, color: Theme.planet(r.planet).opacity(0.75))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        } else {
            HStack(spacing: 10) {
                rankingLabel(r).frame(width: nameColumn, alignment: .leading)
                RatioBar(ratio: r.ratio, color: Theme.planet(r.planet).opacity(0.75))
                ratioLabel(r)
            }
            .contentShape(Rectangle())
        }
    }

    private func rankingLabel(_ r: Shadbala.Planet) -> some View {
        HStack(spacing: 8) {
            Text("\(r.rank)").font(.caption.monospacedDigit()).foregroundStyle(Theme.faint)
            Circle().fill(Theme.planet(r.planet)).frame(width: 9, height: 9).accessibilityHidden(true)
            Text(r.planet).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private func ratioLabel(_ r: Shadbala.Planet) -> some View {
        Text(String(format: "%.2f×", r.ratio)).font(.serif(.body, weight: .semibold)).monospacedDigit()
            .contentTransition(reduceMotion ? .identity : .numericText())
            .animation(reduceMotion ? nil : .snappy, value: r.ratio)
            .foregroundStyle((r.ratio * 100).rounded() < 100 ? Theme.danger : Theme.ink)
            .fixedSize(horizontal: true, vertical: false)
    }

    private func value(_ r: Shadbala.Planet, _ key: String) -> Double {
        switch key {
        case "sthana": r.sthana
        case "dig": r.dig
        case "kala": r.kala
        case "chesta": r.chesta
        case "naisargika": r.naisargika
        default: r.drik
        }
    }

    private func note(_ r: Shadbala.Planet, _ key: String) -> String {
        func parts(_ keys: [(String, String)]) -> String {
            keys.compactMap { k, label in
                let v = r.parts[k] ?? 0
                return abs(v) >= 0.5 ? "\(label) \(Int(v.rounded()))" : nil
            }.joined(separator: " · ")
        }
        switch key {
        case "sthana":
            return parts([("uchcha", "exaltation"), ("saptavargaja", "vargas"), ("ojayugma", "odd-even"),
                          ("kendradi", "house"), ("drekkana", "decanate")])
        case "kala":
            return parts([("nathonnata", "day-night"), ("paksha", "moon phase"), ("tribhaga", "third of day"),
                          ("abda", "year"), ("masa", "month"), ("vara", "weekday"), ("hora", "hour"),
                          ("ayana", "declination"), ("yuddha", "war")])
        default:
            return ""
        }
    }

    private func detail(_ r: Shadbala.Planet) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let role = roles.first(where: { $0.planet == r.planet }) {
                Text("\(role.role) · rules the \(role.owns.map(ordinal).formatted(.list(type: .and)))")
                    .font(.caption.weight(.semibold)).foregroundStyle(Theme.matchaDark)
            }
            Text(String(format: "%.2f of %.1f rupas needed", r.rupas, r.required))
                .font(.caption).foregroundStyle(Theme.muted)
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 6) {
                ForEach(Self.sources, id: \.key) { s in
                    if type.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(s.label).font(.caption.weight(.medium))
                            sourceValue(r, s.key)
                            if !note(r, s.key).isEmpty {
                                Text(note(r, s.key)).font(.caption).foregroundStyle(Theme.muted)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .gridCellColumns(3)
                    } else {
                        GridRow(alignment: .firstTextBaseline) {
                            Text(s.label).font(.caption.weight(.medium))
                            sourceValue(r, s.key)
                            Text(note(r, s.key)).font(.caption).foregroundStyle(Theme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
        .padding(.leading, type.isAccessibilitySize ? 0 : 24)
    }

    private func sourceValue(_ r: Shadbala.Planet, _ key: String) -> some View {
        Text(String(format: "%.0f", value(r, key)))
            .font(.caption.monospacedDigit().weight(.semibold))
            .foregroundStyle(value(r, key) < 0 ? Theme.danger : Theme.ink)
    }

    /// The two sources furthest above (or below) what is typical.
    private func why(_ r: Shadbala.Planet, strong: Bool) -> [String] {
        let scored = Self.sources.filter { $0.key != "naisargika" }.map { ($0.label, value(r, $0.key) / $0.typical) }
        let picked = scored.sorted { strong ? $0.1 > $1.1 : $0.1 < $1.1 }.prefix(2)
        return picked.map { (strong ? "Strong in " : "Low in ") + $0.0.lowercased() }
    }

    private func tile(_ r: Shadbala.Planet, strong: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if type.isAccessibilitySize {
                Eyebrow(strong ? "Strongest" : "Lowest here")
                Text(String(format: "%.2f×", r.ratio)).font(.serif(.title, weight: .semibold))
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .animation(reduceMotion ? nil : .snappy, value: r.ratio)
            } else {
                HStack(alignment: .firstTextBaseline) {
                    Eyebrow(strong ? "Strongest" : "Lowest here")
                    Spacer(minLength: 4)
                    Text(String(format: "%.2f×", r.ratio)).font(.serif(.title2, weight: .semibold))
                        .contentTransition(reduceMotion ? .identity : .numericText())
                        .animation(reduceMotion ? nil : .snappy, value: r.ratio)
                }
            }
            HStack(spacing: 10) {
                PlanetGlyph(planet: r.planet, size: 34)
                Text(r.planet).font(.serif(.title2, weight: .semibold))
            }
            Text(StrengthWords.fromMinimum(r.ratio)).font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            if let role = roles.first(where: { $0.planet == r.planet }), role.role == "Lagna lord" || role.role == "Yogakaraka" {
                Text("Your \(role.role.lowercased())").font(.caption.weight(.semibold)).foregroundStyle(Theme.matchaDark)
            }
            Text((strong ? "Carries " : "Tender around ") + (StrengthTables.themes[r.planet] ?? "") + ".")
                .font(.footnote).foregroundStyle(Theme.ink.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
            ForEach(why(r, strong: strong), id: \.self) { w in
                Text(w).font(.caption2).padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Theme.secondary, in: Capsule())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(14)
        .background(
            LinearGradient(colors: [strong ? Theme.matchaPale.opacity(0.7) : Theme.goldSoft.opacity(0.45), Theme.card],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// A ratio on a 0 to 2 scale with a tick at 1, the strength a planet needs.
struct RatioBar: View {
    let ratio: Double
    let color: Color

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.secondary)
                Capsule().fill(color).frame(width: g.size.width * min(1, max(0.02, ratio / 2)))
                Rectangle().fill(Theme.ink.opacity(0.35)).frame(width: 1.5, height: 12).offset(x: g.size.width / 2)
            }
        }
        .frame(height: 8)
    }
}

/// Share a ready-made prompt with Claude, ChatGPT, Gemini or Perplexity. No remedies, just the reading.
/// The preview shows, and lets you edit, exactly the text that leaves the phone.
struct AskAssistant: View {
    let chart: Kundli
    @Environment(AppModel.self) private var model
    @State private var copied = false
    @State private var previewing = false
    @State private var prompt = ""

    private struct PromptKey: Hashable {
        let birth: BirthInput
        let accuracy: TimeAccuracy?
    }

    @ViewBuilder private var shareButtons: some View {
        ShareLink(item: prompt) { Label("Share prompt", systemImage: "square.and.arrow.up") }
            .buttonStyle(.borderedProminent).foregroundStyle(Theme.onAccent)
        Button {
            UIPasteboard.general.string = prompt
            copied = true
        } label: { Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc") }
            .buttonStyle(.bordered)
    }

    var body: some View {
        Card {
            CardHeader(title: "Ask your AI", kicker: "No remedies")
            Text("Your chart, ready for Claude, ChatGPT, Gemini or Perplexity.")
                .font(.subheadline).foregroundStyle(Theme.muted)
            // Side by side where they fit; stacked at the largest text sizes.
            ViewThatFits(in: .horizontal) {
                HStack { shareButtons }
                VStack(alignment: .leading) { shareButtons }
            }
            .sensoryFeedback(.success, trigger: copied)
            .disabled(prompt.isEmpty)
            Button {
                SharePreviewTip().invalidate(reason: .actionPerformed)
                previewing = true
            } label: {
                Label("See exactly what's shared", systemImage: "eye").font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.borderless)
            .disabled(prompt.isEmpty)
            TipView(SharePreviewTip(), arrowEdge: .top).tipBackground(Theme.sunken)
        }
        .sheet(isPresented: $previewing) { PromptPreview(text: prompt) }
        .task(id: PromptKey(birth: chart.birthInput, accuracy: model.active?.timeAccuracy)) {
            prompt = ""
            copied = false
            let accuracy = model.active?.timeAccuracy
            let strength = await model.strength(for: chart)
            guard !Task.isCancelled else { return }
            prompt = AIContext.readingPrompt(chart, accuracy: accuracy, strength: strength)
        }
    }
}

/// The prompt as it will leave the phone, editable before it goes.
private struct PromptPreview: View {
    @State var text: String
    @State private var copied = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("This is everything that will be shared. Nothing else leaves your phone, and you choose the app. Edit anything you'd rather keep.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                TextEditor(text: $text)
                    .font(.callout)
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .background(Theme.sunken, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.border))
            }
            .padding()
            .background(Theme.background)
            .navigationTitle("What's shared")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItemGroup(placement: .bottomBar) {
                    Button {
                        UIPasteboard.general.string = text
                        copied = true
                    } label: { Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc") }
                    Spacer()
                    ShareLink(item: text) { Label("Share", systemImage: "square.and.arrow.up") }
                }
            }
            .sensoryFeedback(.success, trigger: copied)
        }
    }
}

private struct ElementalGeometryCard: View {
    let chart: Kundli
    private let elements = ["Fire", "Earth", "Air", "Water"]
    private let modalities = [("Cardinal", "Cardinal"), ("Fixed", "Fixed"), ("Mutable", "Dual")]
    private let bodies = ["Ascendant", "Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu"]

    var body: some View {
        let geo = chart.elementalGeometry
        var bySign = Array(repeating: [String](), count: 12)
        for b in bodies {
            let s = b == "Ascendant" ? chart.ascendant.signIndex : chart.planet(b).signIndex
            bySign[s].append(b)
        }
        return Card {
            CardHeader(title: "Elemental geometry", kicker: "\(geo.dominantElement) leads")
            Text(geo.dominantInsight).font(.subheadline).foregroundStyle(Theme.muted)
            Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                GridRow {
                    Text("")
                    ForEach(modalities, id: \.0) { Text($0.0).font(.caption2.weight(.semibold)).foregroundStyle(Theme.muted) }
                }
                ForEach(elements.indices, id: \.self) { e in
                    GridRow {
                        VStack(alignment: .leading) {
                            Text(elements[e]).font(.caption.weight(.semibold))
                            Text("\(geo.elements[elements[e]] ?? 0)").font(.caption2).foregroundStyle(Theme.muted)
                        }
                        ForEach(0..<3, id: \.self) { m in
                            // The sign with this element and modality
                            let sign = (0..<12).first { $0 % 4 == e && $0 % 3 == m }!
                            VStack(spacing: 3) {
                                Text("\(Theme.signGlyphs[sign]) \(Zodiac.signs[sign])").font(.caption2).foregroundStyle(Theme.muted)
                                // A crowded sign overlaps its glyphs, so five fit a phone's cell.
                                HStack(spacing: bySign[sign].count > 3 ? -5 : 2) {
                                    ForEach(bySign[sign], id: \.self) { PlanetGlyph(planet: $0, size: 18) }
                                }
                                .frame(minHeight: 18)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(6)
                            .background(Theme.sunken, in: RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }
            }
            HStack {
                ForEach(modalities, id: \.0) { name, key in
                    Text("\(name) \(geo.modalities[key] ?? 0)").font(.caption).foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

/// The four aims of life from Ashtakavarga points. Shown with the Ashtakavarga, in Birth panchang.
struct PillarsCard: View {
    let pillars: Purusharthas
    var body: some View {
        Card {
            CardHeader(title: "The four aims of life", kicker: "337 Ashtakavarga points")
            ForEach(pillars.all, id: \.name) { p in
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(p.name).font(.headline)
                        Text(p.title).font(.caption).foregroundStyle(Theme.muted)
                        Spacer()
                        Text("\(p.points)").font(.serif(.body, weight: .semibold))
                    }
                    Meter(value: Double(p.points) / 110, color: Theme.matcha)
                        .overlay {
                            // An even share of the 337 points
                            GeometryReader { geo in
                                Rectangle().fill(Theme.ink.opacity(0.55)).frame(width: 1.5, height: 14)
                                    .position(x: geo.size.width * 84.25 / 110, y: geo.size.height / 2)
                            }
                        }
                    Text("\(p.status). \(p.insight)").font(.caption).foregroundStyle(Theme.muted)
                }
            }
            Text("Tick: an even share").font(.caption2).foregroundStyle(Theme.faint)
        }
    }
}
