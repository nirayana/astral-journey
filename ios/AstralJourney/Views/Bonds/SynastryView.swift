import AstralEngine
import SwiftUI

struct SynastryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isSimple) private var simple
    @State private var result: Result?
    @SceneStorage("comparePlanet") private var focus: String?
    @ScaledMetric(relativeTo: .subheadline) private var avatarSize = 30.0

    private let about = "Guna Milan scores only the two Moons. Everything below reads the whole charts."
    private var aID: UUID? {
        get { model.compareIDs.a }
        nonmutating set { model.compareIDs.a = newValue }
    }
    private var bID: UUID? {
        get { model.compareIDs.b }
        nonmutating set { model.compareIDs.b = newValue }
    }
    private var aSelection: Binding<UUID?> { Binding(get: { aID }, set: { aID = $0 }) }
    private var bSelection: Binding<UUID?> { Binding(get: { bID }, set: { bID = $0 }) }

    struct Result {
        var a: Kundli
        var b: Kundli
        var milan: GunaMilan
        var insights: CompatibilityInsights
    }

    var body: some View {
        Group {
            if model.profiles.count < 2 {
                Screen(title: "Compare charts", about: about) {
                    Card {
                        Placeholder(symbol: "person.2", title: "Compare two charts",
                                    message: "Add another person to begin: a partner, a friend, your family. Their chart stays on this device too.")
                        Button("Add person") { model.showOnboarding = true }.buttonStyle(.borderedProminent).foregroundStyle(Theme.onAccent)
                            .frame(maxWidth: .infinity)
                    }
                }
            } else {
                Screen(title: "Compare charts", about: about) {
                    pickers
                    if let r = result {
                        ScoreCard(milan: r.milan, nameA: r.a.name, nameB: r.b.name)
                        SynastryWheel(a: r.a, b: r.b, selection: $focus)
                        BeyondTheScore(insights: r.insights)
                        if !simple { KootsCard(milan: r.milan) }
                        dynamics(r.milan)
                    } else {
                        ProgressView().frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: Destination.people) { Label("People", systemImage: "person.crop.circle.badge.plus") }
                    .labelStyle(.iconOnly)
            }
        }
        .onAppear(perform: defaults)
        .onChange(of: model.profiles.map(\.id)) { defaults() }
        .task(id: "\(aID?.uuidString ?? "")|\(bID?.uuidString ?? "")") { await compute() }
    }

    private func dynamics(_ milan: GunaMilan) -> some View {
        ForEach(milan.dynamics, id: \.title) { d in
            Card {
                Text(d.title).font(.serif(.headline, weight: .semibold))
                Text(d.body).font(.subheadline).foregroundStyle(Theme.muted)
            }
        }
    }

    private var pickers: some View {
        Group {
            if type.isAccessibilitySize {
                VStack(spacing: 10) { pair }
            } else {
                HStack(spacing: 10) { pair }
            }
        }
    }

    @ViewBuilder private var pair: some View {
        personMenu(selection: aSelection, other: bID)
        Image(systemName: "heart").foregroundStyle(Theme.gold)
        personMenu(selection: bSelection, other: aID)
    }

    private func personMenu(selection: Binding<UUID?>, other: UUID?) -> some View {
        Menu {
            ForEach(model.profiles.filter { $0.id != other }) { p in
                Button(p.name) { selection.wrappedValue = p.id }
            }
        } label: {
            HStack {
                if let p = selection.wrappedValue.flatMap(model.profile) {
                    Avatar(profile: p, size: avatarSize)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(p.name).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(p.summary.map { "Moon \($0.moon)" } ?? "").font(.caption2).foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer()
                Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundStyle(Theme.faint)
            }
            .padding(10)
            .frame(minHeight: 44)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
        }
        .accessibilityLabel(selection.wrappedValue.flatMap(model.profile).map { "Choose person, \($0.name)" } ?? "Choose person")
        .accessibilityHint("Changes this chart and the comparison.")
    }

    /// Fills in whichever side is empty (or points at someone who was deleted).
    private func defaults() {
        let ids = Set(model.profiles.map(\.id))
        if let a = aID, !ids.contains(a) { aID = nil }
        if let b = bID, !ids.contains(b) { bID = nil }
        if aID == nil {
            aID = (model.profiles.first { $0.relation == .me } ?? model.active ?? model.profiles.first)?.id
        }
        if aID == bID { bID = nil }
        if bID == nil {
            bID = model.profiles.first { $0.id != aID && $0.relation == .partner }?.id
                ?? model.profiles.first { $0.id != aID }?.id
        }
    }

    private func compute() async {
        guard let aID, let bID, aID != bID, let pa = model.profile(aID), let pb = model.profile(bID) else {
            result = nil
            return
        }
        guard let a = await model.kundli(for: aID), let b = await model.kundli(for: bID) else {
            if !Task.isCancelled, self.aID == aID, self.bID == bID { result = nil }
            return
        }
        guard !Task.isCancelled else { return }
        let (nameA, nameB) = (pa.name, pb.name)
        let (milan, insights) = await Task.detached { AstralEngine.compatibility(a, b, nameA: nameA, nameB: nameB) }.value
        guard !Task.isCancelled, self.aID == aID, self.bID == bID else { return }
        withAnimation(reduceMotion ? nil : .smooth) { result = Result(a: a, b: b, milan: milan, insights: insights) }
    }
}

private struct ScoreCard: View {
    let milan: GunaMilan
    let nameA: String
    let nameB: String
    @State private var shown = 0.0
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var ring = 118.0

    var body: some View {
        Card {
            if type.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 16) { content }
            } else {
                HStack(spacing: 20) { content }
            }
        }
        .onAppear { withAnimation(reduceMotion ? nil : .easeOut(duration: 1.1)) { shown = milan.totalScore / 36 } }
        .onChange(of: milan.totalScore) { _, v in withAnimation(reduceMotion ? nil : .easeOut(duration: 0.8)) { shown = v / 36 } }
        .onChange(of: reduceMotion) { _, reduced in
            if reduced {
                var quiet = Transaction()
                quiet.disablesAnimations = true
                withTransaction(quiet) { shown = milan.totalScore / 36 }
            }
        }
    }

    @ViewBuilder private var content: some View {
        ZStack {
            Circle().stroke(Theme.secondary, lineWidth: 12)
            Circle().trim(from: 0, to: shown).stroke(Theme.matcha, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text(milan.totalScore == milan.totalScore.rounded() ? "\(Int(milan.totalScore))" : String(format: "%.1f", milan.totalScore))
                    .font(.serif(.largeTitle, weight: .semibold))
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: milan.totalScore)
                Text("of 36").font(.caption).foregroundStyle(Theme.muted)
            }
        }
        .frame(width: min(ring, 200), height: min(ring, 200))
        VStack(alignment: .leading, spacing: 6) {
            Eyebrow("Guna Milan")
            Text(milan.verdict.components(separatedBy: " (")[0]).font(.serif(.title2, weight: .semibold))
            Text(milan.recommendation).font(.caption).foregroundStyle(Theme.muted)
            Text("\(nameA) · Moon in \(milan.boySummary.nakshatra)\n\(nameB) · Moon in \(milan.girlSummary.nakshatra)")
                .font(.caption2).foregroundStyle(Theme.faint)
        }

    }
}

private struct BeyondTheScore: View {
    let insights: CompatibilityInsights
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.isSimple) private var simple

    var body: some View {
        Card {
            CardHeader(title: "Beyond the score")
            HStack(spacing: 8) {
                count("supportive", "Supportive")
                count("mixed", "Mixed")
                count("caution", "Watch")
            }
            findings
        }
    }

    private var findings: some View {
        ForEach(insights.findings) { f in
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 2).fill(Theme.tone(f.tone)).frame(width: 4)
                VStack(alignment: .leading, spacing: 3) {
                    if simple && !type.isAccessibilitySize {
                        // Simple: the plain headline beside its tone; the evidence stays in Detailed.
                        HStack(alignment: .firstTextBaseline) {
                            Text(f.title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                            Spacer(minLength: 8)
                            ToneBadge(tone: f.tone, label: f.tone == "caution" ? "Watch" : f.tone)
                        }
                    } else {
                        Group {
                            if type.isAccessibilitySize {
                                VStack(alignment: .leading, spacing: 4) {
                                    if !simple { Eyebrow(f.area) }
                                    ToneBadge(tone: f.tone, label: f.tone == "caution" ? "Watch" : f.tone)
                                }
                            } else {
                                HStack {
                                    if !simple { Eyebrow(f.area) }
                                    Spacer()
                                    ToneBadge(tone: f.tone, label: f.tone == "caution" ? "Watch" : f.tone)
                                }
                            }
                        }
                        Text(f.title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                        if !simple { Text(f.detail).font(.caption).foregroundStyle(Theme.muted) }
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func count(_ tone: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text("\(insights.counts[tone] ?? 0)").font(.serif(.title2, weight: .semibold)).foregroundStyle(Theme.tone(tone))
            Text(label).font(.caption2).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Theme.tone(tone).opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct KootsCard: View {
    let milan: GunaMilan
    var body: some View {
        Card {
            CardHeader(title: "The eight koots")
            ForEach(milan.koots, id: \.name) { k in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(k.name).font(.subheadline.weight(.semibold))
                        Spacer()
                        Text("\(fmt(k.obtained)) / \(k.maxPoints)").font(.subheadline.monospacedDigit())
                    }
                    Meter(value: k.obtained / Double(k.maxPoints), color: k.obtained == 0 ? Theme.warning : Theme.matcha, height: 6)
                    Text(k.desc).font(.caption).foregroundStyle(Theme.muted)
                }
            }
        }
    }
    private func fmt(_ v: Double) -> String { v == v.rounded() ? "\(Int(v))" : String(format: "%.1f", v) }
}

/// Both charts on one wheel: the first person inside, the second outside.
private struct SynastryWheel: View {
    let a: Kundli
    let b: Kundli
    @Binding var selection: String?
    @State private var selectionRevision = 0
    @Environment(\.isSimple) private var simple
    private let bodies = ChartDiagram.bodies

    private struct Glyph {
        let planet: String
        let point: CGPoint
    }

    private func placements(_ k: Kundli) -> String {
        "\(k.name): " + bodies.map { "\($0) in \(k.planet($0).sign)" }.formatted(.list(type: .and))
    }

    var body: some View {
        Card {
            CardHeader(title: "Two skies, one wheel")
            Text("\(a.name) inside · \(b.name) outside")
                .font(.caption).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            GeometryReader { geo in
                Canvas { ctx, size in
                    let c = CGPoint(x: size.width / 2, y: size.height / 2)
                    let r = min(size.width, size.height) / 2 - 4
                    // Sign sectors, Aries at the left (east), counter-clockwise like a chart.
                    for s in 0..<12 {
                        let a0 = Angle.degrees(180 - Double(s) * 30), a1 = Angle.degrees(180 - Double(s + 1) * 30)
                        var sector = Path()
                        sector.addArc(center: c, radius: r, startAngle: a0, endAngle: a1, clockwise: true)
                        sector.addArc(center: c, radius: r * 0.82, startAngle: a1, endAngle: a0, clockwise: false)
                        sector.closeSubpath()
                        ctx.fill(sector, with: .color(s % 2 == 0 ? Theme.sunken : Theme.secondary))
                        let mid = Angle.degrees(180 - Double(s) * 30 - 15).radians
                        ctx.draw(Text(Theme.signGlyphs[s]).font(.caption2).foregroundStyle(Theme.muted),
                                 at: CGPoint(x: c.x + cos(mid) * r * 0.91, y: c.y + sin(mid) * r * 0.91))
                    }
                    ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r * 0.5, y: c.y - r * 0.5, width: r, height: r)),
                               with: .color(Theme.border), lineWidth: 1)
                    for glyph in glyphs(in: size) {
                        let pt = glyph.point
                        ctx.opacity = selection == nil || selection == glyph.planet ? 1 : 0.45
                        // Filled, like every planet glyph in the app; the selection ring and dimming
                        // below mark the chosen planet.
                        let circle = Path(ellipseIn: CGRect(x: pt.x - 11, y: pt.y - 11, width: 22, height: 22))
                        ctx.fill(circle, with: .color(Theme.planet(glyph.planet)))
                        ctx.draw(Text(Theme.glyph(glyph.planet)).font(.system(size: 11)).foregroundStyle(.white), at: pt)
                        if selection == glyph.planet {
                            ctx.stroke(Path(ellipseIn: CGRect(x: pt.x - 14, y: pt.y - 14, width: 28, height: 28)),
                                       with: .color(Theme.ink), lineWidth: 1.5)
                        }
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { point in
                    let nearest = glyphs(in: geo.size).min { distance($0.point, point) < distance($1.point, point) }
                    if let nearest, distance(nearest.point, point) <= 11 {
                        select(selection == nearest.planet ? nil : nearest.planet)
                    } else {
                        select(nil)
                    }
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 420)
            .frame(maxWidth: .infinity)
            .accessibilityElement()
            .accessibilityLabel("Both charts on one wheel. \(placements(a)). \(placements(b)).")
            .accessibilityValue(selection.map { "Selected \($0)" } ?? "No planet selected")
            .accessibilityHint("Select a planet to compare its place in both charts.")
            .accessibilityActions {
                ForEach(bodies, id: \.self) { planet in
                    Button("Select \(planet)") { select(planet) }
                }
                if selection != nil { Button("Clear planet selection") { select(nil) } }
            }
            if !simple {
                Menu {
                    ForEach(bodies, id: \.self) { planet in
                        Button(planet) { select(planet) }
                    }
                    if selection != nil { Button("Clear planet selection") { select(nil) } }
                } label: {
                    HStack {
                        Text(selection ?? "Choose a planet")
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.matchaDark)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .background(Theme.secondary, in: RoundedRectangle(cornerRadius: 12))
                }
                .accessibilityLabel("Choose planet for both charts")
                .accessibilityValue(selection ?? "No planet selected")
            }
            if let selection {
                comparisonRow(a, planet: selection)
                comparisonRow(b, planet: selection)
            } else {
                Text(simple ? "Tap a planet to compare its place in both charts." : "Tap a planet or choose one to compare its place in both charts.")
                    .font(.footnote).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .sensoryFeedback(.selection, trigger: selectionRevision)
    }

    private func select(_ planet: String?) {
        guard selection != planet else { return }
        if planet != nil { selectionRevision += 1 }
        selection = planet
    }

    private func comparisonRow(_ chart: Kundli, planet: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(chart.name).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
            if let d1 = chart.vargas["D1"] {
                ChartDiagram.focusLine(planet, in: d1).font(.footnote).foregroundStyle(Theme.muted)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }

    /// Drawing and taps use the same displaced points; the menu offers full-size targets.
    private func glyphs(in size: CGSize) -> [Glyph] {
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        let r = min(size.width, size.height) / 2 - 4
        func place(_ chart: Kundli, radius: CGFloat) -> [Glyph] {
            var placed: [(lon: Double, radius: CGFloat)] = []
            return bodies.sorted(by: { chart.planet($0).longitude < chart.planet($1).longitude }).map { name in
                let lon = chart.planet(name).longitude * .pi / 180
                var ring = radius
                var step = 0
                while step < 6, placed.contains(where: { p in
                    let d = abs(atan2(sin(p.lon - lon), cos(p.lon - lon)))
                    return d * Double(min(p.radius, ring)) < 23 && abs(p.radius - ring) < 22
                }) {
                    step += 1
                    ring = radius + CGFloat(step % 2 == 1 ? -1 : 1) * CGFloat((step + 1) / 2) * 23
                }
                placed.append((lon, ring))
                return Glyph(planet: name, point: CGPoint(x: c.x - cos(lon) * ring, y: c.y + sin(lon) * ring))
            }
        }
        return place(b, radius: r * 0.68) + place(a, radius: r * 0.34)
    }
}
