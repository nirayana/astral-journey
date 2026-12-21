// Port of backend/engine/yogas_doshas.py.

public struct MangalDosha: Codable, Sendable, Hashable {
    public struct Details: Codable, Sendable, Hashable {
        public var fromLagnaHouse: Int
        public var isFromLagna: Bool
        public var fromMoonHouse: Int
        public var isFromMoon: Bool
        public var fromVenusHouse: Int
        public var isFromVenus: Bool
    }
    public var hasDosha: Bool
    public var isCancelled: Bool
    public var severity: String
    public var summary: String
    public var details: Details
    public var cancellations: [String]
}

public struct SadeSati: Codable, Sendable, Hashable {
    public var status: String
    public var phase: String
    public var description: String
    public var transitSaturnSign: String
    public var transitSaturnSignIdx: Int
    public var natalMoonSign: String
    public var relativeHouse: Int
}

public struct KaalSarp: Codable, Sendable, Hashable {
    public var hasDosha: Bool
    public var isPartial: Bool
    public var type: String
    public var rahuHouse: Int
    public var description: String
}

public struct Yoga: Codable, Sendable, Hashable {
    public var name: String
    public var category: String
    public var planet: String
    public var nature: String
    public var description: String
}

func checkMangalDosha(planets: [String: Planet], ascendantSign: Int) -> MangalDosha {
    let mars = planets["Mars"]!.signIndex
    let moon = planets["Moon"]!.signIndex
    let venus = planets["Venus"]!.signIndex
    let hLagna = pyMod(mars - ascendantSign, 12) + 1
    let hMoon = pyMod(mars - moon, 12) + 1
    let hVenus = pyMod(mars - venus, 12) + 1
    let doshaHouses = [1, 2, 4, 7, 8, 12]
    let inLagna = doshaHouses.contains(hLagna)
    let inMoon = doshaHouses.contains(hMoon)
    let inVenus = doshaHouses.contains(hVenus)
    let has = inLagna || inMoon || inVenus

    var cancellations: [String] = []
    if [0, 7].contains(mars) {
        cancellations.append("Mars is in its own sign, Aries or Scorpio. This meets a traditional mitigating rule for Kuja Dosha.")
    } else if mars == 9 {
        cancellations.append("Mars is exalted in Capricorn. This meets a traditional mitigating rule for Kuja Dosha.")
    }
    if hLagna == 1 && mars == 0 {
        cancellations.append("Mars in the 1st house in Aries forms Ruchaka Yoga and meets a traditional cancellation rule for Kuja Dosha.")
    }
    if hLagna == 4 && [0, 7].contains(mars) {
        cancellations.append("Mars in the 4th house in its own sign meets a traditional cancellation rule for Kuja Dosha.")
    }
    if hLagna == 7 && [9, 11].contains(mars) {
        cancellations.append("Mars in the 7th house in Capricorn or Pisces meets a traditional exception for Kuja Dosha.")
    }
    if hLagna == 8 && [8, 11].contains(mars) {
        cancellations.append("Mars in the 8th house in Sagittarius or Pisces meets a traditional cancellation rule for Kuja Dosha.")
    }
    if hLagna == 12 && [1, 6].contains(mars) {
        cancellations.append("Mars in the 12th house in Taurus or Libra meets a traditional cancellation rule for Kuja Dosha.")
    }
    if [0, 4, 6, 8].contains(pyMod(mars - planets["Jupiter"]!.signIndex, 12)) {
        cancellations.append("Jupiter joins or aspects Mars. This meets a traditional mitigating rule for Kuja Dosha.")
    }
    if mars == moon {
        cancellations.append("The Moon and Mars are conjunct, forming Chandra-Mangala Yoga. This meets a traditional mitigating rule for Kuja Dosha.")
    }
    let cancelled = !cancellations.isEmpty
    let severity: String, summary: String
    if !has {
        severity = "None"
        summary = "This chart does not meet the Mangal Dosha placement rule."
    } else if cancelled {
        severity = "Cancelled (Nivritti)"
        summary = "The Mangal Dosha placement rule is met, with a traditional cancellation rule also met."
    } else {
        let count = [inLagna, inMoon, inVenus].filter { $0 }.count
        severity = count >= 2 ? "High" : "Moderate"
        let from = [("Lagna", inLagna), ("Moon", inMoon), ("Venus", inVenus)].filter { $0.1 }.map { $0.0 }
        summary = "The active Mangal Dosha rule is met from \(from.joined(separator: ", "))."
    }
    return MangalDosha(hasDosha: has, isCancelled: cancelled, severity: severity, summary: summary,
                       details: .init(fromLagnaHouse: hLagna, isFromLagna: inLagna, fromMoonHouse: hMoon,
                                      isFromMoon: inMoon, fromVenusHouse: hVenus, isFromVenus: inVenus),
                       cancellations: cancellations)
}

func checkSadeSati(natalMoonSign: Int, reference: NaiveDateTime, at momentJD: Double? = nil) -> SadeSati {
    Sky.setSiderealMode(1)
    let c = reference.components
    let jd = momentJD ?? Sky.julday(c.year, c.month, c.day, 12.0)
    let saturn = pyMod(Sky.calc(jd, Sky.saturn, Sky.flagSidereal | Sky.flagSpeed)[0], 360)
    let sign = Int(saturn / 30)
    let diff = pyMod(sign - natalMoonSign, 12)
    let s = Zodiac.signs[sign]
    var status = "Inactive", phase = "None"
    var description = "Transit Saturn is currently in \(s), which is the \(diff + 1)th house from natal Moon (\(Zodiac.signs[natalMoonSign]))."
    switch diff {
    case 11:
        status = "Active"; phase = "Rising Phase (1st Charan)"
        description = "Saturn is transiting \(s), 12th from the natal Moon, beginning Sade Sati. The opening phase turns attention towards the quieter work of reflection, responsibility and considering what needs room in daily life."
    case 0:
        status = "Active"; phase = "Peak Phase (2nd Charan)"
        description = "Saturn is transiting \(s), the natal Moon sign, in the middle phase of Sade Sati. This phase is read through patience and emotional steadiness, with attention to the responsibilities held close to home."
    case 1:
        status = "Active"; phase = "Setting Phase (3rd Charan)"
        description = "Saturn is transiting \(s), 2nd from the natal Moon, in the concluding phase of Sade Sati. The reading turns towards family and material responsibilities: what is shared, what is kept and what needs tending."
    case 3:
        status = "Active"; phase = "Kantaka Shani (Small Panoti / 4th Dhaiya)"
        description = "Saturn is transiting \(s), 4th from the natal Moon, a Dhaiya transit. Home and work responsibilities come into the reading, with attention to the foundations and familiar structures of daily life."
    case 7:
        status = "Active"; phase = "Ashtama Shani (8th Dhaiya)"
        description = "Saturn is transiting \(s), 8th from the natal Moon, a Dhaiya transit. The reading centres on uncertainty and adjustment, with patience as a theme when a clear picture takes time to emerge."
    default:
        break
    }
    return SadeSati(status: status, phase: phase, description: description, transitSaturnSign: s,
                    transitSaturnSignIdx: sign, natalMoonSign: Zodiac.signs[natalMoonSign], relativeHouse: diff + 1)
}

private let kaalSarpTypes: [Int: (String, String)] = [
    1: ("Anant Kaal Sarp", "Rahu is in the 1st house and Ketu in the 7th. This pattern is read through the balance between personal identity and partnership."),
    2: ("Kulik Kaal Sarp", "Rahu is in the 2nd house and Ketu in the 8th. Family, speech and the distinction between personal and shared resources frame this reading."),
    3: ("Vasuki Kaal Sarp", "Rahu is in the 3rd house and Ketu in the 9th. Siblings, initiative and exploration frame this reading, alongside questions about inherited beliefs and wider learning."),
    4: ("Shankhpal Kaal Sarp", "Rahu is in the 4th house and Ketu in the 10th. Home, family and belonging frame this reading, alongside work and public responsibilities."),
    5: ("Padma Kaal Sarp", "Rahu is in the 5th house and Ketu in the 11th. The reading connects personal creativity and learning with children, friendships and collective aspirations."),
    6: ("Mahapadma Kaal Sarp", "Rahu is in the 6th house and Ketu in the 12th. Daily effort and responsibilities frame this reading, alongside solitude and connections with distant places."),
    7: ("Takshak Kaal Sarp", "Rahu is in the 7th house and Ketu in the 1st. This pattern is read through personal and business partnerships, alongside questions about individual identity."),
    8: ("Karkotak Kaal Sarp", "Rahu is in the 8th house and Ketu in the 2nd. Change and shared resources frame this reading, alongside questions about what feels familiar or dependable."),
    9: ("Shankhachur Kaal Sarp", "Rahu is in the 9th house and Ketu in the 3rd. This pattern brings broader learning and beliefs into conversation with everyday inquiry and initiative."),
    10: ("Ghatak Kaal Sarp", "Rahu is in the 10th house and Ketu in the 4th. The reading turns towards public roles and work, alongside the private foundations of home."),
    11: ("Vishdhar Kaal Sarp", "Rahu is in the 11th house and Ketu in the 5th. Friendships, resources and shared aspirations frame this reading, alongside personal interests and creative expression."),
    12: ("Sheshnag Kaal Sarp", "Rahu is in the 12th house and Ketu in the 6th. Expenditure, reflection and distant places frame this reading, alongside the practical demands of daily life."),
]

func checkKaalSarp(planets: [String: Planet]) -> KaalSarp {
    let rahu = planets["Rahu"]!.longitude
    let ketu = planets["Ketu"]!.longitude
    let rahuHouse = planets["Rahu"]!.house
    let arc = pyMod(ketu - rahu, 360)
    var side1 = 0, side2 = 0
    for p in Zodiac.classical {
        if pyMod(planets[p]!.longitude - rahu, 360) <= arc { side1 += 1 } else { side2 += 1 }
    }
    let (typeName, typeDesc) = kaalSarpTypes[rahuHouse] ?? ("Kaal Sarp Yoga", "")
    if side1 == 7 || side2 == 7 {
        let direction = side1 == 7 ? "Udit (Ascending)" : "Anudit (Descending)"
        return KaalSarp(hasDosha: true, isPartial: false, type: "\(typeName) (Complete)", rahuHouse: rahuHouse,
                        description: "\(typeName) (\(direction)): All seven classical planets lie on one side of the Rahu–Ketu axis. \(typeDesc)")
    }
    if side1 == 6 || side2 == 6 {
        return KaalSarp(hasDosha: false, isPartial: true, type: "Partial \(typeName) (Anshik)", rahuHouse: rahuHouse,
                        description: "Six classical planets lie on one side of the Rahu–Ketu axis and one lies outside it. Tradition counts this as a partial Kaal Sarp pattern.")
    }
    return KaalSarp(hasDosha: false, isPartial: false, type: "None", rahuHouse: rahuHouse,
                    description: "This chart has no Kaal Sarp pattern: the seven classical planets fall on both sides of the Rahu–Ketu axis.")
}

/// "the Sun" and "the Moon"; other planets by name.
func theBody(_ p: String) -> String { p == "Sun" || p == "Moon" ? "the \(p)" : p }

func evaluateYogas(planets: [String: Planet], ascendantSign: Int) -> [Yoga] {
    var yogas: [Yoga] = []
    let kendra = [1, 4, 7, 10]
    func p(_ name: String) -> Planet { planets[name]! }
    func nth(_ n: Int) -> String { ordinalSuffix(n) }

    let mahapurusha: [(String, String, [Int], String)] = [
        ("Ruchaka Yoga (Pancha Mahapurusha)", "Mars", [0, 7, 9],
         "Ruchaka Yoga: tradition reads it as a strong drive to lead and to meet a challenge directly."),
        ("Bhadra Yoga (Pancha Mahapurusha)", "Mercury", [2, 5],
         "Bhadra Yoga: tradition reads it as a quick, practical mind that learns fast and explains well."),
        ("Hamsa Yoga (Pancha Mahapurusha)", "Jupiter", [3, 8, 11],
         "Hamsa Yoga: tradition reads it as a teacher's temperament, generous with what it knows and guided by principle."),
        ("Malavya Yoga (Pancha Mahapurusha)", "Venus", [1, 6, 11],
         "Malavya Yoga: tradition reads it as a keen eye for beauty and a gift for putting people at ease."),
        ("Sasa Yoga (Pancha Mahapurusha)", "Saturn", [6, 9, 10],
         "Sasa Yoga: tradition reads it as staying power, the person who organises the work and sees it through."),
    ]
    for (name, planet, signs, text) in mahapurusha where kendra.contains(p(planet).house) && signs.contains(p(planet).signIndex) {
        let pl = p(planet)
        let kind = pl.dignity.lowercased().hasPrefix("exalted") ? "its sign of exaltation" : "a sign it rules"
        yogas.append(Yoga(name: name, category: "Pancha Mahapurusha", planet: planet, nature: "Auspicious",
                          description: "\(planet) in \(pl.sign), \(kind), sits in your \(nth(pl.house)) house, an angle, forming \(text)"))
    }

    let moonSign = p("Moon").signIndex
    let jupFromMoon = pyMod(p("Jupiter").signIndex - moonSign, 12) + 1
    if kendra.contains(jupFromMoon) {
        let where_ = jupFromMoon == 1 ? "Jupiter shares the Moon's sign" : "Jupiter sits \(nth(jupFromMoon)) from the Moon, an angle from it"
        yogas.append(Yoga(name: "Gaja Kesari Yoga", category: "Auspicious Yoga", planet: "Jupiter & Moon",
                          nature: "Highly Auspicious",
                          description: "\(where_), forming Gaja Kesari Yoga: tradition links it with sound judgement and a good name."))
    }

    let sunSign = p("Sun").signIndex
    if sunSign == p("Mercury").signIndex {
        let note = p("Mercury").isCombust ? "; Mercury is combust, so close to the Sun that tradition counts the yoga weaker"
                                          : "; Mercury is far enough from the Sun not to be combust"
        yogas.append(Yoga(name: "Budhaditya Yoga", category: "Intellectual Yoga", planet: "Sun & Mercury",
                          nature: "Auspicious",
                          description: "The Sun and Mercury share \(Zodiac.signs[sunSign]), forming Budhaditya Yoga: tradition links it with a sharp, articulate mind\(note)."))
    }

    if moonSign == p("Mars").signIndex {
        yogas.append(Yoga(name: "Chandra-Mangala Yoga", category: "Dhana / Wealth Yoga", planet: "Moon & Mars",
                          nature: "Auspicious",
                          description: "The Moon and Mars share \(Zodiac.signs[moonSign]), forming Chandra-Mangala Yoga: tradition links it with acting quickly on feelings and a practical head for money."))
    }

    let dusthana = [6, 8, 12]
    let lord6 = Zodiac.lords[(ascendantSign + 5) % 12]
    let lord8 = Zodiac.lords[(ascendantSign + 7) % 12]
    let lord12 = Zodiac.lords[(ascendantSign + 11) % 12]
    if dusthana.contains(p(lord6).house) {
        yogas.append(Yoga(name: "Harsha Yoga (Vipreet Raj Yoga)", category: "Vipreet Raj Yoga", planet: lord6,
                          nature: "Protective",
                          description: "Your 6th lord, \(theBody(lord6)), sits in your \(nth(p(lord6).house)) house, forming Harsha Yoga: tradition reads it as resilience, doing well under competition and strain."))
    }
    if dusthana.contains(p(lord8).house) {
        yogas.append(Yoga(name: "Sarala Yoga (Vipreet Raj Yoga)", category: "Vipreet Raj Yoga", planet: lord8,
                          nature: "Protective",
                          description: "Your 8th lord, \(theBody(lord8)), sits in your \(nth(p(lord8).house)) house, forming Sarala Yoga: tradition reads it as steadiness through upheaval and a knack for recovering."))
    }
    if dusthana.contains(p(lord12).house) {
        yogas.append(Yoga(name: "Vimala Yoga (Vipreet Raj Yoga)", category: "Vipreet Raj Yoga", planet: lord12,
                          nature: "Protective",
                          description: "Your 12th lord, \(theBody(lord12)), sits in your \(nth(p(lord12).house)) house, forming Vimala Yoga: tradition reads it as care with money and contentment with little."))
    }

    // Kemadruma: no planet (other than the Sun and the nodes) either side of the Moon. A planet in a
    // kendra prevents it, and then there is nothing to report: a yoga that never formed can't be
    // "cancelled" (the maintainer's astrologer, 2026-10-05). It is named only when it truly forms.
    let adjacent = [(moonSign + 1) % 12, pyMod(moonSign - 1, 12)]
    let hasNeighbour = ["Mars", "Mercury", "Jupiter", "Venus", "Saturn"].contains { adjacent.contains(p($0).signIndex) }
    let inKendra = ["Mars", "Mercury", "Jupiter", "Venus"].contains { kendra.contains(p($0).house) }
    if !hasNeighbour && !inKendra {
        yogas.append(Yoga(name: "Kemadruma Yoga", category: "Challenging Formation", planet: "Moon",
                          nature: "Inauspicious",
                          description: "No planet sits in the signs either side of the Moon, and none in an angle, so Kemadruma Yoga forms: tradition reads it as stretches of feeling unsupported, and of learning to stand alone."))
    }

    // Dhana Yoga from the 2nd and 11th lords (BPHS): both in wealth houses (1, 2, 5, 9, 11), or the
    // two joined in one sign. When one planet rules both houses it cannot join itself, so only its
    // house counts (FB-07 C2).
    let lord2 = Zodiac.lords[(ascendantSign + 1) % 12]
    let lord11 = Zodiac.lords[(ascendantSign + 10) % 12]
    let wealth = [1, 2, 5, 9, 11]
    let reading = "forming a Dhana Yoga: tradition counts it among the combinations for wealth, with money and gains as a recurring theme."
    if lord2 == lord11 {
        if wealth.contains(p(lord2).house) {
            yogas.append(Yoga(name: "Dhana Yoga", category: "Wealth Yoga", planet: lord2, nature: "Highly Auspicious",
                              description: "\(theBody(lord2).prefix(1).uppercased() + theBody(lord2).dropFirst()) rules both your 2nd and 11th houses and sits in your \(nth(p(lord2).house)), a house of wealth, \(reading)"))
        }
    } else if p(lord2).signIndex == p(lord11).signIndex {
        yogas.append(Yoga(name: "Dhana Yoga", category: "Wealth Yoga", planet: "\(lord2) & \(lord11)", nature: "Highly Auspicious",
                          description: "Your 2nd lord, \(theBody(lord2)), and 11th lord, \(theBody(lord11)), share \(p(lord2).sign), \(reading)"))
    } else if wealth.contains(p(lord2).house) && wealth.contains(p(lord11).house) {
        yogas.append(Yoga(name: "Dhana Yoga", category: "Wealth Yoga", planet: "\(lord2) & \(lord11)", nature: "Highly Auspicious",
                          description: "Your 2nd lord, \(theBody(lord2)), sits in your \(nth(p(lord2).house)) house and your 11th lord, \(theBody(lord11)), in your \(nth(p(lord11).house)), both houses of wealth, \(reading)"))
    }
    return yogas
}
