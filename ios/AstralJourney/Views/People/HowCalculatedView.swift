import SwiftUI

/// What the numbers rest on, in plain words. Every claim here is stated in the repo's README,
/// ARCHITECTURE and APP_REVIEW docs and the Nirayana validation notes.
struct HowCalculatedView: View {
    private let sections: [(title: String, lines: [String])] = [
        ("The sky", [
            "Planet positions come from Nirayana, an open-source ephemeris engine written for this app, using NASA JPL's DE440 data.",
            "It was checked against JPL, the IAU and 1,381 eclipses in NASA's catalogues, and agrees to about one arcsecond.",
        ]),
        ("The zodiac", [
            "Vedic charts use the sidereal zodiac, measured against the fixed stars. The app uses the Lahiri ayanamsa unless you choose another.",
            "The rules come from the classical texts, such as Brihat Parashara Hora Shastra. Tap \"Why this was shown\" to see the chart facts and the rule behind a sentence.",
        ]),
        ("Where it happens", [
            "Every calculation runs on this phone, from a data file inside the app. There is no server, no account and no analytics, and the app collects nothing.",
            "The only network use is Apple Maps place search.",
        ]),
        ("The day", [
            "A day runs from sunrise to sunrise at the place Today is set to. Tara Bala and Chandra Bala are read from the Moon's star at that sunrise.",
        ]),
        ("What it does not do", [
            "It does not predict events.",
            "It offers no remedies, gemstones or rituals, and nothing to buy.",
            "It describes tendencies, not fate.",
        ]),
    ]

    var body: some View {
        Screen(title: "How this was calculated") {
            ForEach(sections, id: \.title) { section in
                Card {
                    Eyebrow(section.title)
                    ForEach(section.lines, id: \.self) { line in
                        Text(line).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}

#Preview { NavigationStack { HowCalculatedView() } }
