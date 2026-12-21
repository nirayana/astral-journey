import AstralEngine
import SwiftUI
import TipKit

struct ChartsView: View {
    let chart: Kundli
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var code = "D1"
    @State private var focus: String?

    var body: some View {
        let varga = chart.vargas[code]!
        Screen(title: "Charts", about: "Sixteen divisional charts. Each zooms in on one area of life.", maxWidth: 1240) { Columns {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Varga.codes, id: \.self) { c in
                        Button { withAnimation(reduceMotion ? nil : .snappy) { code = c } } label: { Chip(text: c, selected: code == c) }
                            .buttonStyle(.plain)
                    }
                }
            }
            Card {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(varga.code) · \(varga.title)").font(.serif(.title3, weight: .semibold))
                    Spacer()
                    Picker("Style", selection: Binding(get: { model.prefs.chartStyle }, set: { model.prefs.chartStyle = $0 })) {
                        Text("North").tag(Preferences.ChartStyle.north)
                        Text("South").tag(Preferences.ChartStyle.south)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 140)
                    ChartCanvasButton(chart: chart, code: $code)
                }
                Text(varga.description).font(.caption).foregroundStyle(Theme.muted)
                ChartDiagram(chart: varga, style: model.prefs.chartStyle, selection: $focus)
                    .onChange(of: focus) { if focus != nil { PlanetTip().invalidate(reason: .actionPerformed) } }
                    .frame(maxWidth: 460)
                    .frame(maxWidth: .infinity)
                    .id(code)
                    .transition(reduceMotion ? .identity : .opacity)
                Group {
                    if let focus { ChartDiagram.focusLine(focus, in: varga) } else {
                        Text("\(varga.ascendantSign) rising · tap a planet for its position and aspects")
                    }
                }
                .font(.footnote).foregroundStyle(Theme.muted)
                .contentTransition(reduceMotion ? .identity : .opacity)
            }
        } trailing: {
            ChartTable(chart: chart, code: code)
        } }
    }
}

/// The table under a chart: every position for D1, the placements for a varga.
struct ChartTable: View {
    let chart: Kundli
    let code: String

    var body: some View {
        if code == "D1" { positionsTable } else if let varga = chart.vargas[code] { vargaTable(varga) }
    }

    private var positionsTable: some View {
        Card {
            CardHeader(title: "Planetary positions", kicker: chart.ayanamsaName.capitalized + " \(chart.ayanamsaDms)")
            row("Ascendant", sign: chart.ascendant.sign, dms: chart.ascendant.dms, detail: "\(chart.ascendant.nakshatra) \(chart.ascendant.pada)",
                note: "Lord \(chart.ascendant.signLord)")
            ForEach(Zodiac.bodies.prefix(9), id: \.self) { name in
                let p = chart.planet(name)
                let flags = [p.isRetrograde && name != "Rahu" && name != "Ketu" ? "R" : nil, p.isCombust ? "C" : nil]
                    .compactMap { $0 }.joined(separator: " ")
                row(name, sign: p.sign, dms: p.dms, detail: "\(p.nakshatra) \(p.pada) · house \(p.house)",
                    note: p.dignity + (flags.isEmpty ? "" : " · \(flags)"))
            }
            Text("R retrograde · C combust").font(.caption2).foregroundStyle(Theme.faint)
        }
    }

    private func row(_ name: String, sign: String, dms: String, detail: String, note: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            PlanetGlyph(planet: name, size: 26)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(name).font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(sign) \(dms)").font(.subheadline.monospacedDigit())
                }
                HStack {
                    Text(detail).font(.caption).foregroundStyle(Theme.muted)
                    Spacer()
                    Text(note).font(.caption).foregroundStyle(Theme.faint).multilineTextAlignment(.trailing)
                }
            }
        }
    }

    private func vargaTable(_ varga: VargaChart) -> some View {
        Card {
            CardHeader(title: "Placements", kicker: varga.code)
            ForEach(Zodiac.bodies.prefix(9), id: \.self) { name in
                if let p = varga.placements[name] {
                    HStack {
                        PlanetGlyph(planet: name, size: 22)
                        Text(name).font(.subheadline)
                        Spacer()
                        Text("\(p.sign) · house \(p.house)").font(.subheadline).foregroundStyle(Theme.muted)
                        if chart.planet(name).signIndex == p.signIndex {
                            Image(systemName: "equal.circle.fill").foregroundStyle(Theme.gold)
                                .accessibilityLabel("Same sign as in D1")
                        }
                    }
                }
            }
        }
    }
}

struct PanchangView: View {
    let chart: Kundli

    var body: some View {
        let p = chart.panchang
        let av = p.avakahada
        Screen(title: "Birth panchang", about: "The five limbs of your birth day, the Avakahada Chakra and Ashtakavarga points.", maxWidth: 1240) { Columns {
            Card {
                CardHeader(title: "The day you were born")
                item("Tithi", p.tithi.fullName)
                item("Vaar", "\(p.vaar.name) (\(p.vaar.sanskrit)), lord \(p.vaar.lord)")
                item("Nakshatra", "\(chart.planet("Moon").nakshatra) pada \(chart.planet("Moon").pada)")
                item("Yoga", p.yoga.name)
                item("Karana", p.karana.name)
                item("Sunrise · Sunset", "\(p.sunrise) · \(p.sunset)")
                item("Day length", p.dayDuration)
                item("Ishtakaal", p.ishtakaal)
            }
            Card {
                CardHeader(title: "Avakahada Chakra")
                item("Varna", av.varna)
                item("Vashya", av.vashya)
                item("Yoni", av.yoni)
                item("Gana", av.gana)
                item("Nadi", av.nadi)
                item("Paya", av.paya)
            }
        } trailing: {
            SAVCard(chart: chart)
            PillarsCard(pillars: chart.purusharthas)
            BAVCard(av: chart.ashtakavarga)
        } }
    }

    private func item(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(label).font(.subheadline).foregroundStyle(Theme.muted)
            Spacer()
            Text(value).font(.subheadline).multilineTextAlignment(.trailing)
        }
    }
}

private struct SAVCard: View {
    let chart: Kundli
    var body: some View {
        let sav = chart.ashtakavarga.sarvashtakavarga
        Card {
            CardHeader(title: "Sarvashtakavarga", kicker: "\(sav.totalPoints) points")
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(sav.byHouse, id: \.house) { h in
                    VStack(spacing: 4) {
                        Text("\(h.points)").font(.caption2.monospacedDigit()).foregroundStyle(Theme.muted)
                        RoundedRectangle(cornerRadius: 4)
                            .fill(h.points >= 28 ? Theme.matcha : h.points >= 25 ? Theme.matcha.opacity(0.55) : Theme.warning.opacity(0.6))
                            .frame(height: CGFloat(h.points) * 3)
                        Text("\(h.house)").font(.caption2).foregroundStyle(Theme.faint)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Text("28+ strong · under 25 weak").font(.caption).foregroundStyle(Theme.muted)
        }
    }
}

private struct BAVCard: View {
    let av: Ashtakavarga
    var body: some View {
        Card {
            CardHeader(title: "Bhinnashtakavarga", kicker: "By sign")
            // The full grid where it fits, a tighter one in a narrow column, else it scrolls.
            ViewThatFits(in: .horizontal) {
                grid(cell: 22, spacing: 6)
                grid(cell: 20, spacing: 3)
                grid(cell: 18, spacing: 2)
                ScrollView(.horizontal, showsIndicators: false) { grid(cell: 22, spacing: 6) }
            }
        }
    }

    private func grid(cell: CGFloat, spacing: CGFloat) -> some View {
        Grid(horizontalSpacing: spacing, verticalSpacing: 6) {
            GridRow {
                Text("")
                ForEach(0..<12, id: \.self) { Text(Theme.signShort[$0]).font(.caption2).foregroundStyle(Theme.muted) }
                Text("Σ").font(.caption2).foregroundStyle(Theme.muted)
            }
            ForEach(av.planets, id: \.self) { p in
                GridRow {
                    Text(Theme.glyph(p)).foregroundStyle(Theme.planetInk(p))
                    ForEach(0..<12, id: \.self) { s in
                        let v = av.bhinnashtakavarga[p]?.bySign[s] ?? 0
                        Text("\(v)").font(.caption.monospacedDigit())
                            .frame(width: cell, height: 22)
                            .background(Theme.matcha.opacity(Double(v) / 10), in: RoundedRectangle(cornerRadius: 5))
                    }
                    Text("\(av.bhinnashtakavarga[p]?.totalPoints ?? 0)").font(.caption.weight(.semibold))
                }
            }
        }
        .fixedSize()
    }
}
