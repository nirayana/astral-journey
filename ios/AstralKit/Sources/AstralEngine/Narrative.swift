// Port of backend/engine/narrative.py and purusharthas.py.

public struct Insight: Codable, Sendable, Hashable {
    public var title: String
    public var body: String
}

private let ascendantTraits = [
    "Aries": "With Aries rising, the first step often comes before the whole map: direct, eager, ready to try. You may find starting more natural than waiting for others to catch up.",
    "Taurus": "Taurus rising tends to take the world at a walking pace, noticing texture, comfort and what feels dependable. You may prefer to grow something carefully rather than hurry towards the next beginning.",
    "Gemini": "For Gemini rising, an unfamiliar room often holds a dozen possible conversations. Curiosity tends to keep you moving between ideas and people, though staying with one thread may take a little practice.",
    "Cancer": "Cancer rising often notices the atmosphere before the introductions, sensing where a welcome feels warm. You may approach new situations cautiously, with care for familiar people and places close at hand.",
    "Leo": "There is often a generous entrance to Leo rising: warmth, expression, a wish to make the occasion matter. You may enjoy being seen, while learning how much room to leave for quieter voices.",
    "Virgo": "Virgo rising tends to spot the small detail that would make the whole thing work better. You meet the world through practical care, with exacting standards that sometimes need breathing room.",
    "Libra": "With Libra rising, meeting the world often begins with noticing the balance in a room. You may weigh several views before choosing, drawn to fairness and beauty but sometimes reluctant to disturb the peace.",
    "Scorpio": "Scorpio rising tends to watch before opening the door, attentive to what people leave unsaid. You may keep your own counsel until trust takes shape, preferring a few deep connections to many casual ones.",
    "Sagittarius": "An open road often suits Sagittarius rising, whether it leads to a new place or a larger question. You may greet life with candour and enthusiasm, sometimes moving faster than the details can follow.",
    "Capricorn": "Capricorn rising often approaches life as something built course by course, with patience for the work beneath the surface. You may take responsibility readily, though ease can feel less familiar than having a task.",
    "Aquarius": "Aquarius rising tends to stand a little outside the circle, noticing how the whole group works. You may question familiar arrangements and value independent thought, while finding your own way to belong.",
    "Pisces": "With Pisces rising, the edge between your own mood and a room's atmosphere may feel soft. Imagination and empathy often shape your approach, with quiet space offering a chance to hear your own thoughts.",
]
private let sunTraits = [
    "Aries": "The Sun in Aries often finds expression in the spark of a beginning: a challenge, a first attempt, a clear decision. You may feel engaged by action, with patience taking more deliberate attention.",
    "Taurus": "With the Sun in Taurus, steady work may feel more satisfying than a sudden flourish. You often favour something tangible to tend, bringing persistence to what matters and taking time to change direction.",
    "Gemini": "A moving conversation often suits the Sun in Gemini, where one idea opens a door into another. You may express yourself through questions and connections, with variety appealing more than a single settled view.",
    "Cancer": "The Sun in Cancer tends to draw meaning from what feels worth caring for: a home, a person, a shared history. You may express resolve quietly, becoming more direct when something close matters.",
    "Leo": "The Sun in Leo tends to express itself warmly and in full view: creating, hosting or leading. Appreciation carries weight, and play keeps the effort personal.",
    "Virgo": "The Sun in Virgo often prefers useful, well-made work to the spotlight. Craft brings real satisfaction, though flaws can catch your eye sooner than what is already finished.",
    "Libra": "With the Sun in Libra, a decision often resembles a set of scales, each side asking to be heard. You may express yourself through fairness and partnership, sometimes taking longer to locate your own preference.",
    "Scorpio": "The Sun in Scorpio tends to follow a question below its polished surface, looking for what holds up under scrutiny. You may value honesty and depth, with commitment gathering slowly and becoming concentrated.",
    "Sagittarius": "A wider horizon often draws the Sun in Sagittarius, through travel, study or a lively exchange of beliefs. You may favour candour and possibility, while practical limits ask for a different kind of attention.",
    "Capricorn": "The Sun in Capricorn often gives ambition a long timetable, valuing work that can stand on its own. You may express yourself through responsibility and persistence, with recognition feeling more meaningful when earned gradually.",
    "Aquarius": "The Sun in Aquarius puts its conviction into ideas and causes larger than one person. Thinking for yourself matters, and your best work often serves something a whole group shares.",
    "Pisces": "The Sun in Pisces tends to express itself where feeling counts for more than argument: in art, in care for others, in a quiet word. Compassion comes easily, and time alone helps you find your own direction.",
]
private let moonTraits = [
    "Aries": "With the Moon in Aries, feelings often arrive like a struck match: immediate, clear, quick to seek an outlet. You may prefer saying what matters as it happens rather than letting it gather quietly.",
    "Taurus": "The Moon in Taurus often favours familiar comforts: a known place, an unhurried meal, a dependable rhythm. You may settle into feelings gradually, with steadiness appealing and abrupt changes taking time to absorb.",
    "Gemini": "For the Moon in Gemini, a feeling may become clearer halfway through telling someone about it. Conversation and changing perspectives often appeal, though explaining an emotion can be easier than sitting quietly with it.",
    "Cancer": "The Moon in Cancer tends to keep an inner album of people, places and small remembered moments. You may respond closely to the mood around you, with belonging and privacy carrying particular emotional weight.",
    "Leo": "Warmth often matters to the Moon in Leo: being welcomed, being noticed, having something joyful to share. You may express care generously and feel a slight keenly, especially when a gesture goes unseen.",
    "Virgo": "With the Moon in Virgo, care often takes the shape of a small task done thoughtfully. You may turn to familiar routines when feelings become untidy, though some emotions resist being put in order.",
    "Libra": "The Moon in Libra often listens for the point where two voices can meet. You may seek emotional ease through dialogue and reciprocity, sometimes setting your own discomfort aside to keep an exchange gentle.",
    "Scorpio": "For the Moon in Scorpio, feelings often move like deep water, with more happening beneath than is visible above. You may need trust before sharing, and prefer emotional honesty to a quick, tidy resolution.",
    "Sagittarius": "The Moon in Sagittarius often looks for a window when feelings become close and crowded. Humour, space and a wider perspective may appeal, though moving on can sometimes come before understanding what happened.",
    "Capricorn": "With the Moon in Capricorn, affection may look like showing up and doing what was promised. You often hold feelings carefully, valuing dependability while taking time to let someone see what support you need.",
    "Aquarius": "The Moon in Aquarius tends to step back far enough to see the whole pattern. You may approach feelings through reflection and friendship, caring about others while keeping some space around your own inner life.",
    "Pisces": "The Moon in Pisces takes in the mood of the people nearby almost without noticing. Imagination and sympathy come easily, and time alone often helps you tell your own feelings apart from theirs.",
]
private let venusTraits = [
    "Aries": "Venus in Aries often enjoys the first bright exchange: direct interest, playful pursuit, little ceremony. You may favour spontaneity in affection and taste, with a fresh invitation appealing more than a carefully rehearsed gesture.",
    "Taurus": "With Venus in Taurus, affection often lives in things that can be felt: a familiar touch, good food, a well-loved place. You may favour consistency and sensory beauty, taking time to welcome something new.",
    "Gemini": "For Venus in Gemini, a good conversation may be the beginning of attraction and part of what keeps it interesting. You often enjoy wit, shared discoveries and variety, with affection finding its way through words.",
    "Cancer": "Venus in Cancer tends to gather affection around familiar places and small remembered preferences. You may enjoy making someone feel included, with tenderness growing through shared history and a welcome that feels personal.",
    "Leo": "A little theatre often appeals to Venus in Leo: a considered gesture, a celebration, something chosen with flair. You may express affection openly and enjoy appreciation in return, with warmth mattering as much as style.",
    "Virgo": "With Venus in Virgo, affection may be tucked into the detail someone else would overlook. You often favour thoughtful care and simple beauty, though the wish to get things right can make spontaneous expression slower.",
    "Libra": "Venus in Libra often notices how the pieces belong together: colour, conversation, the give and take of affection. You may value grace and mutual consideration, sometimes hesitating to voice a preference that changes the balance.",
    "Scorpio": "For Venus in Scorpio, attraction often asks for the conversation beneath the conversation. You may prefer privacy and emotional depth, taking trust seriously and finding casual affection less compelling than something that feels fully considered.",
    "Sagittarius": "Venus in Sagittarius tends to enjoy affection with an open horizon: shared curiosity, laughter, room to explore. You may be drawn to someone who brings a different perspective, with freedom carrying as much weight as closeness.",
    "Capricorn": "With Venus in Capricorn, affection often takes its time and pays attention to what people do. You may favour quiet commitment and understated beauty, finding a dependable gesture more persuasive than an elaborate declaration.",
    "Aquarius": "Friendship often opens the door for Venus in Aquarius, especially where there is room for an unusual mind. You may value equality and independence in affection, with connection taking forms that leave space for difference.",
    "Pisces": "Venus is exalted in Pisces, where affection tends to be generous, imaginative and quick to forgive. The people you love may be idealised at first, and closeness deepens once the ideal makes room for ordinary detail.",
]
private let marsTraits = [
    "Aries": "Mars in Aries tends to meet a challenge at the starting line, ready to test an idea through action. You may favour a clear obstacle and an immediate response, with pacing requiring more thought than beginning.",
    "Taurus": "With Mars in Taurus, effort often gathers like a wheel finding its rhythm: slow to start, reluctant to stop. You may favour sustained work and tangible progress, though changing course can take persuasion.",
    "Gemini": "For Mars in Gemini, a problem often invites several moves at once: a question, an experiment, a lively debate. You may direct energy through words and quick adjustments, with sustained focus taking deliberate attention.",
    "Cancer": "Mars in Cancer often stirs when something close needs defending, bringing feeling into the decision to act. You may approach effort indirectly at first, with motivation changing according to how secure or welcome a situation feels.",
    "Leo": "A challenge may become a stage for Mars in Leo, inviting creativity, pride and a visible effort. You often prefer work you can put your own stamp on, with recognition sometimes influencing how readily you engage.",
    "Virgo": "Mars in Virgo tends to reach for the right tool and examine where the process catches. You may direct effort into precision and practical improvement, sometimes spending longer refining the method than the task requires.",
    "Libra": "Mars in Libra tends to act through negotiation, weighing what each person needs before moving. Energy goes readily into fairness and advocacy, though choosing a side can take longer than seeing the imbalance.",
    "Scorpio": "Mars in Scorpio often keeps its effort below the surface until there is a reason to show it. You may favour strategy and concentrated work, with determination deepening around questions that do not yield quickly.",
    "Sagittarius": "For Mars in Sagittarius, a cause or a distant goal may provide the spark to get moving. You often bring enthusiasm to an endeavour, though the finishing details can feel smaller than the original vision.",
    "Capricorn": "Mars in Capricorn tends to treat effort as a climb with stages, attending to the next workable foothold. You may favour planning and sustained application, sometimes finding it easier to keep working than to pause.",
    "Aquarius": "Mars in Aquarius puts its energy into changing how things are done, often for a group or a cause. Work goes best with room to question the method, and worst under rules nobody can explain.",
    "Pisces": "Mars in Pisces may move by feel, following an image, a concern for someone or an emerging idea. Effort often arrives in waves, with a meaningful reason to act carrying more weight than a rigid timetable.",
]
private let jupiterTraits = [
    "Aries": "Jupiter in Aries often learns by opening a door and seeing what is on the other side. You may approach growth with initiative and optimism, finding experience persuasive while giving caution a hearing takes practice.",
    "Taurus": "With Jupiter in Taurus, learning may resemble tending a garden: attention to the ground, patience with the season. You often value practical knowledge and steady cultivation, preferring ideas that can take a tangible form.",
    "Gemini": "For Jupiter in Gemini, one question often branches into several others, connecting subjects that first seemed far apart. You may enjoy learning through conversation and variety, with breadth coming more readily than a settled conclusion.",
    "Cancer": "Jupiter in Cancer tends to draw understanding from remembered care and the stories people carry. You may express generosity by making room for others, with learning often feeling personal when it touches home or belonging.",
    "Leo": "A generous stage often suits Jupiter in Leo, where an idea can be shared with warmth and imagination. You may enjoy encouraging others or learning through creative expression, with enthusiasm sometimes running ahead of modest detail.",
    "Virgo": "With Jupiter in Virgo, a large idea often meets a pencil in the margin: questions, corrections, practical uses. You may learn through careful observation and service, finding meaning in small improvements rather than sweeping declarations.",
    "Libra": "Jupiter in Libra learns best in dialogue, testing an idea against someone who sees it differently. Fairness guides your judgement, even when a debate ends without agreement.",
    "Scorpio": "For Jupiter in Scorpio, understanding often begins where an easy explanation ends. You may be drawn to research and difficult questions, willing to examine change closely rather than accepting the first account of what it means.",
    "Sagittarius": "Jupiter in Sagittarius tends to follow the larger question beyond the edge of the map. You may enjoy philosophy, travel or broad study, with conviction feeling lively and a contrary view sometimes requiring extra curiosity.",
    "Capricorn": "With Jupiter in Capricorn, a promising idea may need foundations before it feels worth trusting. You often approach learning through structure and patient effort, asking how a principle holds up in the work of everyday life.",
    "Aquarius": "Jupiter in Aquarius often imagines knowledge as something passed around a circle, improved by different minds. You may enjoy learning through communities and new ideas, with questions about the wider world drawing particular interest.",
    "Pisces": "For Jupiter in Pisces, meaning may emerge through a story, an image or a moment of quiet attention. You often favour compassionate understanding and contemplation, leaving room for questions that resist a single clear answer.",
]

func narrativeInsights(ascendant: Ascendant, planets: [String: Planet]) -> [Insight] {
    let sun = planets["Sun"]!, moon = planets["Moon"]!, venus = planets["Venus"]!
    let mars = planets["Mars"]!, jupiter = planets["Jupiter"]!
    return [
        Insight(title: "Cosmic Architecture · Ascendant in \(ascendant.sign)", body: ascendantTraits[ascendant.sign]!),
        Insight(title: "Soul Vitality · Sun in \(sun.sign)", body: sunTraits[sun.sign]!),
        Insight(title: "Inner Sanctuary · Moon in \(moon.sign) (\(moon.nakshatra))", body: moonTraits[moon.sign]!),
        Insight(title: "Love & Aesthetic · Venus in \(venus.sign)", body: venusTraits[venus.sign]!),
        Insight(title: "Action & Stamina · Mars in \(mars.sign)", body: marsTraits[mars.sign]!),
        Insight(title: "Wisdom & Expansion · Jupiter in \(jupiter.sign)", body: jupiterTraits[jupiter.sign]!),
    ]
}

// MARK: - Purusharthas, elemental geometry, Jaimini karakas

public struct Pillar: Codable, Sendable, Hashable {
    public var name: String
    public var title: String
    public var houses: [Int]
    public var points: Int
    public var percentage: Double
    public var status: String
    public var insight: String
}

public struct Purusharthas: Codable, Sendable, Hashable {
    public var dharma: Pillar
    public var artha: Pillar
    public var kama: Pillar
    public var moksha: Pillar
    public var totalPoints: Int

    public var all: [Pillar] { [dharma, artha, kama, moksha] }
}

func computePurusharthas(savByHouse: [Ashtakavarga.HousePoints]) -> Purusharthas {
    var pts: [Int: Int] = [:]
    for h in savByHouse { pts[h.house] = h.points }
    func sum(_ houses: [Int]) -> Int { houses.reduce(0) { $0 + (pts[$1] ?? 28) } }
    let values = [sum([1, 5, 9]), sum([2, 6, 10]), sum([3, 7, 11]), sum([4, 8, 12])]
    let total = values.reduce(0, +)
    let ideal = 337 / 4.0
    func status(_ p: Int) -> (String, String) {
        let diff = Double(p) - ideal
        if diff >= 5 { return ("High Momentum", "More points here suggest a breeze at your back.") }
        if diff <= -5 { return ("Conscious Cultivation", "Fewer points suggest slower growth, with room for tending.") }
        return ("Balanced Flow", "Near the midpoint, this reading suggests an even rhythm.")
    }
    func pillar(_ i: Int, _ name: String, _ title: String, _ houses: [Int]) -> Pillar {
        let (st, insight) = status(values[i])
        return Pillar(name: name, title: title, houses: houses, points: values[i],
                      percentage: pyRound(Double(values[i]) / Double(total) * 100, 1), status: st, insight: insight)
    }
    return Purusharthas(
        dharma: pillar(0, "Dharma", "Purpose, Vitality & Right Action", [1, 5, 9]),
        artha: pillar(1, "Artha", "Wealth, Career & Material Mastery", [2, 6, 10]),
        kama: pillar(2, "Kama", "Desire, Relational Harmony & Community", [3, 7, 11]),
        moksha: pillar(3, "Moksha", "Inner Sanctuary, Healing & Liberation", [4, 8, 12]),
        totalPoints: total)
}

public struct ElementalGeometry: Codable, Sendable, Hashable {
    public var elements: [String: Int]
    public var elementPercentages: [String: Double]
    public var dominantElement: String
    public var dominantInsight: String
    public var modalities: [String: Int]
    public var modalityPercentages: [String: Double]
    public var gunas: [String: Int]
    public var gunaPercentages: [String: Double]
}

enum Elements {
    static let order = ["Fire", "Earth", "Air", "Water"]
    static let modalities = ["Cardinal", "Fixed", "Dual"]
    static func element(_ sign: Int) -> String { order[sign % 4] }
    static func modality(_ sign: Int) -> String { modalities[sign % 3] }
    static let gunas = ["Sun": "Sattva", "Moon": "Sattva", "Jupiter": "Sattva", "Mercury": "Rajas", "Venus": "Rajas",
                        "Mars": "Tamas", "Saturn": "Tamas", "Rahu": "Tamas", "Ketu": "Tamas"]
}

func computeElementalGeometry(planets: [String: Planet], ascendant: Ascendant) -> ElementalGeometry {
    var elements = ["Fire": 0, "Earth": 0, "Air": 0, "Water": 0]
    var modalities = ["Cardinal": 0, "Fixed": 0, "Dual": 0]
    var gunas = ["Sattva": 0, "Rajas": 0, "Tamas": 0]
    elements[Elements.element(ascendant.signIndex)]! += 1
    modalities[Elements.modality(ascendant.signIndex)]! += 1
    let counted = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu"]
    for name in counted {
        guard let p = planets[name] else { continue }
        elements[Elements.element(p.signIndex)]! += 1
        modalities[Elements.modality(p.signIndex)]! += 1
        gunas[Elements.gunas[name]!]! += 1
    }
    let dominant = Elements.order.reduce(Elements.order[0]) { elements[$1]! > elements[$0]! ? $1 : $0 }
    let insights = [
        "Fire": "Fire leads this balance, suggesting the spark of a beginning. You may favour initiative and possibility, sometimes moving before the details settle.",
        "Earth": "Earth leads this balance, suggesting a garden tended over time. You may favour practical work and patience, taking longer to welcome a change.",
        "Air": "Air leads this balance, where conversation may carry an idea further. You often favour curiosity and connection, with several perspectives asking for attention.",
        "Water": "Water leads this balance, suggesting sensitivity to a room's changing mood. You may favour empathy and reflection, with quiet space helping feelings become clearer.",
    ]
    return ElementalGeometry(
        elements: elements,
        elementPercentages: elements.mapValues { pyRound(Double($0) / 10 * 100, 1) },
        dominantElement: dominant, dominantInsight: insights[dominant]!,
        modalities: modalities,
        modalityPercentages: modalities.mapValues { pyRound(Double($0) / 10 * 100, 1) },
        gunas: gunas,
        gunaPercentages: gunas.mapValues { pyRound(Double($0) / Double(counted.count) * 100, 1) })
}

public struct JaiminiKarakas: Codable, Sendable, Hashable {
    public struct Karaka: Codable, Sendable, Hashable {
        public var planet: String
        public var degreeInSign: Double
        public var dms: String
        public var sign: String
        public var nakshatra: String
        public var pada: Int?
        public var meaning: String?
    }
    public var atmakaraka: Karaka
    public var amatyakaraka: Karaka
}

private let atmakarakaMeanings = [
    "Sun": "With the Sun as soul planet, honest self-expression sits at the centre. Leading and being recognised may matter more than you expect.",
    "Moon": "The Moon as soul planet puts feeling and belonging at the centre. You respond tenderly, and closeness matters as much as your own emotional space.",
    "Mars": "For Mars as soul planet, courage may look like a helping hand. You often favour direct action, with impatience sometimes accompanying the wish to help.",
    "Mercury": "Mercury as soul planet often follows a conversation's thread towards understanding. You may value careful words, sometimes explaining a feeling before letting it settle.",
    "Jupiter": "With Jupiter as soul planet, a good question often opens a wider room. You may enjoy sharing ideas, with conviction sometimes making reconsideration feel difficult.",
    "Venus": "Venus as soul planet often notices care in a small gesture. You may value affection and beauty, while keeping harmony can complicate saying what matters.",
    "Saturn": "For Saturn as soul planet, care often looks like work quietly repeated. You may value patience, with duty sometimes leaving little room for your own ease.",
]

func computeJaiminiKarakas(planets: [String: Planet]) -> JaiminiKarakas {
    let ranked = stableSorted(Zodiac.classical, reverse: true) { planets[$0]!.degreeInSign }
    let ak = planets[ranked[0]]!, amk = planets[ranked[1]]!
    return JaiminiKarakas(
        atmakaraka: .init(planet: ak.name, degreeInSign: pyRound(ak.degreeInSign, 4), dms: ak.dms, sign: ak.sign,
                          nakshatra: ak.nakshatra, pada: ak.pada, meaning: atmakarakaMeanings[ak.name]),
        amatyakaraka: .init(planet: amk.name, degreeInSign: pyRound(amk.degreeInSign, 4), dms: amk.dms,
                            sign: amk.sign, nakshatra: amk.nakshatra))
}
