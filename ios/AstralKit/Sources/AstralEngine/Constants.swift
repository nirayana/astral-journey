// Tables shared across the engine; ported from backend/engine/ephemeris.py and panchang.py.

public enum Zodiac {
    public static let signs = [
        "Aries", "Taurus", "Gemini", "Cancer", "Leo", "Virgo",
        "Libra", "Scorpio", "Sagittarius", "Capricorn", "Aquarius", "Pisces",
    ]
    public static let lords = [
        "Mars", "Venus", "Mercury", "Moon", "Sun", "Mercury",
        "Venus", "Mars", "Jupiter", "Saturn", "Saturn", "Jupiter",
    ]
    public static let nakshatras = [
        "Ashwini", "Bharani", "Krittika", "Rohini", "Mrigashira", "Ardra",
        "Punarvasu", "Pushya", "Ashlesha", "Magha", "Purva Phalguni", "Uttara Phalguni",
        "Hasta", "Chitra", "Swati", "Vishakha", "Anuradha", "Jyeshtha",
        "Mula", "Purva Ashadha", "Uttara Ashadha", "Shravana", "Dhanishta", "Shatabhisha",
        "Purva Bhadrapada", "Uttara Bhadrapada", "Revati",
    ]
    public static let nakshatraLords: [String] = Array(repeating: dashaOrder, count: 3).flatMap { $0 }

    public static let dashaOrder = ["Ketu", "Venus", "Sun", "Moon", "Mars", "Rahu", "Jupiter", "Saturn", "Mercury"]
    public static let dashaYears: [String: Double] = [
        "Ketu": 7, "Venus": 20, "Sun": 6, "Moon": 10, "Mars": 7,
        "Rahu": 18, "Jupiter": 16, "Saturn": 19, "Mercury": 17,
    ]

    public static let nakshatraSpan = 360.0 / 27.0

    /// The seven classical grahas, in engine order.
    public static let classical = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn"]
    /// Every body in a chart, in the order the Python engine emits them.
    public static let bodies = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn",
                                "Rahu", "Ketu", "Uranus", "Neptune", "Pluto"]
}

/// Ayanamsa name to Swiss Ephemeris sidereal mode (-1 = tropical).
enum Ayanamsa {
    static func code(_ name: String) -> Int32 {
        switch name.lowercased() {
        case "krishnamurti": return 5
        case "raman": return 3
        case "fagan_bradley": return 0
        case "yukteshwar": return 7
        case "tropical": return -1
        default: return 1 // lahiri
        }
    }

    /// Sets the sidereal mode and returns the flags for a sidereal (or tropical) calculation.
    static func flags(_ name: String, speed: Bool = false) -> Int32 {
        let code = code(name)
        let base: Int32 = speed ? Sky.flagSpeed : 0
        if code == -1 { return base }
        Sky.setSiderealMode(code)
        return base | Sky.flagSidereal
    }
}

enum Dignity {
    static let combustionLimits: [String: Double] = [
        "Moon": 12, "Mars": 17, "Mercury": 14, "Jupiter": 11, "Venus": 10, "Saturn": 15,
    ]
    static let exaltation: [String: Double] = [
        "Sun": 10, "Moon": 33, "Mars": 298, "Mercury": 165, "Jupiter": 95,
        "Venus": 357, "Saturn": 200, "Rahu": 50, "Ketu": 230,
    ]
    static let debilitation: [String: Double] = [
        "Sun": 190, "Moon": 213, "Mars": 118, "Mercury": 345, "Jupiter": 275,
        "Venus": 177, "Saturn": 20, "Rahu": 230, "Ketu": 50,
    ]
    static let ownSigns: [String: [Int]] = [
        "Sun": [4], "Moon": [3], "Mars": [0, 7], "Mercury": [2, 5], "Jupiter": [8, 11],
        "Venus": [1, 6], "Saturn": [9, 10], "Rahu": [10], "Ketu": [7],
    ]
    static let moolatrikona: [String: (sign: Int, start: Double, end: Double)] = [
        "Sun": (4, 0, 20), "Moon": (1, 3, 30), "Mars": (0, 0, 12), "Mercury": (5, 15, 20),
        "Jupiter": (8, 0, 10), "Venus": (6, 0, 15), "Saturn": (10, 0, 20),
    ]
    /// Naisargika Maitri: 1 friend, 0 neutral, -1 enemy.
    static let naturalFriendship: [String: [String: Int]] = [
        "Sun": ["Moon": 1, "Mars": 1, "Jupiter": 1, "Mercury": 0, "Venus": -1, "Saturn": -1],
        "Moon": ["Sun": 1, "Mercury": 1, "Mars": 0, "Jupiter": 0, "Venus": 0, "Saturn": 0],
        "Mars": ["Sun": 1, "Moon": 1, "Jupiter": 1, "Venus": 0, "Saturn": 0, "Mercury": -1],
        "Mercury": ["Sun": 1, "Venus": 1, "Mars": 0, "Jupiter": 0, "Saturn": 0, "Moon": -1],
        "Jupiter": ["Sun": 1, "Moon": 1, "Mars": 1, "Saturn": 0, "Mercury": -1, "Venus": -1],
        "Venus": ["Mercury": 1, "Saturn": 1, "Mars": 0, "Jupiter": 0, "Sun": -1, "Moon": -1],
        "Saturn": ["Mercury": 1, "Venus": 1, "Jupiter": 0, "Sun": -1, "Moon": -1, "Mars": -1],
    ]

    static func friendship(_ a: String, _ b: String) -> Int {
        naturalFriendship[a]?[b] ?? 0
    }
}

public enum Panchanga {
    public static let tithiNames = [
        "Pratipada", "Dwitiya", "Tritiya", "Chaturthi", "Panchami",
        "Shashti", "Saptami", "Ashtami", "Navami", "Dashami",
        "Ekadashi", "Dwadashi", "Trayodashi", "Chaturdashi", "Purnima",
    ]
    static let yogaNames = [
        "Vishkambha", "Priti", "Ayushman", "Saubhagya", "Shobhana",
        "Atiganda", "Sukarma", "Dhriti", "Shoola", "Ganda",
        "Vriddhi", "Dhruva", "Vyaghata", "Harshana", "Vajra",
        "Asiddhi", "Vyatipata", "Variyan", "Parigha", "Shiva",
        "Siddha", "Sadhya", "Shubha", "Shukla", "Brahma",
        "Indra", "Vaidhriti",
    ]
    static let repeatingKaranas = ["Bava", "Balava", "Kaulava", "Taitila", "Gara", "Vanija", "Vishti (Bhadra)"]
    static let weekdays: [(name: String, sanskrit: String, lord: String)] = [
        ("Sunday", "Ravivara", "Sun"), ("Monday", "Somavara", "Moon"), ("Tuesday", "Mangalavara", "Mars"),
        ("Wednesday", "Budhavara", "Mercury"), ("Thursday", "Guruvara", "Jupiter"),
        ("Friday", "Shukravara", "Venus"), ("Saturday", "Shanivara", "Saturn"),
    ]
    public static let gana = [
        "Deva", "Manushya", "Rakshasa", "Manushya", "Deva", "Manushya",
        "Deva", "Deva", "Rakshasa", "Rakshasa", "Manushya", "Manushya",
        "Deva", "Rakshasa", "Deva", "Rakshasa", "Deva", "Rakshasa",
        "Rakshasa", "Manushya", "Manushya", "Deva", "Rakshasa", "Rakshasa",
        "Manushya", "Manushya", "Deva",
    ]
    public static let yoni = [
        "Ashwa (Horse)", "Gaja (Elephant)", "Mesha (Sheep)", "Sarpa (Serpent)", "Sarpa (Serpent)",
        "Shwan (Dog)", "Marjara (Cat)", "Mesha (Goat)", "Marjara (Cat/Bilav)", "Mushaka (Rat)",
        "Mushaka (Rat)", "Gau (Cow)", "Mahisha (Buffalo)", "Vyaghra (Tiger)", "Mahisha (Buffalo)",
        "Vyaghra (Tiger)", "Mriga (Deer)", "Mriga (Deer)", "Shwan (Dog)", "Vanara (Monkey)",
        "Nakula (Mongoose)", "Vanara (Monkey)", "Simha (Lion)", "Ashwa (Horse)", "Simha (Lion)",
        "Gau (Cow)", "Gaja (Elephant)",
    ]
    public static let nadi = [
        "Adi (Vata)", "Madhya (Pitta)", "Antya (Kapha)",
        "Antya (Kapha)", "Madhya (Pitta)", "Adi (Vata)",
        "Adi (Vata)", "Madhya (Pitta)", "Antya (Kapha)",
        "Antya (Kapha)", "Madhya (Pitta)", "Adi (Vata)",
        "Adi (Vata)", "Madhya (Pitta)", "Antya (Kapha)",
        "Antya (Kapha)", "Madhya (Pitta)", "Adi (Vata)",
        "Adi (Vata)", "Madhya (Pitta)", "Antya (Kapha)",
        "Antya (Kapha)", "Madhya (Pitta)", "Adi (Vata)",
        "Adi (Vata)", "Madhya (Pitta)", "Antya (Kapha)",
    ]
    public static let varna = [
        "Kshatriya", "Vaishya", "Shudra", "Brahmin",
        "Kshatriya", "Vaishya", "Shudra", "Brahmin",
        "Kshatriya", "Vaishya", "Shudra", "Brahmin",
    ]
    public static let vashya = [
        "Chatushpada (Quadruped)", "Chatushpada (Quadruped)", "Dvipada (Human)", "Jalachara (Watery)",
        "Vanachara (Wild/Lion)", "Dvipada (Human)", "Dvipada (Human)", "Keeta (Insect)",
        "Chatushpada / Dvipada", "Jalachara (Watery/Goat)", "Dvipada (Human)", "Jalachara (Watery)",
    ]
    static let favourable: [(luckyNum: String, luckyDays: String, friendly: String)] = [
        ("9, 1, 4", "Tuesday, Sunday", "Leo, Sagittarius"),
        ("6, 5, 8", "Friday, Wednesday", "Virgo, Capricorn"),
        ("5, 6, 1", "Wednesday, Friday", "Libra, Aquarius"),
        ("2, 7, 9", "Monday, Tuesday", "Scorpio, Pisces"),
        ("1, 4, 9", "Sunday, Tuesday", "Aries, Sagittarius"),
        ("5, 6, 2", "Wednesday, Friday", "Taurus, Capricorn"),
        ("6, 7, 1", "Friday, Saturday", "Gemini, Aquarius"),
        ("9, 2, 3", "Tuesday, Thursday", "Cancer, Pisces"),
        ("3, 5, 9", "Thursday, Sunday", "Aries, Leo"),
        ("8, 5, 6", "Saturday, Friday", "Taurus, Virgo"),
        ("8, 4, 7", "Saturday, Wednesday", "Gemini, Libra"),
        ("3, 9, 1", "Thursday, Monday", "Cancer, Scorpio"),
    ]
    static let paya = ["Copper", "Silver", "Gold", "Silver", "Iron", "Copper",
                       "Silver", "Gold", "Silver", "Iron", "Copper", "Silver"]
}

/// "DD° MM' SS\"" for the degrees within a sign (or any angle).
public func formatDMS(_ degrees: Double) -> String {
    let (d, m, s) = toDMS(degrees)
    return "\(zeroPad(d))° \(zeroPad(m))' \(zeroPad(s))\""
}

func toDMS(_ degrees: Double) -> (Int, Int, Int) {
    let value = pyMod(degrees, 360.0)
    var d = Int(value)
    let mFloat = (value - Double(d)) * 60.0
    var m = Int(mFloat)
    var s = pyRound((mFloat - Double(m)) * 60.0)
    if s >= 60 { s = 0; m += 1 }
    if m >= 60 { m = 0; d = (d + 1) % 360 }
    return (d, m, s)
}

/// "1st", "2nd", "3rd", "4th", … "11th", "12th" as the engine prints house numbers.
func ordinalSuffix(_ n: Int) -> String {
    let key = n < 20 ? n : n % 10
    switch key {
    case 1: return "\(n)st"
    case 2: return "\(n)nd"
    case 3: return "\(n)rd"
    default: return "\(n)th"
    }
}
