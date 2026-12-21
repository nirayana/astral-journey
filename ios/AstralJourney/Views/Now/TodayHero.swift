import AstralEngine
import SwiftUI
import TipKit

/// The night palette the hero is drawn in, in light mode and dark alike.
enum Night {
    static let base = Color(hex: 0x131B16)
    static let raised = Color(hex: 0x1A241E)
    static let ink = Color(hex: 0xEFEBDF)
    static let muted = Color(hex: 0xA3AC9D)
    static let gold = Color(hex: 0xE9D8A6)
    static let line = Color(hex: 0xEFEBDF).opacity(0.12)
    static let ok = Color(hex: 0x8FBF83)
    static let no = Color(hex: 0xD99586)
    static let glyph = Color(hex: 0xCFCABB)
    /// Saturn's indigo is too dark on the night sky; everything else keeps its colour.
    static func planet(_ name: String) -> Color { name == "Saturn" ? Color(hex: 0x5B6CC6) : Theme.planet(name) }
}

/// A deep green sky with a few fixed stars, and a faint gold light that warms with the day.
struct NightSky: View {
    var warmth: Double = 0

    private static let stars: [(x: CGFloat, y: CGFloat, r: CGFloat, opacity: Double, gold: Bool)] = [
        (0.12, 0.18, 1, 0.55, false), (0.72, 0.12, 1, 0.45, false), (0.88, 0.64, 1.2, 0.4, false),
        (0.34, 0.82, 1, 0.35, false), (0.56, 0.44, 1, 0.25, false), (0.06, 0.70, 1.3, 0.5, true),
        (0.47, 0.06, 0.9, 0.3, false), (0.93, 0.28, 1, 0.3, false),
    ]

    var body: some View {
        GeometryReader { g in
            ZStack {
                RadialGradient(colors: [Color(hex: 0x22302A), Night.base], center: .topLeading, startRadius: 0,
                               endRadius: max(g.size.width, g.size.height) * 1.05)
                RadialGradient(colors: [Night.gold.opacity(0.13 * warmth), .clear], center: .topTrailing, startRadius: 0,
                               endRadius: max(g.size.width, g.size.height) * 0.75)
                ForEach(Self.stars.indices, id: \.self) { i in
                    let s = Self.stars[i]
                    Circle().fill(s.gold ? Night.gold.opacity(s.opacity) : Color.white.opacity(s.opacity))
                        .frame(width: s.r * 2, height: s.r * 2)
                        .position(x: s.x * g.size.width, y: s.y * g.size.height)
                }
            }
        }
    }
}

/// Today in one card: the verdict on the left, the planetary hours on the right.
struct TodayHero: View {
    enum Part { case both, verdict, hours }
    let today: DayWindows
    let place: String?
    /// On the open Duo, the verdict and the hours are two cards, one each side of the fold.
    var part: Part = .both
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var reveal = 0.0
    /// The width the hero actually gets: a phone, half the Duo, or a wide iPad pane.
    @State private var width: CGFloat = 0

    private var wide: Bool { width >= 680 && !type.isAccessibilitySize }

    var body: some View {
        // Verdict beside the wheel only where there's room for both; otherwise one above the other.
        let layout = wide ? AnyLayout(HStackLayout(alignment: .center, spacing: 28))
                          : AnyLayout(VStackLayout(alignment: .leading, spacing: 20))
        layout {
            if part != .hours { verdict.frame(maxWidth: .infinity, alignment: .leading) }
            if part != .verdict { hours }
        }
        .padding(wide ? 28 : 20)
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .background(NightSky(warmth: Double(today.level ?? 1) / 3))
        .onAppear {
            guard reveal < 1 else { return }
            if still { reveal = 1 } else { withAnimation(.easeOut(duration: 1.6).delay(0.15)) { reveal = 1 } }
        }
        .onChange(of: still) { _, reduced in
            guard reduced else { return }
            withAnimation(nil) { reveal = 1 }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.black.opacity(0.35), lineWidth: 1))
        .shadow(color: .black.opacity(0.14), radius: 18, y: 8)
    }

    /// The planetary hours: the wheel and the next hour.
    private var hours: some View {
        VStack(spacing: 10) {
            NightHoraWheel(today: today, reveal: reveal)
                .aspectRatio(1.22, contentMode: .fit)
            NextHoraLabel(today: today).opacity(reveal)
        }
        .frame(maxWidth: wide && part == .both ? 360 : .infinity)
    }

    private var eyebrow: String {
        var parts = [today.weekday]
        let c = today.date.split(separator: "-").compactMap { Int($0) }
        if c.count == 3, let d = Calendar(identifier: .gregorian).date(from: DateComponents(year: c[0], month: c[1], day: c[2])) {
            parts.append(d.formatted(.dateTime.day().month(.wide).year()))
        }
        if let place, !place.isEmpty { parts.append(place) }
        return parts.joined(separator: " · ").uppercased()
    }

    private var timeZone: TimeZone {
        model.here?.zone
            ?? TimeZone(secondsFromGMT: Int((model.daily?.location.tzOffset ?? 0) * 3600)) ?? .gmt
    }

    private var verdict: some View {
        let level = today.level ?? 1
        return VStack(alignment: .leading, spacing: 12) {
            TodayDateLabel(today: today, eyebrow: eyebrow, timeZone: timeZone)
                .font(.caption2.weight(.semibold)).tracking(1.4).foregroundStyle(Night.muted)
            // The headline names the day on the one scale every screen uses (Theme.levelNames);
            // the tara is the reason beneath it, said once.
            (Text("A ") + Text(Theme.levelNames[level].lowercased()).italic().foregroundColor(Night.gold) + Text(" day"))
                .font(.serif(wide ? .largeTitle : .title, weight: .regular))
                .foregroundStyle(Night.ink)
                .accessibilityAddTraits(.isHeader)
            if let tara = today.tara {
                Text(Self.reason(tara))
                    .font(.subheadline).foregroundStyle(Night.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Text(tara.meaning).foregroundStyle(Night.ink.opacity(0.92)).fixedSize(horizontal: false, vertical: true)
            }
            FlowLayout(spacing: 8) {
                if let cb = today.chandraBala {
                    chip(cb.good, "Chandra Bala · Moon \(ordinal(cb.house)) from yours",
                         spoken: "Chandra Bala, \(cb.good ? "supportive" : "not supportive"), Moon \(ordinal(cb.house)) from yours")
                }
                if let moon = today.moon {
                    let changed = today.nakshatraChange.map { $0.at <= today.now } ?? false
                    chip(nil, "Moon in \(moon.nakshatra) · \(moon.sign)\(changed ? " · now" : "")")
                }
            }
            .padding(.top, 2)
            // The level as a count of four, with its place on the scale in words.
            HStack(spacing: 6) {
                ForEach(0..<4, id: \.self) { i in
                    Capsule().fill(i <= level ? Night.gold : Night.ink.opacity(0.14)).frame(width: 22, height: 4)
                }
                Text("\(level + 1) of 4").font(.caption).foregroundStyle(Night.muted).padding(.leading, 4)
            }
            .padding(.top, 4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Day level")
            .accessibilityValue("\(Theme.levelNames[level]), \(level + 1) of 4")
        }
    }

    /// "Sampat, the star of wealth · 11th from your birth star".
    static func reason(_ tara: Tara) -> String {
        let english = tara.english.lowercased()
        let star = english.hasSuffix("friend") ? "the star of a \(english)" : "the star of \(english)"
        return "\(tara.name), \(star) · \(ordinal(tara.count ?? tara.number)) from your birth star"
    }

    private func chip(_ good: Bool?, _ text: String, neutral: String = "☽\u{FE0E}", spoken: String? = nil) -> some View {
        HStack(spacing: 6) {
            switch good {
            case true?: Text("✓").fontWeight(.bold).foregroundStyle(Night.ok)
            case false?: Text("✕").fontWeight(.bold).foregroundStyle(Night.no)
            case nil: Text(neutral).fontWeight(.bold).foregroundStyle(Night.muted)
            }
            Text(text).foregroundStyle(Night.ink)
        }
        .font(.caption)
        .padding(.horizontal, 11).padding(.vertical, 6)
        .background(Night.ink.opacity(0.07), in: Capsule())
        .overlay(Capsule().stroke(Night.line, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken ?? text)
    }
}

/// Only the date line follows the clock, so it can name the remaining night after local midnight.
private struct TodayDateLabel: View {
    let today: DayWindows
    let eyebrow: String
    let timeZone: TimeZone
    @Environment(TodayClock.self) private var clock

    var body: some View {
        Text(eyebrow + suffix)
    }

    private var suffix: String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let local = calendar.dateComponents([.year, .month, .day], from: date(ms: clock.milliseconds))
        let civilDate = String(format: "%04d-%02d-%02d", local.year ?? 0, local.month ?? 0, local.day ?? 0)
        let beforeSunrise = civilDate > today.date && clock.milliseconds < today.nextSunrise.start
        return beforeSunrise ? " · until\u{00A0}sunrise\u{00A0}\(today.nextSunrise.startLabel)".uppercased() : ""
    }
}

/// The next ruler changes with the shared clock, without invalidating the hero's verdict.
private struct NextHoraLabel: View {
    let today: DayWindows
    @Environment(TodayClock.self) private var clock

    var body: some View {
        if let current = today.horas.first(where: { $0.start <= clock.milliseconds && clock.milliseconds < $0.end }),
           let next = today.horas.first(where: { $0.start >= current.end }) {
            (Text("Next · ").foregroundColor(Night.muted) + Text(next.ruler).foregroundColor(Night.planet(next.ruler))
                + Text(" at \(next.startLabel) · \(next.quality)").foregroundColor(Night.muted))
                .font(.caption).multilineTextAlignment(.center)
        }
    }
}

/// The 24 planetary hours on a ring: day across the top from sunrise to sunset, night beneath,
/// the day's windows on an inner track, and a needle at now.
struct NightHoraWheel: View, Animatable {
    let today: DayWindows
    /// 0 to 1: the hours sweep in from sunrise, then the windows and the needle appear.
    var reveal: Double = 1
    var animatableData: Double {
        get { reveal }
        set { reveal = newValue }
    }
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var picked: Hora?
    @State private var adjusted = false

    var body: some View {
        GeometryReader { g in
            let r = min(g.size.height, g.size.width / 1.24) / 2
            let c = CGPoint(x: g.size.width / 2, y: g.size.height / 2)
            let wheel = HoraWheelGeometry(today: today, center: c, radius: r)
            ZStack {
                ClockHoraRing(wheel: wheel, reveal: reveal, picked: picked)
                HoraNeedle(wheel: wheel, reveal: reveal)
                HoraCentre(today: today, picked: picked, reveal: reveal, center: c, radius: r)
            }
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { pick($0, wheel) }
        }
        .sensoryFeedback(.selection, trigger: picked)
        .task(id: picked) {
            guard picked != nil, !adjusted, (try? await Task.sleep(for: .seconds(6))) != nil else { return }
            withAnimation(still ? nil : .snappy) { picked = nil }
        }
        .modifier(HoraAccessibility(today: today, picked: $picked, adjusted: $adjusted))
    }

    /// A tap on the ring selects the hour under it; a tap in the middle or outside clears it.
    private func pick(_ p: CGPoint, _ wheel: HoraWheelGeometry) {
        adjusted = false
        let dx = p.x - wheel.center.x, dy = p.y - wheel.center.y
        let distance = (dx * dx + dy * dy).squareRoot()
        guard distance > wheel.radius * 0.526, distance < wheel.radius * 1.02 else {
            withAnimation(still ? nil : .snappy) { picked = nil }
            return
        }
        var degrees = atan2(dy, dx) * 180 / .pi
        if degrees < 0 { degrees += 360 }
        let ms = degrees >= 180 ? wheel.rise + Int((degrees - 180) / 180 * Double(wheel.set - wheel.rise))
                                : wheel.set + Int(degrees / 180 * Double(wheel.next - wheel.set))
        let hit = today.horas.first { $0.start <= ms && ms < $0.end }
        if hit != nil { HoraTip().invalidate(reason: .actionPerformed) }
        withAnimation(still ? nil : .snappy) { picked = hit == picked ? nil : hit }
    }
}

/// Geometry is shared by the static ring and the small time-sensitive needle layer.
private struct HoraWheelGeometry: Equatable {
    let today: DayWindows
    let center: CGPoint
    let radius: CGFloat

    var rise: Int { today.sunrise.start }
    var set: Int { today.sunset.start }
    var next: Int { today.nextSunrise.start }

    /// Degrees on screen: sunrise at 180 (left), noon at 270 (top), sunset at 360, midnight at 90.
    func angle(_ ms: Int) -> Double {
        ms <= set ? 180 + 180 * Double(ms - rise) / Double(set - rise) : 180 * Double(ms - set) / Double(next - set)
    }

    func point(_ c: CGPoint, _ radius: CGFloat, _ degrees: Double) -> CGPoint {
        CGPoint(x: c.x + radius * cos(degrees * .pi / 180), y: c.y + radius * sin(degrees * .pi / 180))
    }

    func sector(_ c: CGPoint, _ r0: CGFloat, _ r1: CGFloat, _ a0: Double, _ a1: Double) -> Path {
        var p = Path()
        p.addArc(center: c, radius: r1, startAngle: .degrees(a0), endAngle: .degrees(a1), clockwise: false)
        p.addArc(center: c, radius: r0, startAngle: .degrees(a1), endAngle: .degrees(a0), clockwise: true)
        p.closeSubpath()
        return p
    }
}

/// The ring redraws at an hour boundary or a selection, rather than at every needle tick.
private struct ClockHoraRing: View {
    let wheel: HoraWheelGeometry
    let reveal: Double
    let picked: Hora?
    @Environment(TodayClock.self) private var clock

    var body: some View {
        HoraRing(wheel: wheel, reveal: reveal, picked: picked, current: clock.currentHora(in: wheel.today))
            .equatable()
    }
}

private struct HoraRing: View, Equatable {
    let wheel: HoraWheelGeometry
    let reveal: Double
    let picked: Hora?
    let current: Hora?

    var body: some View {
        Canvas { ctx, _ in draw(&ctx) }
    }

    private var settled: Double { max(0, min(1, (reveal - 0.7) / 0.3)) }

    private func draw(_ ctx: inout GraphicsContext) {
        let today = wheel.today, c = wheel.center, r = wheel.radius
        for (i, h) in today.horas.enumerated() {
            var seg = ctx
            seg.opacity = max(0, min(1, reveal * Double(today.horas.count + 2) - Double(i)))
            let a0 = wheel.angle(h.start), a1 = h.end == wheel.set ? 360 : wheel.angle(h.end)
            let on = h == current || h == picked
            let slice = wheel.sector(c, r * 0.705, r * 0.905, a0, a1)
            seg.fill(slice, with: .color(Night.planet(h.ruler).opacity(on ? 0.95 : 0.3)))
            seg.stroke(slice, with: .color(Night.base), lineWidth: 2)
            if h == picked { seg.stroke(wheel.sector(c, r * 0.71, r * 0.9, a0 + 0.6, a1 - 0.6), with: .color(Night.gold), lineWidth: 1.5) }
            seg.draw(Text(Theme.glyphs[h.ruler] ?? "").font(.system(size: r * 0.072)).foregroundColor(on ? .white : Night.glyph),
                     at: wheel.point(c, r * 0.805, (a0 + a1) / 2))
        }
        ctx.opacity = settled
        // The day's windows on an inner track.
        var track = Path()
        track.addArc(center: c, radius: r * 0.642, startAngle: .zero, endAngle: .degrees(360), clockwise: false)
        ctx.stroke(track, with: .color(Night.ink.opacity(0.08)), lineWidth: r * 0.042)
        for w in DayWindow.all(today) {
            ctx.fill(wheel.sector(c, r * 0.621, r * 0.663, wheel.angle(w.start), wheel.angle(w.end)), with: .color(w.color))
        }
        // Horizon, with sunrise and sunset at its ends.
        var horizon = Path()
        horizon.move(to: CGPoint(x: c.x - r * 1.17, y: c.y))
        horizon.addLine(to: CGPoint(x: c.x + r * 1.17, y: c.y))
        ctx.stroke(horizon, with: .color(Night.ink.opacity(0.22)), style: StrokeStyle(lineWidth: 1, dash: [2, 4]))
        let small = Font.system(size: r * 0.047, weight: .medium)
        ctx.draw(Text(today.sunrise.startLabel).font(.system(size: r * 0.063)).foregroundColor(Night.ink),
                 at: CGPoint(x: c.x - r * 0.94, y: c.y - r * 0.05), anchor: .bottomTrailing)
        ctx.draw(Text("SUNRISE").font(small).tracking(1).foregroundColor(Night.muted),
                 at: CGPoint(x: c.x - r * 0.94, y: c.y + r * 0.04), anchor: .topTrailing)
        ctx.draw(Text(today.sunset.startLabel).font(.system(size: r * 0.063)).foregroundColor(Night.ink),
                 at: CGPoint(x: c.x + r * 0.94, y: c.y - r * 0.05), anchor: .bottomLeading)
        ctx.draw(Text("SUNSET").font(small).tracking(1).foregroundColor(Night.muted),
                 at: CGPoint(x: c.x + r * 0.94, y: c.y + r * 0.04), anchor: .topLeading)
        ctx.draw(Text("NOON").font(small).tracking(1).foregroundColor(Night.muted), at: CGPoint(x: c.x, y: c.y - r * 0.96))
        ctx.draw(Text("MIDNIGHT").font(small).tracking(1).foregroundColor(Night.muted), at: CGPoint(x: c.x, y: c.y + r * 0.96))
        // Centre.
        let disc = Path(ellipseIn: CGRect(x: c.x - r * 0.526, y: c.y - r * 0.526, width: r * 1.052, height: r * 1.052))
        ctx.fill(disc, with: .color(Night.raised))
        ctx.stroke(disc, with: .color(Night.line), lineWidth: 1)
    }
}

private struct HoraNeedle: View {
    let wheel: HoraWheelGeometry
    let reveal: Double
    @Environment(TodayClock.self) private var clock

    var body: some View {
        let now = clock.milliseconds
        let settled = max(0, min(1, (reveal - 0.7) / 0.3))
        if now >= wheel.rise && now < wheel.next {
            Canvas { ctx, _ in
                var needle = Path()
                needle.move(to: wheel.point(wheel.center, wheel.radius * 0.547, wheel.angle(now)))
                needle.addLine(to: wheel.point(wheel.center, wheel.radius * 0.937, wheel.angle(now)))
                ctx.opacity = settled
                ctx.stroke(needle, with: .color(Night.gold), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
            Pulse().frame(width: 10, height: 10)
                .position(wheel.point(wheel.center, wheel.radius * 0.937, wheel.angle(now))).opacity(settled)
        }
    }
}

private struct HoraCentre: View {
    let today: DayWindows
    let picked: Hora?
    let reveal: Double
    let center: CGPoint
    let radius: CGFloat
    @Environment(TodayClock.self) private var clock
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        if let h = picked ?? clock.currentHora(in: today) {
            VStack(spacing: radius * 0.03) {
                Text("HORA OF").font(.system(size: radius * 0.055, weight: .medium)).tracking(2).foregroundStyle(Night.muted)
                Text(h.ruler).font(.system(size: radius * 0.18, weight: .regular, design: .serif)).foregroundStyle(Night.ink)
                    .contentTransition(still ? .identity : .opacity)
                Text(picked == nil ? "until \(h.endLabel)" : "\(h.startLabel)–\(h.endLabel)")
                    .font(.system(size: radius * 0.063, weight: .semibold)).foregroundStyle(Night.planet(h.ruler))
                Text(h.quality).font(.system(size: radius * 0.055)).foregroundStyle(Night.muted)
                    .multilineTextAlignment(.center).frame(width: radius * 0.9)
            }
            .position(center)
            .opacity(reveal)
        }
    }
}

private struct HoraAccessibility: ViewModifier {
    let today: DayWindows
    @Binding var picked: Hora?
    @Binding var adjusted: Bool
    @Environment(TodayClock.self) private var clock
    @Environment(\.accessibilityReduceMotion) private var still

    func body(content: Content) -> some View {
        let current = clock.currentHora(in: today)
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Planetary hours")
            .accessibilityValue(value(current))
            .accessibilityHint("Swipe up or down to step through the day's 24 hours, each ruled by a planet.")
            .accessibilityAdjustableAction { direction in
                guard let hour = picked ?? current, let index = today.horas.firstIndex(of: hour) else { return }
                let step: Int
                switch direction {
                case .increment: step = 1
                case .decrement: step = -1
                @unknown default: return
                }
                let next = min(today.horas.count - 1, max(0, index + step))
                adjusted = true
                HoraTip().invalidate(reason: .actionPerformed)
                withAnimation(still ? nil : .snappy) { picked = today.horas[next] }
            }
    }

    private func value(_ current: Hora?) -> String {
        var parts = current.map { ["Now the hour of \($0.ruler), \($0.startLabel) to \($0.endLabel), \($0.quality)"] } ?? []
        if let picked, picked != current {
            parts.append("Selected, the hour of \(picked.ruler), \(picked.startLabel) to \(picked.endLabel), \(picked.quality)")
        }
        return parts.joined(separator: ". ")
    }
}

/// A slowly breathing dot for the needle's tip.
private struct Pulse: View {
    @State private var big = false
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        Circle().fill(Night.gold)
            .scaleEffect(big ? 1.4 : 0.8)
            .animation(still ? nil : .easeInOut(duration: 1.2).repeatForever(autoreverses: true), value: big)
            .onAppear { big = !still }
            .onChange(of: still) { _, reduced in big = !reduced }
    }
}

/// Rahu Kaal, Yamaganda, Gulika and Abhijit, with their colours and a line each.
struct DayWindow: Identifiable {
    let id: String
    let name: String
    let color: Color
    let good: Bool
    let note: String
    let start: Int
    let end: Int
    let startLabel: String
    let endLabel: String

    static func all(_ t: DayWindows) -> [DayWindow] {
        var out = [
            DayWindow(id: "rahu", name: "Rahu Kaal", color: Color(hex: 0xC9776A), good: false,
                      note: "Avoid launches, signatures and setting out.", start: t.rahuKaal.start, end: t.rahuKaal.end,
                      startLabel: t.rahuKaal.startLabel, endLabel: t.rahuKaal.endLabel),
            DayWindow(id: "yama", name: "Yamaganda", color: Color(hex: 0xD9ABA0), good: false,
                      note: "Unfavourable for new ventures.", start: t.yamaganda.start, end: t.yamaganda.end,
                      startLabel: t.yamaganda.startLabel, endLabel: t.yamaganda.endLabel),
            DayWindow(id: "gulika", name: "Gulika Kaal", color: Color(hex: 0xB9AFA4), good: false,
                      note: "What begins now tends to repeat: fine for habits, not endings.", start: t.gulika.start,
                      end: t.gulika.end, startLabel: t.gulika.startLabel, endLabel: t.gulika.endLabel),
        ]
        if t.abhijit.observed {
            out.append(DayWindow(id: "abhijit", name: "Abhijit Muhurta", color: Color(hex: 0xD9B45A), good: true,
                                 note: "The victorious midday window. Good for starting anything.", start: t.abhijit.start,
                                 end: t.abhijit.end, startLabel: t.abhijit.startLabel, endLabel: t.abhijit.endLabel))
        }
        return out.sorted { $0.start < $1.start }
    }
}

/// The day from sunrise to sunset as one track, and each window as a card that knows if it's
/// passed, happening, or how long until it starts.
struct DayTimeline: View {
    let today: DayWindows
    let place: String?
    private let windows: [DayWindow]

    @ScaledMetric(relativeTo: .subheadline) private var windowWidth = 200.0
    @State private var gridWidth: CGFloat = 0

    /// As many columns as fit at a readable width, cut back so the rows come out even: three
    /// windows go three across or one above another, never two and one.
    private var columnCount: Int {
        let fit = max(1, Int((gridWidth + 12) / (windowWidth + 12)))
        if fit >= windows.count { return max(1, windows.count) }
        var count = fit
        while count > 1 && windows.count % count != 0 { count -= 1 }
        return count
    }

    init(today: DayWindows, place: String?) {
        self.today = today
        self.place = place
        windows = DayWindow.all(today)
    }

    var body: some View {
        Card {
            CardHeader(title: "Today's windows", kicker: place.map { "Times for \($0)" } ?? "")
            track(windows).frame(height: 14).padding(.top, 2)
            HStack {
                Label(today.sunrise.startLabel, systemImage: "sunrise")
                Spacer()
                Text("Midday")
                Spacer()
                Label(today.sunset.startLabel, systemImage: "sunset").labelStyle(TrailingIcon())
            }
            .font(.caption.monospacedDigit()).foregroundStyle(Theme.muted)
            SunsetNote(today: today)
            // One column on a phone or at large text sizes, more where they fit (`columnCount`).
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: columnCount),
                      spacing: 12) {
                ForEach(windows) { card($0) }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { gridWidth = $0 }
            .padding(.top, 4)
            NakshatraChangeNote(today: today)
        }
    }

    private func fraction(_ ms: Int) -> CGFloat {
        CGFloat(min(1, max(0, Double(ms - today.sunrise.start) / Double(today.sunset.start - today.sunrise.start))))
    }

    private func track(_ windows: [DayWindow]) -> some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(LinearGradient(colors: [Theme.goldSoft.opacity(0.45), Theme.goldSoft.opacity(0.2),
                                                       Theme.goldSoft.opacity(0.45)], startPoint: .leading, endPoint: .trailing))
                ForEach(windows) { w in
                    Rectangle().fill(w.color)
                        .frame(width: max(2, (fraction(w.end) - fraction(w.start)) * g.size.width))
                        .offset(x: fraction(w.start) * g.size.width)
                }
                DayTrackNeedle(today: today, width: g.size.width, height: g.size.height)
            }
            .clipShape(Capsule())
        }
    }

    private func card(_ w: DayWindow) -> some View {
        HStack(alignment: .top, spacing: 10) {
            RoundedRectangle(cornerRadius: 3).fill(w.color).frame(width: 10, height: 10).padding(.top, 4)
            VStack(alignment: .leading, spacing: 3) {
                Text(w.name + (w.good ? " ✓" : "")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                Text("\(w.startLabel) – \(w.endLabel)").font(.caption.monospacedDigit()).foregroundStyle(Theme.muted)
                Text(w.note).font(.caption).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            WindowStateLabel(window: w)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.sunken, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(WindowBorder(window: w))
        .modifier(WindowOpacity(window: w))
    }
}

private struct NakshatraChangeNote: View {
    let today: DayWindows
    @Environment(TodayClock.self) private var clock

    var body: some View {
        if let change = today.nakshatraChange, change.at > clock.milliseconds {
            Text("Moon enters \(change.nakshatra) · \(change.atLabel) · \(change.tara.name)")
                .font(.caption).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct SunsetNote: View {
    let today: DayWindows
    @Environment(TodayClock.self) private var clock

    var body: some View {
        if clock.milliseconds > today.sunset.start {
            Text("The Sun has set. Night hours run until sunrise at \(today.nextSunrise.startLabel).")
                .font(.footnote).foregroundStyle(Theme.muted)
        }
    }
}

private struct DayTrackNeedle: View {
    let today: DayWindows
    let width: CGFloat
    let height: CGFloat
    @Environment(TodayClock.self) private var clock

    var body: some View {
        let now = clock.milliseconds
        if now >= today.sunrise.start && now <= today.sunset.start {
            let fraction = CGFloat(min(1, max(0, Double(now - today.sunrise.start) / Double(today.sunset.start - today.sunrise.start))))
            Capsule().fill(Theme.ink).frame(width: 2, height: height + 8)
                .offset(x: fraction * width - 1)
        }
    }
}

private struct WindowStateLabel: View {
    let window: DayWindow
    @Environment(TodayClock.self) private var clock

    var body: some View {
        let now = clock.milliseconds
        let past = now >= window.end, live = now >= window.start && now < window.end
        let minutes = (window.start - now) / 60_000
        let state = past ? "Passed" : live ? "Now" : minutes >= 60 ? "in \(minutes / 60)h \(minutes % 60)m" : "in \(max(1, minutes))m"
        Text(state).font(.caption2.weight(.semibold)).textCase(.uppercase)
            .foregroundStyle(live ? (window.good ? Theme.success : Theme.danger) : Theme.faint)
            .lineLimit(1).fixedSize()
    }
}

private struct WindowBorder: View {
    let window: DayWindow
    @Environment(TodayClock.self) private var clock

    var body: some View {
        let live = clock.milliseconds >= window.start && clock.milliseconds < window.end
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .stroke(live ? window.color : Theme.border, lineWidth: live ? 1.5 : 1)
    }
}

private struct WindowOpacity: ViewModifier {
    let window: DayWindow
    @Environment(TodayClock.self) private var clock

    func body(content: Content) -> some View {
        content.opacity(clock.milliseconds >= window.end ? 0.55 : 1)
    }
}

private struct TrailingIcon: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) { configuration.title; configuration.icon }
    }
}
