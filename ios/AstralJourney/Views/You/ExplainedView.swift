import AstralEngine
import SwiftUI

/// "Your chart, explained": the one reading of the chart, in four parts (who you are, your life
/// area by area, what you're made of, when), topic by topic (`AstralEngine.reading`). Story & Yogas
/// lives here now (FB-08 C1): the placements, the yogas, and in Detailed the doshas. The
/// signatures open it; the specialist ones sit with the topic they speak to and show in Detailed
/// only. Tapping a sentence opens the facts and rule behind it and the exact working (FB-08 C3).
/// Sentences that rest on an uncertain birth time say so.
struct ExplainedView: View {
    let chart: Kundli
    @Environment(AppModel.self) private var model
    @State private var reading: Reading?
    @State private var shadbala: Shadbala?
    @State private var saving = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Key: Hashable {
        let birth: BirthInput
        let accuracy: TimeAccuracy?
        let today: String
        let clockRevision: Int
        let running: Dashas.Running?
        let sadeSati: SadeSati
        /// The life scan arrives after the chart; Sade Sati's dates come from it.
        let lifeWindows: Int
    }

    var body: some View {
        Screen(title: "Your chart, explained",
               about: "Plain sentences from your chart. Tap one to see the facts and the traditional rule behind it. Tendencies, not fate.",
               scrollKey: "explained", glossary: true) {
            if let reading {
                let topics = reading.topics.filter { !$0.statements.isEmpty || $0.omitted != nil }
                // The four parts, each named once above its first topic.
                let opens = Dictionary(Reading.parts.compactMap { part in
                    topics.first { part.topics.contains($0.id) }.map { ($0.id, part.title) }
                }, uniquingKeysWith: { a, _ in a })
                ScrollViewReader { proxy in
                    VStack(alignment: .leading, spacing: 18) {
                        JumpBar(topics: topics) { id in
                            withAnimation(reduceMotion ? nil : .snappy) { proxy.scrollTo(id, anchor: .top) }
                        }
                        ForEach(topics) { t in
                            VStack(alignment: .leading, spacing: 10) {
                                if let part = opens[t.id] {
                                    Eyebrow(part, color: Theme.matchaDark)
                                        .padding(.top, t.id == topics.first?.id ? 0 : 14)
                                        .accessibilityAddTraits(.isHeader)
                                }
                                TopicCard(topic: t, chart: chart)
                            }
                            .id(t.id)
                        }
                    }
                }
                Button { saving = true } label: {
                    Label("Save this reading", systemImage: "square.and.arrow.down").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered).tint(Theme.matchaDark)
                Text("Every number comes from your chart as calculated. These are tendencies, not predictions.")
                    .font(.caption).foregroundStyle(Theme.faint)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Placeholder(symbol: "text.quote", title: "Reading your chart…")
            }
        }
        .task(id: Key(birth: chart.birthInput, accuracy: model.active?.timeAccuracy, today: model.today,
                      clockRevision: model.clockRevision, running: chart.dashas.currentRunning, sadeSati: chart.sadeSati,
                      lifeWindows: chart.lifeEvents.windows.count)) { await load() }
        .toolbar {
            if reading != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { saving = true } label: { Label("Save reading", systemImage: "square.and.arrow.down") }
                }
            }
        }
        .sheet(isPresented: $saving) {
            if let reading, let shadbala { SaveReadingView(reading: reading, chart: chart, shadbala: shadbala, profile: model.active) }
        }
    }

    private func load() async {
        let strength = await model.strength(for: chart)
        guard !Task.isCancelled else { return }
        let accuracy = model.active?.timeAccuracy ?? .exact
        var time = ReadingTime.known
        if let birth = model.active?.birth {
            // How long the rising sign holds, and how fast the dasha dates move, around this time.
            let w = accuracy.scrubWindow
            let s = await Task.detached { AstralEngine.sensitivity(birth, windowMinutes: w, at: AppClock.now) }.value
            guard !Task.isCancelled else { return }
            let lagna = s.factors.first { $0.key == "lagna" }?.stableMinutes
            switch accuracy {
            case .unknown: time = ReadingTime(certainty: .unknown)
            case .approx, .rectified:
                time = ReadingTime(certainty: .approximate(windowMinutes: w), ascendantStableMinutes: lagna,
                                   dashaDaysPerMinute: s.dashaShiftDaysPerMinute)
            case .exact: time = ReadingTime(certainty: .known, ascendantStableMinutes: lagna)
            }
        }
        let k = chart, sb = strength.shadbala, hs = strength.houses, t = time
        let today = model.today
        let result = await Task.detached { AstralEngine.reading(for: k, shadbala: sb, houses: hs, time: t, today: today) }.value
        guard !Task.isCancelled else { return }
        reading = result
        shadbala = sb
        #if DEBUG
        // `-AJSaveReading` writes the default PDF and text to the app's temporary directory, so the
        // two can be compared outside the app.
        if ProcessInfo.processInfo.arguments.contains("-AJSaveReading") {
            let p = model.active
            let doc = SaveReading.document(result, chart: chart, shadbala: sb, profile: p, name: p?.relation == .me ? p?.birth.name : nil,
                                           birth: ProcessInfo.processInfo.arguments.contains("-AJSaveBirth"),
                                           why: ProcessInfo.processInfo.arguments.contains("-AJSaveWhy"))
            try? ReadingPDFRenderer.data(doc).write(to: URL.temporaryDirectory.appendingPathComponent("reading-check.pdf"))
            try? doc.plainText.write(to: URL.temporaryDirectory.appendingPathComponent("reading-check.txt"), atomically: true, encoding: .utf8)
        }
        // `-AJSaveSheet` opens the save sheet, for design review.
        if ProcessInfo.processInfo.arguments.contains("-AJSaveSheet") { saving = true }
        #endif
    }
}

/// The icon each topic carries in its header and in the jump bar.
private func topicIcon(_ id: String) -> String {
    switch id {
    case "glance": "sparkles"
    case "self": "person.crop.circle"
    case "home": "house"
    case "love": "heart"
    case "relationships": "person.2"
    case "work": "briefcase"
    case "resources": "leaf"
    case "fortune": "book.closed"
    case "courage": "flame"
    case "change": "arrow.triangle.2.circlepath"
    case "retreat": "moon.stars"
    case "planets": "circle.hexagongrid"
    case "yogas": "link"
    case "period": "hourglass"
    default: "circle"
    }
}

/// A row of topic icons at the top, to jump to any topic.
private struct JumpBar: View {
    let topics: [Reading.Topic]
    let jump: (String) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(topics) { t in
                    Button { jump(t.id) } label: {
                        Label(t.id == "period" ? "Chapter" : t.title.components(separatedBy: ",").first ?? t.title, systemImage: topicIcon(t.id))
                            .font(.footnote.weight(.semibold))
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(Theme.secondary, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.matchaDark)
                    .accessibilityLabel("Go to \(t.title)")
                }
            }
        }
        // Fades out at the trailing edge, so the row reads as one that scrolls and never runs
        // under the Duo's clock strip.
        .mask {
            HStack(spacing: 0) {
                Color.black
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 28)
            }
        }
    }
}

private struct TopicCard: View {
    let topic: Reading.Topic
    let chart: Kundli
    @Environment(\.isSimple) private var simple

    /// The sentences shown: the specialist signatures wait for Detailed.
    private var statements: [Reading.Statement] { topic.statements.filter { !(simple && $0.specialist) } }

    /// The birth-time note most of the topic shares, said once at the top instead of under every sentence.
    private var shared: String? {
        let notes = statements.compactMap(\.timeNote)
        let counts = Dictionary(notes.map { ($0, 1) }, uniquingKeysWith: +)
        return counts.filter { $0.value >= 2 }.max { $0.value < $1.value }?.key
    }

    private var idea: Reading.Statement? { topic.idea.flatMap { id in statements.first { $0.id == id } } }

    var body: some View {
        Card {
            // The header: the topic's icon and title, and its houses lit on the small chart.
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: topicIcon(topic.id))
                    .font(.title3)
                    .foregroundStyle(Theme.matcha)
                    .frame(width: 40, height: 40)
                    .background(Theme.matchaPale.opacity(0.6), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .accessibilityHidden(true)
                Text(topic.title).font(.serif(.title3, weight: .semibold)).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 8)
                if !topic.litHouses.isEmpty {
                    HouseChart(lit: Set(topic.litHouses))
                        .frame(width: 52, height: 52)
                        .accessibilityLabel("Your \(topic.litHouses.map(ordinal).formatted(.list(type: .and))) house")
                }
            }
            if topic.id == "glance" { GlanceVisual(chart: chart) }
            if topic.id == "period" { ChapterTape(chart: chart) }
            if let shared {
                Label(shared, systemImage: "clock").font(.footnote).foregroundStyle(Theme.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let idea { StatementRow(statement: idea, sharedNote: shared, style: .idea) }
            if topic.id == "planets" {
                PlanetCards(statements: statements.filter { $0.id != idea?.id }, sharedNote: shared)
            } else {
                ForEach(Array(statements.filter { $0.id != idea?.id }.enumerated()), id: \.element.id) { i, s in
                    if i > 0 || idea != nil { Divider() }
                    StatementRow(statement: s, sharedNote: shared,
                                 style: s.source == Reading.placementSource ? .quote : .plain)
                }
            }
            if let omitted = topic.omitted {
                Label(omitted, systemImage: "clock.badge.questionmark")
                    .font(.footnote).foregroundStyle(Theme.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// The North Indian chart in miniature, its topic's houses lit.
private struct HouseChart: View {
    let lit: Set<Int>
    static let shapes: [[(CGFloat, CGFloat)]] = [
        [(0.5, 0), (0.75, 0.25), (0.5, 0.5), (0.25, 0.25)], [(0, 0), (0.5, 0), (0.25, 0.25)], [(0, 0), (0.25, 0.25), (0, 0.5)],
        [(0, 0.5), (0.25, 0.25), (0.5, 0.5), (0.25, 0.75)], [(0, 0.5), (0.25, 0.75), (0, 1)], [(0, 1), (0.25, 0.75), (0.5, 1)],
        [(0.5, 1), (0.25, 0.75), (0.5, 0.5), (0.75, 0.75)], [(0.5, 1), (0.75, 0.75), (1, 1)], [(1, 1), (0.75, 0.75), (1, 0.5)],
        [(1, 0.5), (0.75, 0.75), (0.5, 0.5), (0.75, 0.25)], [(1, 0.5), (0.75, 0.25), (1, 0)], [(1, 0), (0.75, 0.25), (0.5, 0)],
    ]

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height)
            func p(_ u: CGFloat, _ v: CGFloat) -> CGPoint { CGPoint(x: s * u, y: s * v) }
            for h in lit where (1...12).contains(h) {
                var path = Path()
                let pts = Self.shapes[h - 1].map { p($0.0, $0.1) }
                path.addLines(pts); path.closeSubpath()
                ctx.fill(path, with: .color(Theme.matcha.opacity(0.55)))
            }
            var lines = Path()
            lines.addRect(CGRect(x: 0, y: 0, width: s, height: s))
            lines.move(to: p(0, 0)); lines.addLine(to: p(1, 1)); lines.move(to: p(1, 0)); lines.addLine(to: p(0, 1))
            lines.move(to: p(0.5, 0)); lines.addLine(to: p(1, 0.5)); lines.addLine(to: p(0.5, 1)); lines.addLine(to: p(0, 0.5)); lines.closeSubpath()
            ctx.stroke(lines, with: .color(Theme.faint.opacity(0.6)), lineWidth: 0.8)
        }
    }
}

/// Your signatures, drawn: the rising sign, Moon and Sun as tiles (with the Western sign where it
/// differs), then the birth star and the Moon at birth on a night card.
private struct GlanceVisual: View {
    let chart: Kundli
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let star = chart.signatures.birthStar, phase = chart.signatures.lunarPhase
        let shift = chart.signatures.zodiacShift.bodies
        let tiles = [("Rising", "Ascendant", chart.ascendant.sign, "how you meet the world"),
                     ("Moon", "Moon", chart.planet("Moon").sign, "the mind and heart"), ("Sun", "Sun", chart.planet("Sun").sign, "the core self")]
        VStack(alignment: .leading, spacing: 12) {
            let row = ForEach(tiles, id: \.0) { t in
                VStack(alignment: .leading, spacing: 2) {
                    Eyebrow(t.0)
                    Text(t.2).font(.serif(.title3, weight: .semibold)).foregroundStyle(Theme.ink)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Text(t.3).font(.caption).foregroundStyle(Theme.muted)
                    if let w = shift[t.1], w.tropicalSign != t.2 {
                        Text("\(w.tropicalSign) in Western").font(.caption2).foregroundStyle(Theme.faint).padding(.top, 2)
                    }
                }
                .padding(12)
                // The three tiles share one height, however their words wrap.
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Theme.sunken, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .accessibilityElement(children: .combine)
            }
            if type.isAccessibilitySize { VStack(spacing: 8) { row } } else {
                HStack(alignment: .top, spacing: 8) { row }.fixedSize(horizontal: false, vertical: true)
            }
            // The birth star on its own patch of night sky; stacked at the largest text sizes.
            let card = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                                : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
            card {
                BirthMoon(illumination: phase.illumination, waxing: phase.waxing).frame(width: 44, height: 44)
                    .accessibilityLabel("\(phase.phase), \(Int((phase.illumination * 100).rounded()))% lit")
                VStack(alignment: .leading, spacing: 2) {
                    Eyebrow("Born under the star", color: Theme.gold)
                    Text(star.nakshatra).font(.serif(.title2, weight: .semibold)).foregroundStyle(Theme.nightInk)
                    Text(star.stars).font(.caption.italic()).foregroundStyle(Theme.gold)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // The name sound: the syllable traditionally used to begin a name.
                let sound = type.isAccessibilitySize ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
                                                     : AnyLayout(VStackLayout(spacing: 0))
                sound {
                    Text(star.nameSyllable).font(.serif(.largeTitle, weight: .semibold)).foregroundStyle(Theme.gold)
                    Text("name sound").font(.caption2.weight(.medium)).foregroundStyle(Theme.gold.opacity(0.85))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Name sound, \(star.nameSyllable): the syllable traditionally used to begin a name")
            }
            .padding(14)
            .background { StarField().background(Theme.night).accessibilityHidden(true) }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}

/// A few quiet stars behind the birth-star card.
private struct StarField: View {
    var body: some View {
        Canvas { ctx, size in
            var state: UInt64 = 7
            func next() -> Double {
                state = state &* 6364136223846793005 &+ 1442695040888963407
                return Double(state >> 33) / Double(1 << 31)
            }
            for _ in 0..<40 {
                let x = next() * size.width, y = next() * size.height, r = 0.4 + next() * 1.2
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)), with: .color(.white.opacity(0.2 + next() * 0.45)))
            }
        }
    }
}

/// The Moon as it was at birth: lit from the right while waxing, from the left while waning.
private struct BirthMoon: View {
    let illumination: Double
    let waxing: Bool

    var body: some View {
        Canvas { ctx, size in
            let r = min(size.width, size.height) / 2, c = CGPoint(x: size.width / 2, y: size.height / 2)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(.black.opacity(0.35)))
            let k = max(0, min(1, illumination)), side: CGFloat = waxing ? 1 : -1
            var lit = Path()
            lit.move(to: CGPoint(x: c.x, y: c.y - r))
            for i in 1...40 { let t = CGFloat.pi * CGFloat(i) / 40; lit.addLine(to: CGPoint(x: c.x + side * r * sin(t), y: c.y - r * cos(t))) }
            let e = r * abs(1 - 2 * k), bulge: CGFloat = k < 0.5 ? side : -side
            for i in 1...40 { let t = CGFloat.pi * CGFloat(i) / 40; lit.addLine(to: CGPoint(x: c.x + bulge * e * sin(t), y: c.y + r * cos(t))) }
            lit.closeSubpath()
            ctx.fill(lit, with: .color(Color(red: 0.95, green: 0.92, blue: 0.82)))
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.25)), lineWidth: 0.6)
        }
    }
}

/// The Mahadashas to scale, coloured by their planet, with today marked.
private struct ChapterTape: View {
    let chart: Kundli

    var body: some View {
        let periods = AstralEngine.dashaPeriods(for: chart)
        let dates = periods.filter { $0.start == $0.mdStart }.map { ($0.mahadasha, $0.mdStart, $0.mdEnd) }
        let start = dates.first?.1 ?? AppClock.now, end = dates.last?.2 ?? AppClock.now
        let total = max(1, end.timeIntervalSince(start))
        VStack(alignment: .leading, spacing: 4) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    HStack(spacing: 1.5) {
                        ForEach(dates, id: \.1) { lord, s, e in
                            Theme.planet(lord)
                                .frame(width: max(2, geo.size.width * e.timeIntervalSince(s) / total - 1.5))
                                .overlay {
                                    if geo.size.width * e.timeIntervalSince(s) / total > 26 {
                                        Text(Theme.glyph(lord)).font(.caption).foregroundStyle(.white)
                                    }
                                }
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    let here = geo.size.width * max(0, min(1, AppClock.now.timeIntervalSince(start) / total))
                    Rectangle().fill(Theme.ink).frame(width: 2, height: 34).offset(x: here - 1)
                }
            }
            .frame(height: 26)
            HStack {
                Text(start.formatted(.dateTime.year())); Spacer(); Text("Now").fontWeight(.semibold); Spacer(); Text(end.formatted(.dateTime.year()))
            }
            .font(.caption2).foregroundStyle(Theme.faint)
        }
        .accessibilityElement()
        .accessibilityLabel("Your life's chapters: " + dates.map { "\($0.0) from \($0.1.formatted(.dateTime.year()))" }.joined(separator: ", "))
    }
}

/// Your planets as cards with their glyphs: two across where there's room.
private struct PlanetCards: View {
    let statements: [Reading.Statement]
    let sharedNote: String?
    @ScaledMetric(relativeTo: .body) private var cardWidth = 300.0

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: cardWidth), spacing: 12, alignment: .top)], spacing: 12) {
            ForEach(statements) { s in
                let planet = s.id.components(separatedBy: ".").last ?? ""
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        PlanetGlyph(planet: planet, size: 28)
                        Text(s.title ?? planet).font(.serif(.headline, weight: .semibold)).foregroundStyle(Theme.ink)
                    }
                    StatementRow(statement: s, sharedNote: sharedNote, style: .card)
                }
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Theme.sunken, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }
}

private struct StatementRow: View {
    enum Style { case plain, idea, quote, card }
    let statement: Reading.Statement
    /// The topic's shared birth-time note: a sentence carrying it is only marked, not repeated.
    var sharedNote: String?
    var style: Style = .plain
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Beside the chart on a wide display: opening a sentence lights its planets there.
    @Environment(\.showInReference) private var showInReference
    @Environment(\.hasReference) private var hasReference
    /// The evidence, opened by tapping the sentence; closed at first in both depths. `-AJOpenWhy`
    /// (debug) opens every one, for design review.
    @State private var open = Self.openAll
    #if DEBUG
    private static let openAll = ProcessInfo.processInfo.arguments.contains("-AJOpenWhy")
    #else
    private static let openAll = false
    #endif

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // The sentence is the control: a quiet chevron marks it, VoiceOver hears "Shows why".
            Button {
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { open.toggle() }
                if hasReference { showInReference(open ? statement.planets : []) }
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    sentence.frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.down")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.faint)
                        .rotationEffect(.degrees(open ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(open ? "Hides why" : "Shows why")
            if let note = statement.timeNote {
                Label(note == sharedNote ? "Depends on the birth time" : note, systemImage: "clock")
                    .font(.caption).foregroundStyle(Theme.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if open {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(statement.facts, id: \.self) { fact in
                        Text(fact).font(.footnote).foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text("Rule: \(statement.source)").font(.caption).foregroundStyle(Theme.faint)
                        .fixedSize(horizontal: false, vertical: true)
                    CalculationLink(calculation: statement.calculation)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 12)
                .overlay(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 1).fill(Theme.matchaPale).frame(width: 2).accessibilityHidden(true)
                }
                .transition(.opacity)
            }
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder private var sentence: some View {
        switch style {
        case .idea:
            Text(statement.text).font(.serif(.title3, weight: .semibold)).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        case .quote:
            // A placement reading, set apart with a bar in its planet's colour.
            HStack(alignment: .top, spacing: 12) {
                RoundedRectangle(cornerRadius: 1.5).fill(quoteColour).frame(width: 3)
                VStack(alignment: .leading, spacing: 4) {
                    if let title = statement.title { Eyebrow(title) }
                    Text(statement.text).font(.serif(.body).italic()).foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        case .card:
            Text(statement.text).font(.subheadline).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        case .plain:
            VStack(alignment: .leading, spacing: 4) {
                if let title = statement.title {
                    Text(title).font(.serif(.headline, weight: .semibold)).foregroundStyle(Theme.ink)
                }
                Text(statement.text).font(.body).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var quoteColour: Color {
        let planets = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu"]
        return planets.first { statement.title?.contains($0) == true }.map(Theme.planet) ?? Theme.matcha
    }
}

/// "Show calculation": the exact working, pushed on top of the reading so going back returns to
/// the same sentence. It never changes the Chart tab's selection, so on the Duo the reading stays
/// in its pane underneath.
private struct CalculationLink: View {
    let calculation: Reading.Calculation

    var body: some View {
        Group {
            switch calculation {
            case .planet(let p): NavigationLink(value: PlanetRef(name: p)) { label("\(p) in full") }
            case .planets, .houses: NavigationLink(value: Destination.blueprint) { label("Strength") }
            case .dashas: NavigationLink(value: Destination.dashas) { label("Dashas") }
            case .story, .signatures: EmptyView()   // the facts above are the working
            }
        }
        .font(.footnote.weight(.semibold))
        .tint(Theme.matchaDark)
    }

    private func label(_ where_: String) -> some View {
        Label("Show calculation · \(where_)", systemImage: "arrow.right.circle")
    }
}
