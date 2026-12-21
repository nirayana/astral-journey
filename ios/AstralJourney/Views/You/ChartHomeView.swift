import AstralEngine
import SwiftUI
import TipKit

/// The Chart tab: the chart summarised first, then every chart tool one tap away. There are no menu
/// pages; each row names where it goes and what it shows.
struct ChartHomeView: View {
    let chart: Kundli
    @Environment(AppModel.self) private var model
    @State private var focus: String?
    @State private var strongest: Shadbala.Planet?
    /// True in the Chart tab's split view, where tools open in the other pane. (The split view's
    /// first column reports a compact size class, so that can't tell us.)
    @Environment(\.hasChartPane) private var hasPane
    @Environment(\.isSimple) private var simple
    @State private var allTools = false
    /// The division the full-screen chart shows; it opens on D1.
    @State private var canvasCode = "D1"

    var body: some View {
        Screen(title: "Chart", about: "Your birth chart, summarised. Every section opens its full working.", glossary: true) {
            summary
            preview
            if let run = chart.dashas.currentRunning { period(run) }
            if simple {
                // The tools a newcomer can read without study; everything else is one row away.
                group("Read your chart", [.explained, .blueprint].map(row))
                group("Your life's periods", [row(.dashas)])
                group("Check and compare", (timeUncertain ? [Destination.birthTime, .synastry] : [.synastry]).map(row))
                allToolsCard
            } else {
                group("Study", [.explained, .charts, .blueprint, .panchang].map(row))
                group("Your life's periods", [row(.dashas)])
                group("Check and compare", [.birthTime, .synastry].map(row))
            }
            AskSkyCard(chart: chart)
            AskAssistant(chart: chart)
        }
        // Beside a tool, a large title like the tool's, so the two panes read as a pair.
        .navigationBarTitleDisplayMode(hasPane ? .large : .automatic)
        // Where there's room, the chart and the other pane agree: a planet open there is lit here.
        .onChange(of: model.chartPane, initial: true) { _, pane in
            guard hasPane else { return }
            if case .planet(let p) = pane { focus = p } else { focus = nil }
        }
        .task(id: chart.birthInput) {
            let result = await model.strength(for: chart)
            guard !Task.isCancelled else { return }
            strongest = result.shadbala.planets.max { $0.ratio < $1.ratio }
        }
    }

    /// Each tool's name and what it shows.
    private static let names: [Destination: (String, String)] = [
        .explained: ("Your chart, explained", "Self, work, relationships, resources and this chapter, in plain words"),
        .charts: ("Charts · 16 divisions", "Every varga, North or South style"),
        .blueprint: ("Strength", "Planet and house strength, with the reasons"),
        .panchang: ("Birth panchang", "The five limbs of your birth day, and Ashtakavarga"),
        .dashas: ("Dashas", "Every chapter and sub-chapter"),
        .birthTime: ("Birth time", "See what changes if the recorded time does"),
        .synastry: ("Compare charts", "Guna Milan, and beyond the score"),
    ]

    /// A tool's row. The Strength line carries the strongest planet once it's known.
    private func row(_ d: Destination) -> (Destination, String, String) {
        let n = Self.names[d]!
        if d == .blueprint, let strongest {
            return (d, n.0, "\(strongest.planet) is strongest, \(StrengthWords.fromMinimum(strongest.ratio))")
        }
        return (d, n.0, n.1)
    }

    private var timeUncertain: Bool { model.active?.timeAccuracy.isUncertain == true }

    /// The tools Simple doesn't list, one row away and never locked.
    private var hiddenTools: [Destination] {
        [.charts, .panchang] + (timeUncertain ? [] : [.birthTime])
    }

    private var allToolsCard: some View {
        Card {
            DisclosureGroup(isExpanded: $allTools) {
                VStack(spacing: 0) {
                    ForEach(hiddenTools, id: \.self) { d in
                        Divider().padding(.vertical, 4)
                        toolRow(row(d))
                    }
                }
            } label: {
                HStack(alignment: .top, spacing: 14) {
                Image(systemName: "square.grid.2x2")
                    .font(.title3)
                    .foregroundStyle(Theme.matcha)
                    .frame(width: 40, height: 40)
                    .background(Theme.matchaPale.opacity(0.6), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("All chart tools").font(.serif(.title3, weight: .semibold)).foregroundStyle(Theme.ink)
                    Text(hiddenTools.map(\.title).formatted(.list(type: .and)))
                        .font(.subheadline).foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .tint(Theme.matchaDark)
        }
        // Where there's room, a hidden tool already open in the other pane keeps its row in view.
        .onAppear { if hasPane, case .tool(let d) = model.chartPane, hiddenTools.contains(d) { allTools = true } }
    }

    private var summary: some View {
        let moon = chart.planet("Moon"), sun = chart.planet("Sun")
        return Card {
            Eyebrow("Your kundli")
            Text("\(chart.ascendant.sign) rising").font(.serif(.largeTitle, weight: .semibold)).foregroundStyle(Theme.ink)
            if simple {
                // The first run's glosses: what each of the three placements is about.
                Text("How you meet the world.").font(.subheadline).foregroundStyle(Theme.muted)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Moon in \(moon.sign)").font(.subheadline.weight(.semibold)) + Text(" · the mind and heart").font(.subheadline)
                    Text("Sun in \(sun.sign)").font(.subheadline.weight(.semibold)) + Text(" · the core self").font(.subheadline)
                }
                .foregroundStyle(Theme.ink)
                .padding(.top, 2)
            } else {
                Text("Moon in \(moon.sign), \(moon.nakshatra) · Sun in \(sun.sign)")
                    .font(.subheadline).foregroundStyle(Theme.muted)
            }
            if let accuracy = model.active?.timeAccuracy, accuracy == .unknown || accuracy == .approx {
                timeNote(accuracy)
            }
        }
    }

    /// Unknown or approximate birth times said where the chart is summarised, not only on first run.
    private func timeNote(_ accuracy: TimeAccuracy) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(accuracy == .unknown ? "Birth time unknown" : "Birth time approximate", systemImage: "clock.badge.questionmark")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.warning)
            Text(accuracy == .unknown
                 ? "Some chart details need a birth time. Until one is added, the rising sign and houses are only a guess."
                 : "The rising sign and houses can change if the time is off by much.")
                .font(.subheadline).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            FlowLayout(spacing: 14) {
                if accuracy == .unknown {
                    Button("Add birth time") { model.editingProfile = model.active }
                        .font(.subheadline.weight(.semibold))
                }
                ToolLink(destination: .birthTime) {
                    Text("See what depends on it").font(.subheadline.weight(.semibold))
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.sunken, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.top, 4)
    }

    private var preview: some View {
        Card {
            HStack(alignment: .firstTextBaseline) {
                Text("D1 · Rashi").font(.serif(.title3, weight: .semibold))
                Spacer()
                ToolLink(destination: .charts) {
                    Text("All 16").font(.subheadline.weight(.semibold))
                }
                ChartCanvasButton(chart: chart, code: $canvasCode)
            }
            ChartDiagram(chart: chart.vargas["D1"]!, style: model.prefs.chartStyle, selection: $focus)
                .onChange(of: focus) {
                    guard let focus else { return }
                    PlanetTip().invalidate(reason: .actionPerformed)
                    // Where there's room, the planet opens in full in the other pane.
                    if hasPane { model.chartPane = .planet(focus) }
                }
                .frame(maxWidth: 420)
                .frame(maxWidth: .infinity)
            if let focus {
                ChartDiagram.focusLine(focus, in: chart.vargas["D1"]!).font(.footnote).foregroundStyle(Theme.muted)
                if !hasPane {
                    NavigationLink(value: ChartPane.planet(focus)) {
                        Text("More about \(focus)").font(.subheadline.weight(.semibold))
                    }
                }
            } else {
                TipView(PlanetTip()).tipBackground(Theme.sunken)
            }
        }
    }

    private func period(_ run: Dashas.Running) -> some View {
        ToolLink(destination: .dashas) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Eyebrow("The period you're in", color: Theme.nightInk.opacity(0.7))
                    Text("\(run.mahadasha) · \(run.antardasha)").font(.serif(.title2, weight: .semibold))
                        .foregroundStyle(Theme.nightInk)
                    Text("\(run.mahadasha) until \(run.mdEnd.pretty) · \(run.antardasha) until \(run.adEnd.pretty)")
                        .font(.caption).foregroundStyle(Theme.nightInk.opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                    if simple {
                        Text("A \(run.mahadasha) chapter: \(PlainWords.themes(run.mahadasha)).")
                            .font(.footnote).foregroundStyle(Theme.nightInk.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 2)
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.nightInk.opacity(0.6))
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.night, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    /// Whether this tool is open in the other pane.
    private func isShown(_ d: Destination) -> Bool { hasPane && (model.chartPane ?? .tool(.explained)) == .tool(d) }

    private func group(_ title: String, _ rows: [(Destination, String, String)]) -> some View {
        Card {
            CardHeader(title: title)
            ForEach(Array(rows.enumerated()), id: \.offset) { i, r in
                if i > 0 { Divider() }
                toolRow(r)
            }
        }
    }

    private func toolRow(_ r: (Destination, String, String)) -> some View {
        ToolLink(destination: r.0) {
            HStack(spacing: 14) {
                Image(systemName: r.0.symbol)
                    .accessibilityHidden(true)
                    .font(.title3)
                    .foregroundStyle(Theme.matcha)
                    .frame(width: 40, height: 40)
                    .background(Theme.matchaPale.opacity(0.6), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(r.1).font(.headline).foregroundStyle(Theme.ink)
                    Text(r.2).font(.subheadline).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.faint)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, isShown(r.0) ? 8 : 0)
            .background(isShown(r.0) ? Theme.matchaPale.opacity(0.45) : .clear,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isShown(r.0) ? .isSelected : [])
    }
}

/// A link to a chart tool: pushed on a phone; where there's room, it opens in the other pane.
private struct ToolLink<Label: View>: View {
    let destination: Destination
    @ViewBuilder var label: Label
    @Environment(AppModel.self) private var model
    @Environment(\.hasChartPane) private var hasPane

    var body: some View {
        if hasPane {
            Button { model.chartPane = .tool(destination) } label: { label }
        } else {
            // Pushed as a chart selection, so a fold on the Duo keeps it.
            NavigationLink(value: ChartPane.tool(destination)) { label }
        }
    }
}

extension EnvironmentValues {
    /// Set by the Chart tab's split view: tools open in the other pane instead of being pushed.
    @Entry var hasChartPane = false
}
