import SwiftUI
import UIKit

// The web app's palette (frontend/css/styles.css), with night variants for dark mode.

nonisolated extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }

    /// A colour that follows light and dark mode.
    init(light: UInt32, dark: UInt32) {
        self.init(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}

nonisolated enum Theme {
    // Surfaces
    static let background = Color(light: 0xF4F1EA, dark: 0x111813)
    static let card = Color(light: 0xFFFFFF, dark: 0x1A231D)
    static let sunken = Color(light: 0xF8F6F1, dark: 0x151D17)
    static let secondary = Color(light: 0xEFEBE3, dark: 0x223027)
    static let border = Color(light: 0xE4E0D6, dark: 0x2B3830)

    // Ink
    static let ink = Color(light: 0x20251F, dark: 0xEFEBDF)
    static let muted = Color(light: 0x585D53, dark: 0xA3AC9D)
    /// The quietest text still readable: 4.5:1 on cards and the background in both appearances
    /// (it was 2.8:1 in light mode). `muted` sits a step darker to keep the hierarchy.
    static let faint = Color(light: 0x696E63, dark: 0x8A9386)

    // Brand
    static let matchaDeep = Color(hex: 0x2F3F2C)
    static let matchaDark = Color(light: 0x3F523B, dark: 0xA9BCA1)
    static let matcha = Color(light: 0x687D61, dark: 0x8CA084)
    static let matchaPale = Color(light: 0xD6DDD0, dark: 0x2E3C31)
    static let gold = Color(hex: 0xB88A3E)
    static let goldSoft = Color(light: 0xE9D8A6, dark: 0x5A4A26)
    static let night = Color(hex: 0x131B16)
    static let nightInk = Color(hex: 0xEFEBDF)

    // Status
    static let success = Color(light: 0x4E6B47, dark: 0x8FB386)
    static let warning = Color(light: 0xA77C3E, dark: 0xD2A865)
    static let danger = Color(light: 0x9A5A50, dark: 0xD08A7E)

    // Day levels, 0 challenging … 3 golden: the one scale for how good a day is, on every screen,
    // with one word (`levelNames`) and one colour each. Challenging stays close to the surface (an
    // unmarked day); Mixed and Supportive step up in green; Golden is gold, as its name says.
    // Each level's ink on its fill passes 4.5:1 in both appearances.
    static let levelColors = [Color(light: 0xE7E3D9, dark: 0x2A322C), Color(light: 0xB7C6AB, dark: 0x566C50),
                              Color(light: 0x87A17D, dark: 0x7E9C73), Color(light: 0x8A6418, dark: 0xE2C27A)]
    /// Text on each level's colour. In dark mode the brighter levels take dark ink.
    static let levelInk = [Color(light: 0x20251F, dark: 0xEFEBDF), Color(light: 0x20251F, dark: 0xEFEBDF),
                           Color(light: 0x20251F, dark: 0x111813), Color(light: 0xFFFFFF, dark: 0x111813)]
    /// Text and icons on an accent fill (selected chips, buttons): white on light, near-black on dark.
    static let onAccent = Color(light: 0xFFFFFF, dark: 0x111813)
    static let levelNames = ["Challenging", "Mixed", "Supportive", "Golden"]
    /// A shape per level, so the scale never rests on colour alone (FB-08 D2).
    static let levelSymbols = ["circle.dotted", "circle.lefthalf.filled", "circle.fill", "star.fill"]
    static let levelNotes = [
        "Traditionally a less supportive day for new starts. Leave room for rest and reflection.",
        "Tara Bala and Chandra Bala give a mixed reading today.",
        "Tara Bala and Chandra Bala give a supportive reading today.",
        "Both Tara Bala and Chandra Bala are supportive today, traditionally a favourable combination for new starts.",
    ]

    static let planetColors: [String: Color] = [
        "Sun": Color(hex: 0xC8651F), "Moon": Color(hex: 0x4F8FCB), "Mars": Color(hex: 0xC9483D),
        "Mercury": Color(hex: 0x179C7D), "Jupiter": Color(hex: 0xB8890F), "Venus": Color(hex: 0xD4659A),
        "Saturn": Color(light: 0x3F4FA0, dark: 0x5B6CC6), "Rahu": Color(hex: 0x7B5BB5), "Ketu": Color(hex: 0xA0522D),
        "Uranus": Color(hex: 0x5E8C99), "Neptune": Color(hex: 0x4B6E9E), "Pluto": Color(hex: 0x6B5D57),
        "Ascendant": Color(light: 0x3F523B, dark: 0xA9BCA1),
    ]
    static func planet(_ name: String) -> Color { planetColors[name] ?? matcha }
    /// A planet's colour for text, 4.5:1 on cards and backgrounds in both appearances. The fills
    /// (`planet`) stay as they are, so each planet keeps its identity.
    static func planetInk(_ name: String) -> Color { planetInks[name] ?? planet(name) }
    private static let planetInks: [String: Color] = [
        "Sun": Color(light: 0xA9551A, dark: 0xDE7328), "Moon": Color(light: 0x326FA8, dark: 0x5794CD),
        "Mars": Color(light: 0xBF4035, dark: 0xD6736B), "Mercury": Color(light: 0x127861, dark: 0x18A382),
        "Jupiter": Color(light: 0x89660B, dark: 0xB8890F), "Venus": Color(light: 0xBF3577, dark: 0xD66D9F),
        "Saturn": Color(light: 0x3F4FA0, dark: 0x808CCD), "Rahu": Color(light: 0x7B5BB5, dark: 0x9D85C8),
        "Ketu": Color(light: 0xA0522D, dark: 0xCF7A53),
    ]

    // U+FE0E keeps the symbols from turning into emoji.
    static let glyphs = ["Sun": "☉\u{FE0E}", "Moon": "☽\u{FE0E}", "Mars": "♂\u{FE0E}", "Mercury": "☿\u{FE0E}",
                         "Jupiter": "♃\u{FE0E}", "Venus": "♀\u{FE0E}", "Saturn": "♄\u{FE0E}", "Rahu": "☊\u{FE0E}",
                         "Ketu": "☋\u{FE0E}", "Uranus": "♅\u{FE0E}", "Neptune": "♆\u{FE0E}", "Pluto": "♇\u{FE0E}",
                         "Ascendant": "As"]
    static func glyph(_ name: String) -> String { glyphs[name] ?? String(name.prefix(2)) }

    static let signGlyphs = ["♈\u{FE0E}", "♉\u{FE0E}", "♊\u{FE0E}", "♋\u{FE0E}", "♌\u{FE0E}", "♍\u{FE0E}",
                             "♎\u{FE0E}", "♏\u{FE0E}", "♐\u{FE0E}", "♑\u{FE0E}", "♒\u{FE0E}", "♓\u{FE0E}"]
    static let signShort = ["Ar", "Ta", "Ge", "Cn", "Le", "Vi", "Li", "Sc", "Sg", "Cp", "Aq", "Pi"]

    static func tone(_ tone: String) -> Color {
        switch tone {
        case "supportive", "good", "forward", "milestone": success
        case "caution", "bad", "demanding": danger
        case "intense": Color(hex: 0x7B5BB5)
        case "reflective": Color(hex: 0x4F8FCB)
        default: warning
        }
    }
}

nonisolated extension Font {
    static func serif(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        .system(style, design: .serif, weight: weight)
    }
}

/// Mood colours for both appearances. In dark mode brightness rises with mood (okay, good, radiant),
/// so the twelve-week grid reads the same way round in either mode.
extension Mood {
    var color: Color {
        let light: [UInt32] = [0xB5715F, 0xD9A48F, 0xCFC9BC, 0x9CB690, 0x4E7A46]
        let dark: [UInt32] = [0xC4705D, 0x8E6456, 0x6B6F63, 0x7FA374, 0xB9D9A9]
        return Color(light: light[rawValue - 1], dark: dark[rawValue - 1])
    }
    /// The icon on a selected mood's fill: at least 3.6:1 in both modes.
    var onColor: Color {
        let light: [UInt32] = [0xFFFFFF, 0x20251F, 0x20251F, 0x20251F, 0xFFFFFF]
        let dark: [UInt32] = [0xFFFFFF, 0xFFFFFF, 0xFFFFFF, 0x111813, 0x111813]
        return Color(light: light[rawValue - 1], dark: dark[rawValue - 1])
    }
}
