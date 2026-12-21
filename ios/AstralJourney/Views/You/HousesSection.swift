import AstralEngine
import SwiftUI

/// Houses in two layers. Bala, how strongly each house can deliver (Raman's Bhava Bala), is the
/// bar and the rank; how it tends to deliver sits underneath and is never added in.
struct HousesSection: View {
    let houses: HouseStrength
    @State private var open: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isSimple) private var simple
    // Column widths grow with the text, so large sizes don't clip or wrap mid-word.
    @ScaledMetric(relativeTo: .caption) private var numberWidth = 18.0
    @ScaledMetric(relativeTo: .body) private var glyphWidth = 16.0
    @ScaledMetric(relativeTo: .subheadline) private var signWidth = 92.0
    @ScaledMetric(relativeTo: .body) private var valueWidth = 42.0  // room for "10.0"
    @ScaledMetric(relativeTo: .caption) private var labelWidth = 72.0
    @ScaledMetric(relativeTo: .caption) private var pointsWidth = 36.0
    @ScaledMetric(relativeTo: .subheadline) private var areaWidth = 140.0

    var body: some View {
        let ranked = houses.houses.sorted { $0.rank < $1.rank }
        let top = ranked.first!.rupas
        VStack(spacing: 12) {
            // The pair share one height and top edge, as the planets' tiles do.
            HStack(alignment: .top, spacing: 12) {
                tile(ranked.first!, strong: true)
                tile(ranked.last!, strong: false)
            }
            .fixedSize(horizontal: false, vertical: true)
            if simple {
                simpleList(ranked, top: top)
            } else {
                Card {
                    CardHeader(title: "All twelve, by Bhava Bala", kicker: "Tap for why")
                    ForEach(houses.houses) { h in
                        VStack(alignment: .leading, spacing: 8) {
                            Button {
                                withAnimation(reduceMotion ? nil : .snappy) { open = open == h.house ? nil : h.house }
                            } label: {
                                HStack(spacing: 10) {
                                    Text("\(h.house)").font(.caption.monospacedDigit()).foregroundStyle(Theme.faint).frame(width: numberWidth)
                                    Text(Theme.signGlyphs[h.signIndex]).foregroundStyle(Theme.muted).frame(width: glyphWidth)
                                    Text(h.sign).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                                        .frame(width: signWidth, alignment: .leading)
                                    Meter(value: h.rupas / top, color: Theme.matcha.opacity(0.75))
                                    Text(String(format: "%.1f", h.rupas)).font(.serif(.body, weight: .semibold)).monospacedDigit()
                                        .frame(width: valueWidth, alignment: .trailing)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if open == h.house { detail(h).transition(.opacity) }
                        }
                    }
                    Text("Rupas compare the twelve houses within this chart; there is no pass mark. Strong isn't the same as easy.")
                        .font(.caption).foregroundStyle(Theme.faint)
                }
            }
        }
    }

    /// Simple: each house by what it's about, strongest first, with no numbers to decode.
    private func simpleList(_ ranked: [HouseStrength.House], top: Double) -> some View {
        Card {
            CardHeader(title: "All twelve, strongest first")
            ForEach(ranked) { h in
                HStack(spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(PlainWords.houseAreas[h.house - 1]).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                        Text(ordinal(h.house)).font(.caption).foregroundStyle(Theme.faint)
                    }
                    .frame(width: areaWidth, alignment: .leading)
                    Meter(value: h.rupas / top, color: Theme.matcha.opacity(0.75))
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(PlainWords.houseAreas[h.house - 1]), \(ordinal(h.house)) house, rank \(h.rank) of 12")
            }
            Text("The bars compare the twelve houses within this chart; there is no pass mark. Strong isn't the same as easy.")
                .font(.caption).foregroundStyle(Theme.faint)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func detail(_ h: HouseStrength.House) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(h.themes.prefix(1).uppercased() + h.themes.dropFirst()).font(.footnote).foregroundStyle(Theme.ink.opacity(0.85))
            ForEach(h.components, id: \.key) { c in
                HStack(alignment: .firstTextBaseline) {
                    Text(c.label).font(.caption.weight(.medium)).frame(width: labelWidth, alignment: .leading)
                    Text(String(format: "%.0f", c.points))
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(c.points < 0 ? Theme.danger : Theme.ink)
                        .frame(width: pointsWidth, alignment: .trailing)
                    Text(c.note).font(.caption).foregroundStyle(Theme.muted)
                }
            }
            Eyebrow("How it tends to deliver").padding(.top, 4)
            FlowLayout(spacing: 6) {
                ForEach(h.facts, id: \.self) { f in
                    Text(f).font(.caption2)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Theme.secondary, in: Capsule())
                }
            }
            ForEach(h.influences, id: \.planet) { i in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    PlanetGlyph(planet: i.planet, size: 16)
                    Text(i.aspect == 0 ? "\(i.planet) in it" : "\(i.planet), \(ordinal(i.aspect)) aspect")
                        .font(.caption.weight(.medium))
                    Text(i.facts.joined(separator: " · ")).font(.caption).foregroundStyle(Theme.muted)
                }
            }
        }
        .padding(.leading, 28)
    }

    private func tile(_ h: HouseStrength.House, strong: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Eyebrow(strong ? "Strongest house" : "Lowest house")
                Spacer()
                if !simple {
                    Text(String(format: "%.1f", h.rupas)).font(.serif(.title2, weight: .semibold))
                        + Text(" rupas").font(.caption).foregroundStyle(Theme.muted)
                }
            }
            Text("\(ordinal(h.house)) house").font(.serif(.title3, weight: .semibold))
            if !simple {
                Text("\(h.sign) · lord \(h.lord) in the \(ordinal(h.lordHouse))").font(.caption).foregroundStyle(Theme.muted)
            }
            Text(h.themes.prefix(1).uppercased() + h.themes.dropFirst() + ".")
                .font(.footnote).foregroundStyle(Theme.ink.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
            if strong && [6, 8, 12].contains(h.house) {
                Text("Its matters come through strongly. Strong isn't the same as easy.")
                    .font(.caption).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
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
