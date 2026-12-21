import AstralEngine
import SwiftUI

/// One planet in full: where it sits, what it rules, what it aspects, its nakshatra and its
/// strength. The second pane beside the chart on the iPhone Duo and iPad; pushed on a phone.
struct PlanetDetailView: View {
    let chart: Kundli
    let planet: String
    @Environment(AppModel.self) private var model
    @Environment(\.isSimple) private var simple
    @State private var strength: Shadbala.Planet?
    @State private var rank: (Int, Int)?

    var body: some View {
        let p = chart.planet(planet)
        let d1 = chart.vargas["D1"]!
        Screen(title: planet) {
            Card {
                HStack(alignment: .center, spacing: 12) {
                    PlanetGlyph(planet: planet, size: 36)
                    Text("\(planet) in \(p.sign)").font(.serif(.title, weight: .semibold)).foregroundStyle(Theme.ink)
                }
                if simple {
                    Text("In your \(ordinal(p.house)) house. \(planet) carries \(PlainWords.themes(planet)).")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("\(p.dms) · \(ordinal(p.house)) house").font(.subheadline).foregroundStyle(Theme.muted)
                    FlowLayout(spacing: 8) {
                        Chip(text: p.dignity)
                        if p.isRetrograde && planet != "Rahu" && planet != "Ketu" { Chip(text: "Retrograde") }
                        if p.isCombust { Chip(text: "Combust") }
                        if !p.avastha.isEmpty { Chip(text: p.avastha) }
                    }
                }
            }
            if !simple {
                Card {
                    CardHeader(title: "Nakshatra", kicker: "Pada \(p.pada)")
                    Text(p.nakshatra).font(.serif(.title3, weight: .semibold)).foregroundStyle(Theme.ink)
                    Text("Ruled by \(p.nakshatraLord); sub-lord \(p.subLord).").font(.subheadline).foregroundStyle(Theme.muted)
                }
            }
            Card {
                CardHeader(title: "Houses it rules")
                let ruled = housesRuled
                Text(ruled.isEmpty
                     ? "\(planet) rules no sign; it acts through the sign and house it occupies and its dispositor, \(p.signLord)."
                     : simple
                     ? "It looks after " + ruled.map { "\(HouseTables.themes[$0 - 1]) (your \(ordinal($0)) house)" }.formatted(.list(type: .and)) + "."
                     : "Lord of the \(ruled.map(ordinal).formatted(.list(type: .and))) house\(ruled.count > 1 ? "s" : ""), counted from \(chart.ascendant.sign) rising.")
                    .font(.subheadline).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !simple {
                Card {
                    CardHeader(title: "Aspects", kicker: "Classical count")
                    let aspects = ChartDiagram.aspects(of: planet)
                    if aspects.isEmpty {
                        Text("No aspect in the classical count.").font(.subheadline).foregroundStyle(Theme.muted)
                    }
                    ForEach(aspects, id: \.self) { a in
                        let house = (p.house + a - 2) % 12 + 1
                        let there = d1.houses[String(house)]
                        HStack(alignment: .firstTextBaseline) {
                            Text("\(ordinal(house)) house").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                            Text(there?.sign ?? "").font(.subheadline).foregroundStyle(Theme.muted)
                            Spacer()
                            Text(there.map { h in
                                // The nine grahas only, as in the chart: no outer planets.
                                let grahas = h.planets.filter { ChartDiagram.bodies.contains($0) }
                                return grahas.isEmpty ? "Empty" : grahas.joined(separator: ", ")
                            } ?? "")
                                .font(.subheadline).foregroundStyle(Theme.muted)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            if let s = strength {
                Card {
                    CardHeader(title: "Strength", kicker: rank.map { "\(ordinal($0.0)) of \($0.1)" })
                    Text(String(format: "%.2f× what %@ needs", s.ratio, planet)).font(.serif(.title3, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text("\(StrengthWords.fromMinimum(s.ratio, whose: "the classical")) for \(planet). Strength is force, not luck.")
                        .font(.footnote).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    Meter(value: min(1, s.ratio / 2), color: s.ratio >= 1 ? Theme.matcha : Theme.warning)
                    if !simple {
                        Text("Shadbala: \(String(format: "%.2f", s.rupas)) rupas against a need of \(String(format: "%.2f", s.required)).")
                            .font(.caption).foregroundStyle(Theme.muted)
                    }
                    NavigationLink(value: Destination.blueprint) {
                        Text("Every planet's strength").font(.subheadline.weight(.semibold))
                    }
                }
            }
        }
        .task(id: StrengthKey(birth: chart.birthInput, planet: planet)) {
            let result = await model.strength(for: chart)
            guard !Task.isCancelled else { return }
            let all = result.shadbala.planets.sorted { $0.ratio > $1.ratio }
            let index = all.firstIndex { $0.planet == planet }
            strength = index.map { all[$0] }
            rank = index.map { ($0 + 1, all.count) }
        }
    }

    private struct StrengthKey: Hashable {
        let birth: BirthInput
        let planet: String
    }

    /// The houses whose signs this planet rules, counted from the ascendant.
    private var housesRuled: [Int] {
        (1...12).filter { Zodiac.lords[(chart.ascendant.signIndex + $0 - 1) % 12] == planet }
    }
}

/// A planet to show in full, as a navigation value.
struct PlanetRef: Hashable {
    let name: String
}
