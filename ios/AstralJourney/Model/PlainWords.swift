import AstralEngine
import Foundation

/// Everyday words for the chart's terms, for Simple and the glossary. Traditional meanings, stated
/// as themes, never as outcomes.
nonisolated enum PlainWords {
    /// What each planet carries, the nodes included (dashas run through them too).
    static func themes(_ planet: String) -> String { ReadingTables.themes(planet) }

    /// What tradition reads each Tara as good for, shortened from its approved line, for the
    /// Calendar's golden days.
    static let taraUses = [
        "Janma": "rest and reflection", "Sampat": "money matters and purchases",
        "Kshema": "home and steady progress", "Sadhaka": "goals and ambitious work",
        "Mitra": "meetings and friendship", "Parama Mitra": "beginnings of every kind",
    ]

    /// One short name per house, for a list that has to stay readable.
    static let houseAreas = ["Self", "Wealth", "Courage", "Home", "Creativity", "Work",
                             "Partnership", "Change", "Fortune", "Career", "Gains", "Retreat"]

    /// The terms the chart screens use; shared with the saved reading.
    static var glossary: [(term: String, meaning: String)] { ReadingTables.glossary }
}
