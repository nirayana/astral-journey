import Foundation

// Port of backend/engine/signatures.py.

public struct ChartPoint: Codable, Sendable, Hashable {
    public var longitude: Double
    public var signIndex: Int
    public var sign: String
    public var dms: String
    public var nakshatra: String
    public var nakshatraIndex: Int
    public var house: Int
}

public struct Signatures: Codable, Sendable, Hashable {
    public struct Placed: Codable, Sendable, Hashable {
        public var planet: String
        public var sign: String?
        public var house: Int?
        public var dignity: String?
    }
    public struct Yogi: Codable, Sendable, Hashable {
        public var yogiPoint: ChartPoint
        public var avayogiPoint: ChartPoint
        public var yogi: Placed
        public var duplicateYogi: Placed
        public var avayogi: Placed
    }
    public struct Arudha: Codable, Sendable, Hashable {
        public var signIndex: Int
        public var sign: String
        public var house: Int
        public var lagnaSign: String?
    }
    public struct Karaka: Codable, Sendable, Hashable {
        public var short: String
        public var role: String
        public var domain: String
        public var meaning: String
        public var planet: String
        public var sign: String
        public var house: Int
        public var degreeInSign: Double
        public var dms: String
    }
    public struct LunarPhase: Codable, Sendable, Hashable {
        public var elongation: Double
        public var phase: String
        public var phaseIndex: Int
        public var meaning: String
        public var illumination: Double
        public var waxing: Bool
    }
    public struct BirthStar: Codable, Sendable, Hashable {
        public var nakshatra: String
        public var nakshatraIndex: Int
        public var pada: Int
        public var lord: String
        public var deity: String
        public var symbol: String
        public var stars: String
        public var shakti: String
        public var animal: String
        public var gana: String
        public var nameSyllable: String
        public var padaSyllables: [String]
    }
    public struct ZodiacShift: Codable, Sendable, Hashable {
        public struct Body: Codable, Sendable, Hashable {
            public var siderealSign: String
            public var siderealDms: String
            public var tropicalSign: String
            public var tropicalDms: String
            public var changed: Bool
        }
        public var ayanamsaValue: Double
        public var ayanamsaDms: String
        public var alignmentYear: Int?
        public var yearsPerDegree: Double
        public var bodies: [String: Body]
    }

    public var yogi: Yogi
    public var arudhaLagna: Arudha
    public var upapadaLagna: Arudha
    public var bhriguBindu: ChartPoint
    public var charaKarakas: [Karaka]
    public var vargottama: [String]
    public var lunarPhase: LunarPhase
    public var birthStar: BirthStar
    public var zodiacShift: ZodiacShift
}

enum SignatureTables {
    static let yogiConstant = 93.0 + 20.0 / 60.0
    static let avayogiOffset = 186.0 + 40.0 / 60.0
    static let precessionArcsecPerYear = 50.29

    static let profiles: [(deity: String, symbol: String, stars: String, shakti: String)] = [
        ("Ashvins", "Horse's head", "Sheratan & Mesarthim, the horns of the Ram", "the power to reach things quickly"),
        ("Yama", "Yoni", "35, 39 & 41 Arietis, the belly of the Ram", "the power to carry away what is finished"),
        ("Agni", "Blade", "the Pleiades, the Seven Sisters", "the power to burn and purify"),
        ("Brahma", "Ox cart", "Aldebaran, the red eye of the Bull", "the power of growth"),
        ("Soma", "Deer's head", "the head of Orion", "the power to give fulfilment"),
        ("Rudra", "Teardrop", "Betelgeuse, Orion's red shoulder", "the power of effort"),
        ("Aditi", "Bow & quiver", "Castor & Pollux, the Twins", "the power of renewal"),
        ("Brihaspati", "Cow's udder", "the heart of Cancer", "the power to create spiritual energy"),
        ("Nagas", "Coiled serpent", "the head of Hydra, the Water Snake", "the power to hypnotise and paralyse"),
        ("Pitrs", "Royal throne", "Regulus, the heart of the Lion", "the power to leave the body"),
        ("Bhaga", "Front legs of a bed", "Zosma & Chertan, the Lion's hindquarters", "the power of procreation"),
        ("Aryaman", "Back legs of a bed", "Denebola, the Lion's tail", "the power of accumulation through union"),
        ("Surya", "Open hand", "Corvus, the Crow", "the power to place what we seek in our hands"),
        ("Tvashtar", "Bright jewel", "Spica, the brightest star of Virgo", "the power to accumulate merit"),
        ("Vayu", "Young shoot in the wind", "Arcturus, the fourth-brightest star in the night sky", "the power to scatter like the wind"),
        ("Indra & Agni", "Triumphal arch", "the scales of Libra", "the power to achieve many fruits"),
        ("Mitra", "Lotus", "the forehead of the Scorpion", "the power of devotion"),
        ("Indra", "Circular amulet", "Antares, the red heart of the Scorpion", "the power to rise and conquer"),
        ("Nirriti", "Bunch of roots", "the Scorpion's stinger, which points at the centre of the Milky Way", "the power to get to the root"),
        ("Apah", "Winnowing fan", "the Archer's bow in Sagittarius", "the power of invigoration"),
        ("Vishvedevas", "Elephant tusk", "Nunki & Ascella in Sagittarius", "the power of unchallengeable victory"),
        ("Vishnu", "Ear", "Altair, the eye of the Eagle", "the power of connection"),
        ("The eight Vasus", "Drum", "Delphinus, the Dolphin", "the power of abundance and fame"),
        ("Varuna", "Empty circle", "Sadachbia and a hundred faint stars of Aquarius", "the power of healing"),
        ("Aja Ekapada", "Two-faced man / sword", "Markab & Scheat, the Great Square of Pegasus", "the power to raise spiritual fire"),
        ("Ahir Budhnya", "Twins at a funeral cot", "Algenib & Alpheratz, the Great Square's far side", "the power to bring the rain"),
        ("Pushan", "Pair of fish", "Zeta Piscium, the old zero-point of the zodiac", "the power of nourishment"),
    ]

    static let namakshar = [
        ["Chu", "Che", "Cho", "La"], ["Li", "Lu", "Le", "Lo"], ["A", "I", "U", "E"],
        ["O", "Va", "Vi", "Vu"], ["Ve", "Vo", "Ka", "Ki"], ["Ku", "Gha", "Ing", "Chha"],
        ["Ke", "Ko", "Ha", "Hi"], ["Hu", "He", "Ho", "Da"], ["Di", "Du", "De", "Do"],
        ["Ma", "Mi", "Mu", "Me"], ["Mo", "Ta", "Ti", "Tu"], ["Te", "To", "Pa", "Pi"],
        ["Pu", "Sha", "Na", "Tha"], ["Pe", "Po", "Ra", "Ri"], ["Ru", "Re", "Ro", "Ta"],
        ["Ti", "Tu", "Te", "To"], ["Na", "Ni", "Nu", "Ne"], ["No", "Ya", "Yi", "Yu"],
        ["Ye", "Yo", "Bha", "Bhi"], ["Bhu", "Dha", "Pha", "Dha"], ["Bhe", "Bho", "Ja", "Ji"],
        ["Khi", "Khu", "Khe", "Kho"], ["Ga", "Gi", "Gu", "Ge"], ["Go", "Sa", "Si", "Su"],
        ["Se", "So", "Da", "Di"], ["Du", "Tha", "Jha", "Na"], ["De", "Do", "Cha", "Chi"],
    ]

    static let lunarPhases: [(String, String)] = [
        ("New Moon", "The cycle is just beginning: you tend to act first and work out the plan along the way."),
        ("Crescent", "The first light is showing: you tend to push for something of your own against the habits around you."),
        ("First Quarter", "The Moon is half lit and growing: you tend to meet obstacles head-on and rebuild what no longer works."),
        ("Gibbous", "The Moon is nearly full: you tend to refine things, asking how they work and how they could work better."),
        ("Full Moon", "The Moon faces the Sun: you tend to understand yourself best through other people and what they reflect back."),
        ("Disseminating", "The Moon has just passed full: you tend to pass on what you have learned and want to hear what others make of it."),
        ("Last Quarter", "The Moon is half lit and shrinking: you tend to question old assumptions and drop what has stopped making sense."),
        ("Balsamic", "The Moon is nearly dark: you tend to finish, reflect and let go before starting something new."),
    ]

    static let karakaRoles: [(String, String, String, String)] = [
        ("AK", "Atmakaraka", "Soul", "the planet that shows what matters most to you at heart"),
        ("AmK", "Amatyakaraka", "Career & counsel", "the planet that shapes your work and the advice you give and take"),
        ("BK", "Bhratrukaraka", "Siblings & courage", "the planet of siblings, close allies and the nerve you find with them"),
        ("MK", "Matrukaraka", "Mother & nurture", "the planet of your mother and the care that steadies you"),
        ("PK", "Putrakaraka", "Children & creativity", "the planet of children, students and what you create"),
        ("GK", "Gnatikaraka", "Rivals & obstacles", "the planet of rivals and setbacks, and how you meet them"),
        ("DK", "Darakaraka", "Spouse & partners", "the planet that describes the partner you are drawn to"),
    ]
}

func chartPoint(_ longitude: Double, ascendantSign: Int) -> ChartPoint {
    let lon = pyMod(longitude, 360)
    let s = Int(lon / 30)
    let n = Int(lon / Zodiac.nakshatraSpan)
    return ChartPoint(longitude: pyRound(lon, 4), signIndex: s, sign: Zodiac.signs[s], dms: formatDMS(pyMod(lon, 30)),
                      nakshatra: Zodiac.nakshatras[n], nakshatraIndex: n, house: pyMod(s - ascendantSign, 12) + 1)
}

func arudha(houseSign: Int, planets: [String: Planet]) -> Int {
    let lordSign = planets[Zodiac.lords[houseSign]]!.signIndex
    let distance = pyMod(lordSign - houseSign, 12)
    var pada = (lordSign + distance) % 12
    if [0, 6].contains(pyMod(pada - houseSign, 12)) { pada = (pada + 9) % 12 }
    return pada
}

func computeSignatures(ascendant: Ascendant, planets: [String: Planet], vargas: [String: VargaChart],
                       ayanamsaValue: Double, birthYear: Int) -> Signatures {
    let asc = ascendant.signIndex
    let sunLon = planets["Sun"]!.longitude
    let moonLon = planets["Moon"]!.longitude
    let rahuLon = planets["Rahu"]!.longitude

    // Yogi
    let yogiLon = pyMod(sunLon + moonLon + SignatureTables.yogiConstant, 360)
    let avayogiLon = pyMod(yogiLon + SignatureTables.avayogiOffset, 360)
    func placed(_ name: String) -> Signatures.Placed {
        let p = planets[name]
        return .init(planet: name, sign: p?.sign, house: p?.house, dignity: p?.dignity)
    }
    let yogi = Signatures.Yogi(
        yogiPoint: chartPoint(yogiLon, ascendantSign: asc), avayogiPoint: chartPoint(avayogiLon, ascendantSign: asc),
        yogi: placed(Zodiac.nakshatraLords[Int(pyMod(yogiLon, 360) / Zodiac.nakshatraSpan)]),
        duplicateYogi: placed(Zodiac.lords[Int(yogiLon / 30)]),
        avayogi: placed(Zodiac.nakshatraLords[Int(pyMod(avayogiLon, 360) / Zodiac.nakshatraSpan)]))

    let arudhaIdx = arudha(houseSign: asc, planets: planets)
    let upapadaIdx = arudha(houseSign: (asc + 11) % 12, planets: planets)
    let bhrigu = pyMod(rahuLon + pyMod(moonLon - rahuLon, 360) / 2, 360)

    let ranked = stableSorted(Zodiac.classical, reverse: true) { planets[$0]!.degreeInSign }
    let karakas = zip(SignatureTables.karakaRoles, ranked).map { role, name -> Signatures.Karaka in
        let p = planets[name]!
        return .init(short: role.0, role: role.1, domain: role.2, meaning: role.3, planet: name, sign: p.sign,
                     house: p.house, degreeInSign: pyRound(p.degreeInSign, 4), dms: p.dms)
    }

    let d1 = vargas["D1"]!.placements, d9 = vargas["D9"]!.placements
    let vargottama = (["Ascendant"] + Zodiac.classical + ["Rahu", "Ketu"]).filter {
        guard let a = d1[$0], let b = d9[$0] else { return false }
        return a.signIndex == b.signIndex
    }

    let elongation = pyMod(moonLon - sunLon, 360)
    let phaseIdx = Int(elongation / 45) % 8
    let illumination = (1 - cos(elongation * (Double.pi / 180))) / 2
    let lunarPhase = Signatures.LunarPhase(
        elongation: pyRound(elongation, 3), phase: SignatureTables.lunarPhases[phaseIdx].0, phaseIndex: phaseIdx,
        meaning: SignatureTables.lunarPhases[phaseIdx].1, illumination: pyRound(illumination, 4),
        waxing: elongation < 180)

    let moon = planets["Moon"]!
    let profile = SignatureTables.profiles[moon.nakshatraIndex]
    let syllables = SignatureTables.namakshar[moon.nakshatraIndex]
    let birthStar = Signatures.BirthStar(
        nakshatra: Zodiac.nakshatras[moon.nakshatraIndex], nakshatraIndex: moon.nakshatraIndex, pada: moon.pada,
        lord: Zodiac.nakshatraLords[moon.nakshatraIndex], deity: profile.deity, symbol: profile.symbol,
        stars: profile.stars, shakti: profile.shakti, animal: Panchanga.yoni[moon.nakshatraIndex],
        gana: Panchanga.gana[moon.nakshatraIndex], nameSyllable: syllables[moon.pada - 1], padaSyllables: syllables)

    var shifted: [String: Signatures.ZodiacShift.Body] = [:]
    let bodies: [(String, Double, String, String, Int)] = [
        ("Ascendant", ascendant.longitude, ascendant.sign, ascendant.dms, ascendant.signIndex),
        ("Sun", sunLon, planets["Sun"]!.sign, planets["Sun"]!.dms, planets["Sun"]!.signIndex),
        ("Moon", moonLon, moon.sign, moon.dms, moon.signIndex),
    ]
    for (name, lon, sign, dms, signIndex) in bodies {
        let trop = pyMod(lon + ayanamsaValue, 360)
        let t = Int(trop / 30)
        shifted[name] = .init(siderealSign: sign, siderealDms: dms, tropicalSign: Zodiac.signs[t],
                              tropicalDms: formatDMS(pyMod(trop, 30)), changed: t != signIndex)
    }
    let yearsSince = ayanamsaValue * 3600 / SignatureTables.precessionArcsecPerYear
    let shift = Signatures.ZodiacShift(
        ayanamsaValue: pyRound(ayanamsaValue, 4), ayanamsaDms: formatDMS(ayanamsaValue),
        alignmentYear: ayanamsaValue != 0 ? pyRound(Double(birthYear) - yearsSince) : nil,
        yearsPerDegree: pyRound(3600 / SignatureTables.precessionArcsecPerYear, 1), bodies: shifted)

    return Signatures(
        yogi: yogi,
        arudhaLagna: .init(signIndex: arudhaIdx, sign: Zodiac.signs[arudhaIdx], house: pyMod(arudhaIdx - asc, 12) + 1,
                           lagnaSign: ascendant.sign),
        upapadaLagna: .init(signIndex: upapadaIdx, sign: Zodiac.signs[upapadaIdx],
                            house: pyMod(upapadaIdx - asc, 12) + 1),
        bhriguBindu: chartPoint(bhrigu, ascendantSign: asc), charaKarakas: karakas, vargottama: vargottama,
        lunarPhase: lunarPhase, birthStar: birthStar, zodiacShift: shift)
}
