import AstralEngine
import SwiftUI

/// A share image of the day: level, Tara, date, place and the Moon's star. No birth data.
struct DayCard: View {
    let today: DayWindows
    let place: String?

    private var level: Int { min(max(today.level ?? 1, 0), 3) }

    private var dateLine: String {
        var parts = [today.weekday]
        let c = today.date.split(separator: "-").compactMap { Int($0) }
        if c.count == 3, let d = Calendar(identifier: .gregorian).date(from: DateComponents(year: c[0], month: c[1], day: c[2])) {
            parts.append(d.formatted(.dateTime.day().month(.wide).year()))
        }
        if let place, !place.isEmpty { parts.append(place) }
        return parts.joined(separator: " · ").uppercased()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(dateLine)
                .font(.caption2.weight(.semibold)).tracking(1.4).foregroundStyle(Night.muted)
            Spacer(minLength: 0)
            (Text("A ") + Text(Theme.levelNames[level].lowercased()).italic().foregroundColor(Night.gold) + Text(" day"))
                .font(.serif(.largeTitle)).foregroundStyle(Night.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let tara = today.tara {
                Text(Notifications.sunriseReason(tara))
                    .font(.title3).foregroundStyle(Night.ink.opacity(0.92))
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 6) {
                ForEach(0..<4, id: \.self) { i in
                    Capsule().fill(i <= level ? Night.gold : Night.ink.opacity(0.14)).frame(width: 22, height: 4)
                }
            }
            if let moon = today.moon {
                Text("Moon in \(moon.nakshatra) · \(moon.sign)").font(.subheadline).foregroundStyle(Night.muted)
            }
            Spacer(minLength: 0)
            Text("Astral Journey").font(.serif(.footnote)).foregroundStyle(Night.gold.opacity(0.8))
        }
        .padding(28)
        .frame(width: 360, height: 450, alignment: .leading)
        .background(NightSky(warmth: Double(level) / 3))
        .environment(\.colorScheme, .dark)
    }
}

/// Renders the card to an image and offers it to the share sheet.
struct DayCardShareButton: View {
    let today: DayWindows
    let place: String?

    private var text: String {
        let level = Theme.levelNames[min(max(today.level ?? 1, 0), 3)].lowercased()
        return "A \(level) day" + (today.tara.map { " · " + Notifications.sunriseReason($0) } ?? "")
    }

    var body: some View {
        // Always shown; the card is drawn only when it is shared.
        ShareLink(item: DayCardImage(today: today, place: place), message: Text(text),
                  preview: SharePreview(text, image: Image(systemName: "sun.horizon"))) {
            Label("Share the day", systemImage: "square.and.arrow.up")
        }
    }
}

/// The day card as a PNG, rendered on demand for the share sheet.
struct DayCardImage: Transferable {
    let today: DayWindows
    let place: String?

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { item in
            try await MainActor.run {
                let renderer = ImageRenderer(content: DayCard(today: item.today, place: item.place))
                renderer.scale = 3
                guard let data = renderer.uiImage?.pngData() else { throw CocoaError(.fileWriteUnknown) }
                return data
            }
        }
    }
}

#if DEBUG
/// Writes the card as a PNG, for visual checks: `-AJSaveDayCard` (call it from a DEBUG hook).
@MainActor func saveDayCardPNG(today: DayWindows, place: String?) {
    let renderer = ImageRenderer(content: DayCard(today: today, place: place))
    renderer.scale = 3
    guard let data = renderer.uiImage?.pngData() else { return }
    try? data.write(to: URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("daycard.png"))
}

#Preview {
    DayCard(today: sampleDay, place: "Seattle")
}

/// A fictional day for previews and visual checks.
let sampleDay: DayWindows = {
    let span = #"{"start":0,"end":0,"startLabel":"","endLabel":""}"#
    let json = """
    {"date":"2026-12-16","weekday":"Wednesday","dayLord":"Mercury","now":0,"sunrise":\(span),"sunset":\(span),
     "nextSunrise":\(span),"rahuKaal":\(span),"yamaganda":\(span),"gulika":\(span),
     "abhijit":{"start":0,"end":0,"startLabel":"","endLabel":"","observed":true},"horas":[],
     "moon":{"nakshatra":"Rohini","nakshatraIndex":3,"sign":"Taurus","degreeInNakshatraPct":40},
     "tara":{"number":2,"count":2,"name":"Sampat","english":"Wealth","quality":"good","meaning":""},
     "chandraBala":{"house":3,"good":true},"level":3}
    """
    return try! JSONDecoder().decode(DayWindows.self, from: Data(json.utf8))
}()
#endif
