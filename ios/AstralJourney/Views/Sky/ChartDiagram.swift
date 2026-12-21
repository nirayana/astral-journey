import AstralEngine
import SwiftUI

/// A divisional chart drawn in the North or South Indian style.
struct ChartDiagram: View {
    let chart: VargaChart
    var style: Preferences.ChartStyle = .north
    /// Planets to highlight (e.g. those that changed while scrubbing the birth time).
    var highlight: Set<String> = []
    /// When given, tapping a planet selects it and draws its drishti.
    var selection: Binding<String?>? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn: CGFloat = 0
    @State private var selectionRevision = 0

    static let bodies = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu"]
    private static let short = ["Sun": "Su", "Moon": "Mo", "Mars": "Ma", "Mercury": "Me", "Jupiter": "Ju",
                                "Venus": "Ve", "Saturn": "Sa", "Rahu": "Ra", "Ketu": "Ke"]

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                if style == .north { northLines(side) } else { southLines(side) }
                if let planet = selection?.wrappedValue { drishti(of: planet, side: side) }
                ForEach(1...12, id: \.self) { house in
                    let sign = chart.house(house).signIndex
                    let center = style == .north ? northCenter(house, side) : southCenter(sign, side)
                    VStack(spacing: 1) {
                        if style == .north {
                            Text("\(sign + 1)").font(.system(size: side * 0.03)).foregroundStyle(Theme.faint)
                        } else if house == 1 {
                            Text("Asc").font(.system(size: side * 0.03, weight: .semibold)).foregroundStyle(Theme.gold)
                        }
                        planets(in: house, side: side)
                    }
                    .position(center)
                }
            }
            .frame(width: side, height: side)
            .contentShape(Rectangle())
            .onTapGesture { select(nil) }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        // The lines draw in whenever the selection changes, wherever it came from: a tap here, the
        // other chart in Compare, or a pane restored after a fold.
        .onChange(of: selection?.wrappedValue) { _, planet in
            if reduceMotion {
                drawn = planet == nil ? 0 : 1
                return
            }
            drawn = 0
            if planet != nil { withAnimation(.easeOut(duration: 0.7).delay(0.05)) { drawn = 1 } }
        }
        .onAppear { if selection?.wrappedValue != nil { drawn = 1 } }
        .onChange(of: reduceMotion) { _, reduced in
            if reduced {
                var quiet = Transaction()
                quiet.disablesAnimations = true
                withTransaction(quiet) { drawn = selection?.wrappedValue == nil ? 0 : 1 }
            }
        }
        .sensoryFeedback(.selection, trigger: selectionRevision)
        .accessibilityElement()
        .accessibilityLabel(accessibilitySummary)
        .accessibilityValue(accessibilitySelection)
        .accessibilityHint(selection != nil ? "Select a planet to show its place and aspects." : "")
        .accessibilityActions {
            if selection != nil {
                ForEach(Self.bodies.filter { chart.placements[$0] != nil }, id: \.self) { planet in
                    Button("Select \(planet)") { select(planet) }
                }
                if selection?.wrappedValue != nil {
                    Button("Clear planet selection") { select(nil) }
                }
            }
        }
    }

    private func planets(in house: Int, side: CGFloat) -> some View {
        let names = chart.house(house).planets.filter { Self.bodies.contains($0) }
        return FlowLayout(spacing: 2) {
            ForEach(names, id: \.self) { p in
                let retro = chart.placements[p]?.isRetrograde == true && p != "Rahu" && p != "Ketu"
                let chosen = selection?.wrappedValue
                Text((Self.short[p] ?? p) + (retro ? "ᴿ" : ""))
                    .font(.system(size: side * 0.036, weight: .semibold))
                    .foregroundStyle(Theme.planetInk(p))
                    .padding(.horizontal, highlight.contains(p) || chosen == p ? 3 : 0)
                    .background(chosen == p ? Theme.planet(p).opacity(0.16) : highlight.contains(p) ? Theme.goldSoft : .clear,
                                in: Capsule())
                    .opacity(chosen == nil || chosen == p ? 1 : 0.45)
                    .contentShape(Rectangle().inset(by: -6))
                    .onTapGesture { if selection != nil { select(chosen == p ? nil : p) } }
                    .accessibilityAddTraits(selection != nil ? .isButton : [])
                    .accessibilityHint(selection != nil ? "Shows its aspects" : "")
            }
        }
        .frame(width: side * (style == .north ? 0.2 : 0.22))
    }

    // MARK: Drishti

    /// Houses a planet aspects, counted from its own: every planet the 7th; Mars also the 4th and
    /// 8th, Jupiter the 5th and 9th, Saturn the 3rd and 10th. Rahu and Ketu cast none here.
    /// What a tapped planet shows: where it sits, and the houses it aspects.
    static func focusLine(_ planet: String, in varga: VargaChart) -> Text {
        let name = Text(planet).foregroundColor(Theme.planetInk(planet)).bold()
        guard let p = varga.placements[planet] else { return name }
        let place = Text(" in \(p.sign), \(ordinal(p.house)) house")
        let aspects = aspects(of: planet)
        guard !aspects.isEmpty else { return name + place + Text(" · no aspect in the classical count") }
        let houses = aspects.map { ordinal((p.house + $0 - 2) % 12 + 1) }.formatted(.list(type: .and))
        return name + place + Text(" · aspects the \(houses) house\(aspects.count > 1 ? "s" : "")")
    }

    static func aspects(of planet: String) -> [Int] {
        switch planet {
        case "Rahu", "Ketu": []
        case "Mars": [4, 7, 8]
        case "Jupiter": [5, 7, 9]
        case "Saturn": [3, 7, 10]
        default: [7]
        }
    }

    private func select(_ planet: String?) {
        guard let selection, selection.wrappedValue != planet else { return }
        if planet != nil { selectionRevision += 1 }
        withAnimation(reduceMotion ? nil : .snappy) { selection.wrappedValue = planet }
    }

    private func center(ofHouse house: Int, _ side: CGFloat) -> CGPoint {
        style == .north ? northCenter(house, side) : southCenter(chart.house(house).signIndex, side)
    }

    /// Soft arcs from the planet's house to each house it aspects, bowed away from the middle, a
    /// faint glow on each target and the aspect's number riding the arc.
    private func drishti(of planet: String, side: CGFloat) -> some View {
        let from = chart.placements[planet]?.house ?? 1
        let color = Theme.planet(planet)
        let origin = center(ofHouse: from, side)
        let targets = Self.aspects(of: planet).map { ($0, (from + $0 - 2) % 12 + 1) }
        return ZStack {
            ForEach(targets, id: \.0) { aspect, house in
                let end = center(ofHouse: house, side)
                let (a, b, control, label) = arc(origin, end, side)
                RadialGradient(colors: [color.opacity(0.22), color.opacity(0)], center: .center,
                               startRadius: 0, endRadius: side * 0.09)
                    .frame(width: side * 0.18, height: side * 0.18)
                    .position(end)
                    .opacity(drawn)
                Path { p in p.move(to: a); p.addQuadCurve(to: b, control: control) }
                    .trim(from: 0, to: drawn)
                    .stroke(color.opacity(0.55), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, dash: [1, 4]))
                Circle().fill(color.opacity(0.7)).frame(width: 5, height: 5).position(b).opacity(drawn)
                Text("\(aspect)").font(.system(size: side * 0.026, weight: .semibold, design: .rounded))
                    .foregroundStyle(color)
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .background(Theme.card.opacity(0.9), in: Capsule())
                    .position(label)
                    .opacity(drawn)
            }
            Circle().stroke(color.opacity(0.45), lineWidth: 1).frame(width: side * 0.07, height: side * 0.07)
                .position(origin).opacity(drawn)
        }
        .allowsHitTesting(false)
    }

    /// Trimmed ends, a control point bowed perpendicular to the chord, and where the label sits.
    private func arc(_ p: CGPoint, _ q: CGPoint, _ side: CGFloat) -> (CGPoint, CGPoint, CGPoint, CGPoint) {
        let dx = q.x - p.x, dy = q.y - p.y
        let length = max(1, (dx * dx + dy * dy).squareRoot())
        let (ux, uy) = (dx / length, dy / length)
        let inset = side * 0.055
        let a = CGPoint(x: p.x + ux * inset, y: p.y + uy * inset)
        let b = CGPoint(x: q.x - ux * inset, y: q.y - uy * inset)
        // Bow to whichever side points away from the chart's centre, so arcs don't pile up in it.
        var (nx, ny) = (-uy, ux)
        let mid = CGPoint(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2)
        if (mid.x + nx - side / 2) * (mid.x + nx - side / 2) + (mid.y + ny - side / 2) * (mid.y + ny - side / 2)
            < (mid.x - side / 2) * (mid.x - side / 2) + (mid.y - side / 2) * (mid.y - side / 2) { (nx, ny) = (-nx, -ny) }
        let bow = length * 0.18
        let control = CGPoint(x: mid.x + nx * bow, y: mid.y + ny * bow)
        let label = CGPoint(x: mid.x + nx * bow * 0.5, y: mid.y + ny * bow * 0.5)
        return (a, b, control, label)
    }

    // MARK: North Indian: a square, its diagonals and the inner diamond; house 1 at the top.

    private func northCenter(_ house: Int, _ s: CGFloat) -> CGPoint {
        let pts: [Int: (CGFloat, CGFloat)] = [
            1: (0.5, 0.26), 2: (0.25, 0.11), 3: (0.1, 0.26), 4: (0.26, 0.5), 5: (0.1, 0.74), 6: (0.25, 0.89),
            7: (0.5, 0.74), 8: (0.75, 0.89), 9: (0.9, 0.74), 10: (0.74, 0.5), 11: (0.9, 0.26), 12: (0.75, 0.11),
        ]
        let p = pts[house]!
        return CGPoint(x: p.0 * s, y: p.1 * s)
    }

    private func northLines(_ s: CGFloat) -> some View {
        Path { p in
            p.addRect(CGRect(x: 0, y: 0, width: s, height: s))
            p.move(to: .zero); p.addLine(to: CGPoint(x: s, y: s))
            p.move(to: CGPoint(x: s, y: 0)); p.addLine(to: CGPoint(x: 0, y: s))
            p.move(to: CGPoint(x: s / 2, y: 0))
            p.addLine(to: CGPoint(x: s, y: s / 2)); p.addLine(to: CGPoint(x: s / 2, y: s))
            p.addLine(to: CGPoint(x: 0, y: s / 2)); p.closeSubpath()
        }
        .stroke(Theme.matcha.opacity(0.6), lineWidth: 1)
        .background(Path { p in
            // Tint the first house
            p.move(to: CGPoint(x: s / 2, y: 0)); p.addLine(to: CGPoint(x: s * 0.75, y: s * 0.25))
            p.addLine(to: CGPoint(x: s / 2, y: s / 2)); p.addLine(to: CGPoint(x: s * 0.25, y: s * 0.25)); p.closeSubpath()
        }.fill(Theme.goldSoft.opacity(0.35)))
    }

    // MARK: South Indian: fixed signs around a 4×4 frame, Pisces top-left.

    private static let southCells: [Int: (Int, Int)] = [
        11: (0, 0), 0: (1, 0), 1: (2, 0), 2: (3, 0), 3: (3, 1), 4: (3, 2),
        5: (3, 3), 6: (2, 3), 7: (1, 3), 8: (0, 3), 9: (0, 2), 10: (0, 1),
    ]

    private func southCenter(_ sign: Int, _ s: CGFloat) -> CGPoint {
        let (col, row) = Self.southCells[sign]!
        return CGPoint(x: (CGFloat(col) + 0.5) * s / 4, y: (CGFloat(row) + 0.5) * s / 4)
    }

    private func southLines(_ s: CGFloat) -> some View {
        let q = s / 4
        return ZStack {
            Path { p in
                for (_, cell) in Self.southCells {
                    p.addRect(CGRect(x: CGFloat(cell.0) * q, y: CGFloat(cell.1) * q, width: q, height: q))
                }
            }
            .stroke(Theme.matcha.opacity(0.6), lineWidth: 1)
            let asc = Self.southCells[chart.ascendantSignIndex]!
            Path { p in
                p.move(to: CGPoint(x: CGFloat(asc.0) * q, y: CGFloat(asc.1) * q))
                p.addLine(to: CGPoint(x: CGFloat(asc.0) * q + q * 0.25, y: CGFloat(asc.1) * q + q * 0.25))
            }
            .stroke(Theme.gold, lineWidth: 1.5)
            Text("\(chart.code)\n\(chart.title)").font(.system(size: s * 0.04, design: .serif))
                .multilineTextAlignment(.center).foregroundStyle(Theme.muted)
        }
    }

    private var accessibilitySummary: String {
        let parts = (1...12).compactMap { h -> String? in
            let ps = chart.house(h).planets.filter { Self.bodies.contains($0) }
            return ps.isEmpty ? nil : "House \(h), \(chart.house(h).sign): \(ps.joined(separator: ", "))"
        }
        return "\(chart.title) chart, \(chart.ascendantSign) rising. " + parts.joined(separator: ". ")
    }

    private var accessibilitySelection: String {
        guard selection != nil else { return "" }
        guard let planet = selection?.wrappedValue, let p = chart.placements[planet] else {
            return "No planet selected"
        }
        let place = "\(planet) selected, in \(p.sign), \(ordinal(p.house)) house"
        let aspects = Self.aspects(of: planet)
        guard !aspects.isEmpty else { return place + ". No aspect in the classical count." }
        let houses = aspects.map { ordinal((p.house + $0 - 2) % 12 + 1) }.formatted(.list(type: .and))
        return place + ". Aspects the \(houses) house\(aspects.count > 1 ? "s" : "")."
    }
}
