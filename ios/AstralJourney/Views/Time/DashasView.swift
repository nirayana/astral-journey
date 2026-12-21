import AstralEngine
import SwiftUI

extension String {
    /// "DD/MM/YYYY" → Date at local noon.
    /// "16/06/2027" as "16 Jun 2027", in the reader's locale.
    var pretty: String { dmyDate?.formatted(.dateTime.day().month(.abbreviated).year()) ?? self }

    var dmyDate: Date? {
        let p = split(separator: "/").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return Calendar(identifier: .gregorian).date(from: DateComponents(year: p[2], month: p[1], day: p[0], hour: 12))
    }
}

struct DashasView: View {
    let chart: Kundli
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isSimple) private var simple
    @State private var open: String?

    var body: some View {
        let d = chart.dashas
        let now = AppClock.now
        let periods = AstralEngine.dashaPeriods(for: chart)
        let running = periods.first { $0.start <= now && now < $0.end }
        let activeMD = d.mahadashas.first { $0.lord == running?.mahadasha }
        Screen(title: "Dashas", about: "Vimshottari: 120 years in nine planetary chapters, counted from your Moon's star.") {
            if let md = activeMD,
               let ad = md.antardashas.first(where: { $0.lord == running?.antardasha }),
               let pd = ad.pratyantardashas.first(where: { $0.lord == running?.pratyantardasha }), let running {
                current(md, ad, pd, period: running, at: now)
            }
            tape(periods, at: now)
            Card {
                CardHeader(title: "Every chapter", kicker: "Balance at birth: \(d.balanceAtBirth)")
                ForEach(d.mahadashas, id: \.startDate) { md in
                    let mdActive = activeMD?.startDate == md.startDate
                    VStack(alignment: .leading, spacing: 6) {
                        Button {
                            withAnimation(reduceMotion ? nil : .snappy) { open = open == md.startDate ? nil : md.startDate }
                        } label: {
                            HStack(spacing: 10) {
                                PlanetGlyph(planet: md.lord, size: 30)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("\(md.lord) Mahadasha").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                                    Text("\(md.startDate.pretty) → \(md.endDate.pretty) · \(String(format: "%.1f", md.durationYears)) years")
                                        .font(.caption).foregroundStyle(Theme.muted)
                                }
                                Spacer()
                                if mdActive { Chip(text: "Now", selected: true) }
                                Image(systemName: open == md.startDate ? "chevron.up" : "chevron.down")
                                    .font(.caption).foregroundStyle(Theme.faint)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if open == md.startDate {
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(md.antardashas, id: \.startDate) { ad in
                                    let adActive = mdActive && ad.lord == running?.antardasha
                                    HStack {
                                        Circle().fill(Theme.planet(ad.lord)).frame(width: 7, height: 7)
                                        Text("\(md.lord)–\(ad.lord)").font(.caption.weight(adActive ? .bold : .regular))
                                        Spacer()
                                        Text("\(ad.startDate.pretty) → \(ad.endDate.pretty)").font(.caption.monospacedDigit())
                                            .foregroundStyle(adActive ? Theme.ink : Theme.muted)
                                    }
                                    .padding(.vertical, 2)
                                    .padding(.horizontal, 6)
                                    .background(adActive ? Theme.goldSoft.opacity(0.5) : .clear, in: RoundedRectangle(cornerRadius: 6))
                                }
                            }
                            .padding(.leading, 40)
                            .transition(reduceMotion ? .identity : .opacity)
                        }
                    }
                }
            }
            if !simple { milestones }
        }
        .onAppear { if open == nil { open = activeMD?.startDate } }
    }

    private func current(_ md: Dashas.Mahadasha, _ ad: Dashas.Antardasha, _ pd: Dashas.Pratyantardasha,
                         period: Dashas.Period, at now: Date) -> some View {
        let lords = [md.lord, ad.lord, pd.lord]
        let progress = now.timeIntervalSince(period.mdStart) / period.mdEnd.timeIntervalSince(period.mdStart)
        return VStack(alignment: .leading, spacing: 10) {
            Eyebrow("The chapter you're in", color: Theme.nightInk.opacity(0.7))
            HStack(spacing: 8) {
                ForEach(lords, id: \.self) { lord in
                    PlanetGlyph(planet: lord, size: 30)
                }
            }
            Text("\(md.lord) · \(ad.lord) · \(pd.lord)")
                .font(.serif(.title, weight: .semibold)).foregroundStyle(Theme.nightInk)
            Text("\(md.lord) until \(md.endDate.pretty) · \(ad.lord) until \(ad.endDate.pretty) · \(pd.lord) until \(pd.endDate.pretty)")
                .font(.subheadline).foregroundStyle(Theme.nightInk.opacity(0.8)).fixedSize(horizontal: false, vertical: true)
            if simple {
                // What each running lord is about, one line each.
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(lords, id: \.self) { lord in
                        (Text(lord).fontWeight(.semibold) + Text(": \(PlainWords.themes(lord))"))
                            .font(.footnote).foregroundStyle(Theme.nightInk.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Meter(value: progress, color: Theme.gold, height: 6)
            Text("\(Int(progress * 100))% through this Mahadasha").font(.caption).foregroundStyle(Theme.nightInk.opacity(0.6))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Theme.night, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    /// Returns, crossings and Sade Sati ahead, from the engine's 100-year scan. Moved here from the
    /// retired Life in Weeks; Detailed only.
    private var milestones: some View {
        let today = model.today
        let upcoming = chart.lifeEvents.events.filter { $0.date >= today }.prefix(6)
        return Card {
            CardHeader(title: "Milestones ahead", kicker: "100-year scan")
            ForEach(Array(upcoming), id: \.date) { e in
                HStack(alignment: .top, spacing: 10) {
                    PlanetGlyph(planet: e.planet, size: 26)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(e.title).font(.subheadline.weight(.semibold))
                        Text("\(e.date) · age \(String(format: "%.1f", e.age))\(e.passes > 1 ? " · \(e.passes) passes until \(e.endDate)" : "")")
                            .font(.caption).foregroundStyle(Theme.muted)
                        Text(e.note).font(.caption).foregroundStyle(Theme.faint)
                    }
                }
            }
            ForEach(chart.lifeEvents.windows.filter { $0.end >= today }.prefix(2), id: \.start) { w in
                HStack(alignment: .top, spacing: 10) {
                    PlanetGlyph(planet: "Saturn", size: 26)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(w.title).font(.subheadline.weight(.semibold))
                        Text("\(w.start) → \(w.end) · ages \(Int(w.ageStart))–\(Int(w.ageEnd))").font(.caption).foregroundStyle(Theme.muted)
                    }
                }
            }
        }
    }

    /// The nine chapters as one proportional tape, with a "you are here" tick.
    private func tape(_ periods: [Dashas.Period], at now: Date) -> some View {
        let dates = periods.filter { $0.start == $0.mdStart }.map { ($0.mahadasha, $0.mdStart, $0.mdEnd) }
        let start = dates.first?.1 ?? now, end = dates.last?.2 ?? now
        let total = max(1, end.timeIntervalSince(start))
        return Card {
            CardHeader(title: "Your lifepath", kicker: "\(start.formatted(.dateTime.year())) – \(end.formatted(.dateTime.year()))")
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
                    let here = geo.size.width * max(0, min(1, now.timeIntervalSince(start) / total))
                    Rectangle().fill(Theme.ink).frame(width: 2, height: 42).offset(x: here - 1)
                }
            }
            .frame(height: 34)
            .accessibilityElement()
            .accessibilityLabel(dates.map { "\($0.0) \($0.1.formatted(.dateTime.year())) to \($0.2.formatted(.dateTime.year()))" }
                .joined(separator: ", "))
        }
    }
}
