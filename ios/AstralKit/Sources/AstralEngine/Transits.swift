// Port of backend/engine/transits.py: planets now, counted from the natal Ascendant and Moon.

public struct Transits: Codable, Sendable, Hashable {
    public struct Position: Codable, Sendable, Hashable {
        public var sign: String
        public var signIndex: Int
        public var dms: String
        public var retrograde: Bool
        public var houseFromAsc: Int
        public var houseFromMoon: Int
    }
    public var timestamp: String
    public var transits: [String: Position]
    public var insights: [String]
}

func calculateTransits(ascSign: Int, moonSign: Int, nowUTC: NaiveDateTime, lat: Double, lon: Double) -> Transits {
    let c = nowUTC.components
    let chart = computeChart(year: c.year, month: c.month, day: c.day, hour: c.hour, minute: c.minute, second: c.second,
                             lat: lat, lon: lon, tzOffset: 0, ayanamsa: "lahiri", nodeType: "mean")
    let planets = chart.planets
    var insights: [String] = []

    let saturnRel = pyMod(planets["Saturn"]!.signIndex - moonSign, 12)
    if [11, 0, 1].contains(saturnRel) {
        let phase = saturnRel == 11 ? "Rising" : saturnRel == 0 ? "Peak" : "Setting"
        insights.append("Saturn is in the \(phase) phase of Sade Sati, counted from the natal Moon. This reading often favours a slower, steadier rhythm.")
    }
    let jupiterRel = pyMod(planets["Jupiter"]!.signIndex - moonSign, 12)
    if [1, 4, 6, 8, 10].contains(jupiterRel) {
        insights.append("Jupiter occupies a supportive house from the natal Moon in this reading. A wider horizon may appeal through learning and exploration.")
    } else if jupiterRel == 7 {
        insights.append("Jupiter is transiting the 8th house from the natal Moon. This reading may favour looking beneath the surface of familiar assumptions.")
    }
    if [2, 5, 10].contains(pyMod(planets["Mars"]!.signIndex - moonSign, 12)) {
        insights.append("Mars occupies a supportive house from the natal Moon in this reading. Initiative may have the spark of a first attempt.")
    }

    var transits: [String: Transits.Position] = [:]
    for name in Zodiac.bodies where !["Uranus", "Neptune", "Pluto"].contains(name) {
        let p = planets[name]!
        transits[name] = .init(sign: p.sign, signIndex: p.signIndex, dms: p.dms, retrograde: p.isRetrograde,
                               houseFromAsc: pyMod(p.signIndex - ascSign, 12) + 1,
                               houseFromMoon: pyMod(p.signIndex - moonSign, 12) + 1)
    }
    return Transits(timestamp: nowUTC.isoFormat + "Z", transits: transits, insights: insights)
}
