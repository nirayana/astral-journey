// Port of backend/engine/matching.py (Ashtakoot Guna Milan) and compatibility.py.

public struct Koot: Codable, Sendable, Hashable {
    public var name: String
    public var maxPoints: Int
    public var obtained: Double
    public var boy: String?
    public var girl: String?
    public var boyLord: String?
    public var girlLord: String?
    public var desc: String
}

public struct GunaMilan: Codable, Sendable, Hashable {
    public struct MoonSummary: Codable, Sendable, Hashable {
        public var moonSign: String
        public var nakshatra: String
        public var pada: Int
    }
    public var totalScore: Double
    public var maxScore: Int
    public var percentage: Double
    public var verdict: String
    public var recommendation: String
    public var koots: [Koot]
    public var dynamics: [Insight]
    public var boySummary: MoonSummary
    public var girlSummary: MoonSummary
}

private let yoniIndex = [0, 1, 2, 3, 3, 4, 5, 2, 5, 6, 6, 7, 8, 9, 8, 9, 10, 10, 4, 11, 12, 11, 13, 0, 13, 7, 1]
private let yoniEnemies: Set<[Int]> = [[0, 8], [8, 0], [1, 13], [13, 1], [2, 11], [11, 2], [3, 12], [12, 3],
                                       [4, 10], [10, 4], [5, 6], [6, 5], [7, 9], [9, 7]]

func computeGunaMilan(boy: [String: Planet], girl: [String: Planet]) -> GunaMilan {
    let bMoon = boy["Moon"]!, gMoon = girl["Moon"]!
    let bs = bMoon.signIndex, gs = gMoon.signIndex
    let bn = bMoon.nakshatraIndex, gn = gMoon.nakshatraIndex
    var koots: [Koot] = []

    // Varna (1)
    let ranks = ["Brahmin": 4, "Kshatriya": 3, "Vaishya": 2, "Shudra": 1]
    let bv = Panchanga.varna[bs], gv = Panchanga.varna[gs]
    let varna = ranks[bv]! >= ranks[gv]! ? 1.0 : 0.0
    koots.append(Koot(name: "Varna", maxPoints: 1, obtained: varna, boy: bv, girl: gv,
                      desc: varna == 1 ? "Boy (\(bv)) >= Girl (\(gv)): Meets the traditional Varna scoring rule."
                                       : "Girl (\(gv)) is higher in Varna than Boy (\(bv))."))

    // Vashya (2)
    let bva = Panchanga.vashya[bs], gva = Panchanga.vashya[gs]
    var vashya = 0.5
    if bva == gva {
        vashya = 2
    } else if bva == "Dvipada (Human)" && (gva == "Chatushpada (Quadruped)" || gva == "Jalachara (Watery)") {
        vashya = 1
    }
    koots.append(Koot(name: "Vashya", maxPoints: 2, obtained: vashya, boy: bva, girl: gva,
                      desc: "Traditional Vashya category score: \(pyFloatString(vashya))/2 points."))

    // Tara (3)
    let bInauspicious = [3, 5, 7].contains((pyMod(bn - gn, 27) + 1) % 9)
    let gInauspicious = [3, 5, 7].contains((pyMod(gn - bn, 27) + 1) % 9)
    let tara = !bInauspicious && !gInauspicious ? 3.0 : (!bInauspicious || !gInauspicious ? 1.5 : 0.0)
    koots.append(Koot(name: "Tara (Dina)", maxPoints: 3, obtained: tara,
                      desc: "Traditional Tara count score: \(pyFloatString(tara))/3 points."))

    // Yoni (4)
    let by = yoniIndex[bn], gy = yoniIndex[gn]
    let yoni: Double, yoniDesc: String
    if by == gy {
        (yoni, yoniDesc) = (4, "The Yoni categories match, receiving the full score under this traditional rule.")
    } else if yoniEnemies.contains([by, gy]) {
        (yoni, yoniDesc) = (0, "The Yoni categories form a traditional opposing pair, receiving no points under this rule.")
    } else {
        (yoni, yoniDesc) = (2, "The Yoni categories form a neutral or friendly pair under this traditional rule.")
    }
    koots.append(Koot(name: "Yoni", maxPoints: 4, obtained: yoni, boy: Panchanga.yoni[bn], girl: Panchanga.yoni[gn],
                      desc: yoniDesc))

    // Graha Maitri (5)
    let lb = Zodiac.lords[bs], lg = Zodiac.lords[gs]
    var maitri = 5.0
    if lb != lg {
        switch Dignity.friendship(lb, lg) + Dignity.friendship(lg, lb) {
        case 2: maitri = 5
        case 1: maitri = 4
        case 0: maitri = 3
        case -1: maitri = 1
        default: maitri = 0
        }
    }
    koots.append(Koot(name: "Graha Maitri", maxPoints: 5, obtained: maitri, boyLord: lb, girlLord: lg,
                      desc: "Traditional relationship score between Moon sign lords (\(lb) & \(lg)): \(pyFloatString(maitri))/5 points."))

    // Gana (6)
    let bg = Panchanga.gana[bn], gg = Panchanga.gana[gn]
    var gana = 0.0
    if bg == gg {
        gana = 6
    } else if Set([bg, gg]) == ["Deva", "Manushya"] {
        gana = 5
    } else if Set([bg, gg]) == ["Deva", "Rakshasa"] {
        gana = 1
    }
    koots.append(Koot(name: "Gana", maxPoints: 6, obtained: gana, boy: bg, girl: gg,
                      desc: "Traditional Gana category score (\(bg) & \(gg)): \(pyFloatString(gana))/6 points."))

    // Bhakoot (7)
    let pair = [pyMod(gs - bs, 12) + 1, pyMod(bs - gs, 12) + 1].sorted()
    let bhakoot: Double, bhakootDesc: String
    if [[2, 12], [6, 8], [5, 9]].contains(pair) {
        if lb == lg {
            (bhakoot, bhakootDesc) = (7, "Bhakoot Dosha (\(pair[0])/\(pair[1])): the shared Moon sign lord, \(lb), meets a traditional cancellation rule.")
        } else {
            (bhakoot, bhakootDesc) = (0, "Bhakoot Dosha (\(pair[0])/\(pair[1])): this sign relationship meets the traditional dosha rule.")
        }
    } else {
        (bhakoot, bhakootDesc) = (7, "Bhakoot relationship (\(pair[0])/\(pair[1])): this sign relationship receives the full score under the traditional rule.")
    }
    koots.append(Koot(name: "Bhakoot", maxPoints: 7, obtained: bhakoot, desc: bhakootDesc))

    // Nadi (8)
    let bnadi = Panchanga.nadi[bn], gnadi = Panchanga.nadi[gn]
    let nadi: Double, nadiDesc: String
    if bnadi != gnadi {
        (nadi, nadiDesc) = (8, "The Nadi categories differ (\(bnadi) & \(gnadi)), receiving the full score under this traditional rule.")
    } else if bs == gs && bn != gn {
        (nadi, nadiDesc) = (8, "The Moon signs match and the nakshatras differ. This meets a traditional cancellation rule for Nadi Dosha.")
    } else if bn == gn {
        (nadi, nadiDesc) = (0, "Nadi Dosha (\(bnadi)): The nakshatra and Nadi categories match under this traditional rule.")
    } else if lb == lg {
        (nadi, nadiDesc) = (8, "The Moon signs share a planetary lord. This meets a traditional cancellation rule for Nadi Dosha.")
    } else {
        (nadi, nadiDesc) = (0, "Nadi Dosha (\(bnadi)): The Nadi categories match under this traditional rule.")
    }
    koots.append(Koot(name: "Nadi", maxPoints: 8, obtained: nadi, boy: bnadi, girl: gnadi, desc: nadiDesc))

    let total = koots.reduce(0.0) { $0 + $1.obtained }
    let verdict: String, recommendation: String
    if total >= 28 {
        verdict = "Uttam (Excellent Match)"
        recommendation = "In the highest traditional Guna Milan band, 28 points or more. The score reads only the two Moons; the rest of the two charts adds detail to the picture."
    } else if total >= 18 {
        verdict = "Madhyam (Good / Acceptable Match)"
        recommendation = "At or above the traditional 18-point threshold. Guna Milan reads only the two Moons; the rest of the two charts tells more."
    } else {
        verdict = "Ashubh (Low Compatibility)"
        recommendation = "Below the traditional 18-point threshold. Guna Milan reads only the two Moons; the other chart findings add context that this score cannot hold."
    }

    var dynamics: [Insight] = []
    let water = ["Cancer", "Scorpio", "Pisces"]
    if bMoon.sign == gMoon.sign {
        dynamics.append(Insight(title: "Emotional Resonance (Moon)", body: "The two Moons share a sign, suggesting some familiar emotional rhythms. You may recognise a response in each other, while still finding that similar feelings take different forms in two lives."))
    } else if water.contains(bMoon.sign) && water.contains(gMoon.sign) {
        dynamics.append(Insight(title: "Emotional Depth (Moon)", body: "Both Moons are in water signs, where feeling often colours the whole conversation. Emotional receptivity is a shared theme in this reading, though each person may need a different amount of closeness or quiet."))
    } else {
        dynamics.append(Insight(title: "Emotional Growth (Moon)", body: "The Moons are in different signs, suggesting different emotional rhythms. What one person voices quickly, the other may hold or consider differently; the sign contrast offers a starting point for noticing those differences."))
    }
    if boy["Mercury"]?.sign == girl["Mercury"]?.sign {
        dynamics.append(Insight(title: "Mental Synergy (Mercury)", body: "Mercury shares a sign in both charts, suggesting familiar routes through a conversation. You may recognise how the other approaches a question, while shared habits of thought can still lead to different conclusions."))
    } else {
        dynamics.append(Insight(title: "Mental Complement (Mercury)", body: "Mercury is in different signs, suggesting different routes through a conversation. One person's preferred way of asking or explaining may take time for the other to recognise, leaving room for more than one perspective."))
    }

    return GunaMilan(totalScore: pyRound(total, 1), maxScore: 36, percentage: pyRound(total / 36 * 100, 1),
                     verdict: verdict, recommendation: recommendation, koots: koots, dynamics: dynamics,
                     boySummary: .init(moonSign: bMoon.sign, nakshatra: bMoon.nakshatra, pada: bMoon.pada),
                     girlSummary: .init(moonSign: gMoon.sign, nakshatra: gMoon.nakshatra, pada: gMoon.pada))
}

// MARK: - Beyond the score

public struct CompatibilityInsights: Codable, Sendable, Hashable {
    public struct Finding: Codable, Sendable, Hashable, Identifiable {
        public var area: String
        public var tone: String
        public var title: String
        public var detail: String
        public var id: String { area + title }
    }
    public var findings: [Finding]
    public var counts: [String: Int]
}

private let signDistance: [Int: (String, String)] = [
    1: ("supportive", "the same sign, suggesting a familiar rhythm in this part of the two charts"),
    7: ("supportive", "opposite signs (1/7), suggesting contrasting approaches that may complement each other"),
    5: ("supportive", "trine (5/9), a supportive sign relationship suggesting some common ground"),
    9: ("supportive", "trine (5/9), a supportive sign relationship suggesting some common ground"),
    4: ("mixed", "square (4/10), suggesting different priorities that may both ask for room"),
    10: ("mixed", "square (4/10), suggesting different priorities that may both ask for room"),
    3: ("mixed", "3/11, a sign relationship read through cooperation and shared interests"),
    11: ("mixed", "3/11, a sign relationship read through cooperation and shared interests"),
    2: ("caution", "2/12, a less supportive sign relationship in this comparison, with different ideas of what feels secure"),
    12: ("caution", "2/12, a less supportive sign relationship in this comparison, with different ideas of what feels secure"),
    6: ("caution", "6/8, a challenging sign relationship in this comparison, suggesting approaches that may take time to understand"),
    8: ("caution", "6/8, a challenging sign relationship in this comparison, suggesting approaches that may take time to understand"),
]

private func dignityTone(_ dignity: String) -> String {
    if ["Exalted", "Moolatrikona", "Own Sign", "Great Friend", "Friend"].contains(where: dignity.hasPrefix) { return "supportive" }
    if ["Debilitated", "Great Enemy", "Enemy"].contains(where: dignity.hasPrefix) { return "caution" }
    return "mixed"
}

/// "Debilitated (Neecha)" → "debilitated"
private func dignityWord(_ dignity: String) -> String {
    String(dignity.components(separatedBy: " (")[0]).lowercased()
}

func computeCompatibilityInsights(_ a: Kundli, _ b: Kundli, nameA: String, nameB: String) -> CompatibilityInsights {
    var findings: [CompatibilityInsights.Finding] = []
    func add(_ area: String, _ tone: String, _ title: String, _ detail: String) {
        findings.append(.init(area: area, tone: tone, title: title, detail: detail))
    }
    let people = [(nameA, a), (nameB, b)]

    for (name, chart) in people {
        let seventh = (chart.ascendant.signIndex + 6) % 12
        let lord = Zodiac.lords[seventh]
        let lp = chart.planets[lord]!
        let occupants = Zodiac.bodies.filter {
            chart.planets[$0]!.signIndex == seventh && !["Uranus", "Neptune", "Pluto"].contains($0)
        }
        let sav = chart.ashtakavarga.sarvashtakavarga.byHouse.first { $0.house == 7 }?.points
        var tone = dignityTone(lp.dignity)
        if [6, 8, 12].contains(lp.house) {
            tone = tone == "supportive" ? "mixed" : "caution"
        } else if let sav, sav >= 28, tone == "mixed" {
            tone = "supportive"
        }
        let occ = occupants.isEmpty ? "" : "; holds \(occupants.joined(separator: ", "))"
        let savText = sav.map { ", \($0) SAV points" } ?? ""
        add("7th house", tone, "\(name)'s house of partnership",
            "7th house \(Zodiac.signs[seventh])\(savText). Its lord \(lord) is in the \(ordinalSuffix(lp.house)) house, \(dignityWord(lp.dignity))\(occ).")
    }

    for (name, chart) in people {
        let v = chart.planets["Venus"]!
        var tone = dignityTone(v.dignity)
        if v.isCombust { tone = tone != "supportive" ? "caution" : "mixed" }
        add("Venus", tone, "\(name)'s Venus",
            "Venus in \(v.sign) (house \(v.house)), \(dignityWord(v.dignity))\(v.isCombust ? ", combust" : "").")
    }

    for (name, chart) in people {
        let d9 = chart.vargas["D9"]!
        let seventh = (d9.ascendantSignIndex + 6) % 12
        let lord = Zodiac.lords[seventh]
        let lordSign = d9.placements[lord]!.signIndex
        let state: String, tone: String
        if lordSign == Int(Dignity.exaltation[lord]! / 30) {
            (state, tone) = ("exalted", "supportive")
        } else if Dignity.ownSigns[lord]?.contains(lordSign) == true {
            (state, tone) = ("in its own sign", "supportive")
        } else if lordSign == Int(Dignity.debilitation[lord]! / 30) {
            (state, tone) = ("debilitated", "caution")
        } else {
            let house = pyMod(lordSign - d9.ascendantSignIndex, 12) + 1
            (state, tone) = ("in the \(ordinalSuffix(house)) house of the D9", [6, 8, 12].contains(house) ? "caution" : "mixed")
        }
        add("Navamsha", tone, "\(name)'s marriage chart (D9)", "D9 rises in \(d9.ascendantSign); its 7th lord \(lord) is \(state).")
    }

    let ma = checkMangalDosha(planets: a.planets, ascendantSign: a.ascendant.signIndex)
    let mb = checkMangalDosha(planets: b.planets, ascendantSign: b.ascendant.signIndex)
    let activeA = ma.hasDosha && !ma.isCancelled
    let activeB = mb.hasDosha && !mb.isCancelled
    if activeA == activeB {
        add("Mangal Dosha", "supportive", "The Mangal Dosha classifications match",
            activeA ? "Both charts meet the active Mangal Dosha rule. Tradition treats this matching classification as a mitigating factor."
                    : "Neither chart meets the active Mangal Dosha rule.")
    } else {
        add("Mangal Dosha", "caution", "The Mangal Dosha classifications differ",
            "Only \(activeA ? nameA : nameB)'s chart meets the active Mangal Dosha rule. Tradition treats the difference as a point for further interpretation.")
    }

    for (label, useAsc) in [("Ascendants", true), ("Moons", false)] {
        let sa = useAsc ? a.ascendant.signIndex : a.planets["Moon"]!.signIndex
        let sb = useAsc ? b.ascendant.signIndex : b.planets["Moon"]!.signIndex
        let (tone, text) = signDistance[pyMod(sb - sa, 12) + 1]!
        add("Sign harmony", tone, "The two \(label.lowercased())", "\(Zodiac.signs[sa]) and \(Zodiac.signs[sb]) are \(text).")
    }

    for ((na, ca), (nb, cb)) in [((nameA, a), (nameB, b)), ((nameB, b), (nameA, a))] {
        let ascB = cb.ascendant.signIndex
        for planet in ["Moon", "Venus"] {
            let s = ca.planets[planet]!.signIndex
            if s == ascB {
                add("Cross-links", "supportive", "\(na)'s \(planet) rises in \(nb)'s chart",
                    "\(na)'s \(planet) is in \(Zodiac.signs[s]), \(nb)'s Ascendant sign. This link may suggest a feeling of recognition in how the two people meet each other.")
            } else if s == (ascB + 6) % 12 {
                add("Cross-links", "supportive", "\(na)'s \(planet) sits on \(nb)'s 7th house",
                    "\(na)'s \(planet) is in \(Zodiac.signs[s]), the sign of \(nb)'s partnership house.")
            }
        }
    }

    for ((na, ca), (nb, cb)) in [((nameA, a), (nameB, b)), ((nameB, b), (nameA, a))] {
        let dk = firstMin(Zodiac.classical) { ca.planets[$0]!.degreeInSign }!
        let dkSign = ca.planets[dk]!.signIndex
        if dkSign == cb.ascendant.signIndex || dkSign == cb.planets["Moon"]!.signIndex {
            let whereText = dkSign == cb.ascendant.signIndex ? "Ascendant" : "Moon sign"
            add("Jaimini", "supportive", "\(na)'s Darakaraka shares a sign with \(nb)'s \(whereText)",
                "\(na)'s Darakaraka \(dk) is in \(Zodiac.signs[dkSign]), \(nb)'s \(whereText).")
        }
    }

    if let mdA = a.dashas.currentRunning?.mahadasha, let mdB = b.dashas.currentRunning?.mahadasha {
        let rel = mdA != mdB ? Dignity.friendship(mdA, mdB) : 1
        let relB = mdA != mdB ? Dignity.friendship(mdB, mdA) : 1
        let score = rel + relB
        let tone: String, text: String
        if ["Rahu", "Ketu"].contains(mdA) || ["Rahu", "Ketu"].contains(mdB) {
            (tone, text) = ("mixed", "one period is ruled by a lunar node, bringing change and uncertainty into this timing reading")
        } else if score >= 1 {
            (tone, text) = ("supportive", "the combined relationship of their lords is supportive in this timing comparison, suggesting some common ground")
        } else if score <= -1 {
            (tone, text) = ("caution", "the combined relationship of their lords is less supportive in this timing comparison, suggesting different priorities")
        } else {
            (tone, text) = ("mixed", "their lords are neutral to each other")
        }
        add("Timing", tone, "The current chapters in both charts", "\(nameA) is in \(mdA) Mahadasha, \(nameB) in \(mdB): \(text).")
    }

    var counts: [String: Int] = [:]
    for t in ["supportive", "mixed", "caution"] { counts[t] = findings.filter { $0.tone == t }.count }
    return CompatibilityInsights(findings: findings, counts: counts)
}
