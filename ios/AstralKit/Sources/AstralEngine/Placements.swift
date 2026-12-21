import Foundation

// Placement readings for the bodies the approved 72 don't cover (Mercury, Saturn, Rahu, Ketu), in
// the same voice (COPY_TONE): two sentences, one image or rhythm, tendencies not fate. Written
// 2026-10-05 at the maintainer's request; recorded in docs/COPY_TONE.md. Swift only.

public enum Placements {
    /// Each body's twelve readings, Aries first.
    static let readings: [String: [String]] = [
        "Mercury": [
            "Mercury in Aries tends to think out loud and at speed, the first idea arriving before the question is finished. You may enjoy debate and quick decisions, with second thoughts sometimes worth waiting for.",
            "With Mercury in Taurus, thought often moves at the pace of a careful craftsperson, turning an idea over until it feels solid. You may prefer practical knowledge and a steady voice to clever talk.",
            "Mercury is at home in Gemini, where the mind tends to juggle three conversations and enjoy all of them. Curiosity may lead you everywhere at once, with depth arriving when one thread is followed through.",
            "Mercury in Cancer often remembers how something was said as well as what was said. You may think with feeling, learning best where you feel safe and choosing words that look after the listener.",
            "With Mercury in Leo, ideas tend to arrive with a sense of occasion, ready to be shared from the front of the room. You may speak with warmth and conviction, enjoying an audience for what you've worked out.",
            "Mercury is strongest in Virgo, where the mind tends to sort, label and improve almost without trying. You may notice the detail others skip, with a care for accuracy that sometimes needs permission to rest.",
            "Mercury in Libra tends to weigh both sides before speaking, looking for the sentence that keeps everyone in the room. You may think best in conversation, with fairness and tact guiding what you say.",
            "With Mercury in Scorpio, the mind often reads between the lines, interested in what lies beneath the obvious answer. You may research deeply and speak sparingly, saving your words for what matters.",
            "Mercury in Sagittarius tends to think in big pictures and long journeys, happier with meaning than with fine print. You may teach or wander through ideas, with the details catching up a little later.",
            "Mercury in Capricorn often thinks like an architect, planning in stages and testing each step. You may value useful knowledge and plain speech, preferring an idea that works to one that merely dazzles.",
            "With Mercury in Aquarius, thought tends to run ahead of convention, drawn to systems, networks and new ways of seeing. You may enjoy ideas that serve the group, sometimes from a slightly detached vantage point.",
            "Mercury in Pisces often thinks in images and impressions rather than lists. You may understand people intuitively and express yourself through story or art, with practical details sometimes needing a second pass.",
        ],
        "Saturn": [
            "Saturn in Aries tends to meet the urge to rush with a lesson in patience, like a sprinter learning the long distance. You may find courage growing steadier with practice, and waiting becoming a strength of its own.",
            "With Saturn in Taurus, security is often built slowly and deliberately, one dependable stone at a time. You may value what lasts, with patience around money and comfort tending to pay quiet dividends.",
            "Saturn in Gemini tends to bring discipline to the mind, turning restless curiosity into careful study. You may take words seriously, preferring to say less and mean it, with learning deepening over the years.",
            "Saturn in Cancer often asks for structure around the tender places: home, family and feeling. You may carry responsibility for those close to you, with emotional steadiness growing out of practice rather than ease.",
            "With Saturn in Leo, self-expression tends to be earned rather than assumed, like a performer rehearsing long before the stage. You may hold yourself to high standards, with authority arriving through reliability over time.",
            "Saturn in Virgo tends to favour method, patience and work done properly. You may be at your steadiest with a clear routine and a craft to refine, with the inner critic needing an occasional rest.",
            "Saturn is exalted in Libra, where fairness tends to become a working practice rather than an ideal. You may take commitments seriously and weigh decisions with care, with partnerships deepening through shared responsibility.",
            "With Saturn in Scorpio, endurance often works below the surface, like roots holding through a long winter. You may handle pressure quietly and keep your own counsel, with trust given slowly and kept long.",
            "Saturn in Sagittarius tends to test beliefs against experience, keeping the principles that survive the journey. You may become a careful teacher of what you've learned, with faith grounded in practice rather than promise.",
            "Saturn is at home in Capricorn, where ambition tends to take the form of a long, steady climb. You may plan for the long term and earn standing through persistence, with rest needing a place in the plan too.",
            "With Saturn in Aquarius, a sense of duty often extends to the group, the community or the system as a whole. You may work patiently towards shared goals, with independence and responsibility learning to sit side by side.",
            "Saturn in Pisces tends to give shape to the intangible, like a quiet harbour wall against a changing sea. You may bring discipline to imagination or service, with gentle boundaries around others' needs worth keeping.",
        ],
        "Rahu": [
            "Rahu in Aries tends to sharpen the appetite to go first, to try what hasn't been tried. You may feel drawn to independence and bold starts, with the larger lesson often in finishing what the spark begins.",
            "With Rahu in Taurus, the hunger is often for security, beauty and the solid things of life. You may pursue comfort and resources with determination, discovering along the way how much is enough.",
            "Rahu in Gemini tends to amplify curiosity: the urge to know, to connect and to say something new. You may thrive on information and networks, with a restless mind sometimes needing one subject to settle into.",
            "Rahu in Cancer often stirs a longing for belonging, for a home or family that feels truly your own. You may build or seek new kinds of nest, with emotional needs that ask to be named rather than guessed.",
            "With Rahu in Leo, the appetite tends to be for recognition, creativity and a stage of your own. You may be drawn to lead or to perform, finding the spotlight feels best when it also lights others.",
            "Rahu in Virgo tends to channel ambition into skill, service and getting things exactly right. You may be drawn to unusual methods or modern tools, with perfectionism worth noticing before it turns to worry.",
            "Rahu in Libra often turns the appetite towards partnership, diplomacy and the art of balance. You may be drawn to people from different worlds, learning a great deal about yourself through others.",
            "With Rahu in Scorpio, curiosity tends to run deep, towards mysteries, research and what others keep hidden. You may be drawn to transformation and intensity, with trust a theme to explore with care.",
            "Rahu in Sagittarius tends to stir a hunger for meaning, travel and teachings from far away. You may chase big ideas across borders, with the search itself often teaching more than any single answer.",
            "Rahu in Capricorn often fuels a drive for achievement and a place within the world's structures. You may climb with unusual determination, with the question of what success is for worth returning to.",
            "With Rahu in Aquarius, the appetite tends to be for innovation, community and the future. You may be drawn to new technologies, causes or circles, with your individuality finding its place within the group.",
            "Rahu in Pisces tends to deepen the pull towards imagination, spirit and the unseen. You may be drawn to art, retreat or faraway places, with grounding habits helping dreams take a usable shape.",
        ],
        "Ketu": [
            "Ketu in Aries tends to bring an instinctive courage that doesn't need applause. You may act alone and decisively when needed, less attached to winning than to doing what feels right.",
            "With Ketu in Taurus, there is often an ease in letting go of possessions and comforts that others hold tightly. You may find simplicity suits you, with security coming from within rather than from things.",
            "Ketu in Gemini tends to bring an intuitive mind that knows more than it can always explain. You may tire of small talk and endless information, preferring the one insight that cuts through.",
            "Ketu in Cancer often brings an inward, self-contained emotional life, at home within yourself before anywhere else. You may hold family ties lightly or in your own way, with care offered quietly rather than loudly.",
            "With Ketu in Leo, the need for recognition tends to loosen, leaving creativity done for its own sake. You may lead without seeking credit, comfortable stepping back from the centre of the stage.",
            "Ketu in Virgo tends to bring practical skill that comes easily, almost from memory. You may serve without fuss, with a habit of dismissing your own competence worth gently questioning.",
            "Ketu in Libra often brings a detachment from social expectations and the need to please. You may value independence within relationships, finding balance more in your own centre than in others' approval.",
            "With Ketu in Scorpio, depth and intuition tend to come naturally, like knowing the way through a dark room. You may be drawn to research or the spiritual, with intensity held calmly rather than displayed.",
            "Ketu in Sagittarius tends to bring an inner wisdom that doesn't need a doctrine to support it. You may question received beliefs and teachers, trusting the understanding you have arrived at yourself.",
            "Ketu in Capricorn often loosens the grip of status and worldly ambition. You may work hard without needing the title, sensing that the duty matters more than the recognition attached to it.",
            "With Ketu in Aquarius, there is often a quiet distance from crowds and causes, even while understanding them well. You may contribute to groups in your own way, valuing solitude as much as belonging.",
            "Ketu in Pisces tends to bring a natural ease with solitude, imagination and the spiritual. You may find meaning in retreat and quiet service, with everyday practicalities asking for a gentle anchor.",
        ],
    ]

    /// The eyebrow each reading carries in Story & Yogas, as the approved readings do.
    static let themes = ["Mercury": "Mind & Voice", "Saturn": "Time & Endurance", "Rahu": "Appetite & the New", "Ketu": "Letting Go & Insight"]

    /// How tradition pictures a partner, by the sign on the 7th house. A type, not a forecast.
    static let partners = [
        "energetic and direct, often with a quick, athletic bearing",
        "steady and sensual, often with a calm, solid presence and a pleasant voice",
        "quick and curious, often slim and expressive, with lively hands and eyes",
        "caring and receptive, often with a soft, rounded face and an attentive gaze",
        "warm and proud, often with an upright bearing and a generous smile",
        "precise and thoughtful, often neat, youthful-looking and well put together",
        "gracious and fair-minded, often well proportioned, with a pleasing manner",
        "intense and private, often with a penetrating gaze and a magnetic stillness",
        "open and principled, often tall or long-limbed, with an easy laugh",
        "serious and capable, often lean and reserved, growing more at ease with time",
        "independent and idealistic, often distinctive in style, friendly but a little detached",
        "gentle and imaginative, often soft-featured, with dreamy, expressive eyes",
    ]

    /// The reading for one of these four bodies in a sign, if there is one.
    public static func reading(_ body: String, signIndex: Int) -> String? {
        readings[body].flatMap { (0..<12).contains(signIndex) ? $0[signIndex] : nil }
    }

    /// The four bodies' readings for a chart, shaped like the approved narrative (for Story & Yogas).
    public static func narrative(for k: Kundli) -> [Insight] {
        ["Mercury", "Saturn", "Rahu", "Ketu"].compactMap { p in
            let pl = k.planet(p)
            return reading(p, signIndex: pl.signIndex).map { Insight(title: "\(themes[p]!) · \(p) in \(pl.sign)", body: $0) }
        }
    }
}
