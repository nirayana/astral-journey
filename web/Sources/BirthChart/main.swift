import AstralEngine
import Foundation

// Keep the web response independent of the SwiftUI app's reading and time-sensitive views.
struct BirthChart: Encodable {
    let engineVersion = AstralEngine.version
    let ephemeris = "Nirayana"
    let ayanamsaName: String
    let ayanamsaValue: Double
    let tzOffset: Double
    let ascendant: Ascendant
    let planets: [String: Planet]
    let vargas: [String: VargaChart]

    init(_ birth: BirthDetails) {
        let chart = AstralEngine.kundli(birth, lifeEvents: false)
        ayanamsaName = chart.ayanamsaName
        ayanamsaValue = chart.ayanamsaValue
        tzOffset = birth.tzOffset
        ascendant = chart.ascendant
        planets = chart.planets
        vargas = chart.vargas
    }
}

struct Options: Decodable {
    var returnYear: Int?
    var returnLat: Double?
    var returnLon: Double?
    var returnTzOffset: Double?
    var returnPlace: String?
    var timeAccuracy: String?
    var today: String?
    var days: Int?
    var start: String?
    var windowMinutes: Int?
    var asOf: Double?
    var transitLat: Double?
    var transitLon: Double?
    var transitTzOffset: Double?
}

struct CalendarInput: Decodable {
    let lat, lon, tzOffset: Double
    let moonNakshatraIndex, moonSignIndex: Int
    let ayanamsa: String?
}

struct Pair: Decodable {
    let boy, girl: BirthDetails
}

struct Comparison: Encodable {
    let matching: GunaMilan
    let insights: CompatibilityInsights
    let boyChart, girlChart: Kundli
}

struct StrengthReport: Encodable {
    let shadbala: Shadbala
    let houses: HouseStrength
}

let decoder = JSONDecoder()
decoder.keyDecodingStrategy = .convertFromSnakeCase
let encoder = JSONEncoder()
encoder.keyEncodingStrategy = .convertToSnakeCase
encoder.outputFormatting = .sortedKeys
let modes = ["lahiri", "krishnamurti", "raman", "fagan_bradley", "yukteshwar", "tropical"]

func validPlace(_ lat: Double, _ lon: Double, _ offset: Double) -> Bool {
    (-90...90).contains(lat) && (-180...180).contains(lon) && (-14...14).contains(offset)
}

func validate(_ b: BirthDetails) {
    guard AstralEngine.supports(b), (1...12).contains(b.month), (1...31).contains(b.day),
          (0...23).contains(b.hour), (0...59).contains(b.minute), (0...59).contains(b.second),
          validPlace(b.lat, b.lon, b.tzOffset), modes.contains(b.ayanamsa),
          ["mean", "true"].contains(b.nodeType),
          DateComponents(year: b.year, month: b.month, day: b.day)
            .isValidDate(in: Calendar(identifier: .gregorian)) else { exit(2) }
}

func calculate(_ operation: String, _ data: Data) throws -> Data {
    let options = try decoder.decode(Options.self, from: data)
    let days = options.days ?? 365
    let window = options.windowMinutes ?? 60
    let moment = options.asOf.map(Date.init(timeIntervalSince1970:)) ?? Date()
    guard (1...730).contains(days), (5...180).contains(window),
          (-3786825600...5574960000).contains(moment.timeIntervalSince1970) else { exit(2) }
    let utc = NaiveDateTime.utcNow(moment)
    if operation == "daily" {
        let d = try decoder.decode(CalendarInput.self, from: data)
        guard validPlace(d.lat, d.lon, d.tzOffset), (0..<27).contains(d.moonNakshatraIndex),
              (0..<12).contains(d.moonSignIndex), modes.contains(d.ayanamsa ?? "lahiri") else { exit(2) }
        if let start = options.start {
            guard start.count == 10, let date = NaiveDateTime.fromISODate(start),
                  (1851...2147).contains(date.components.year) else { exit(2) }
        }
        let request = DailyRequest(lat: d.lat, lon: d.lon, tzOffset: d.tzOffset,
                                   moonNakshatraIndex: d.moonNakshatraIndex, moonSignIndex: d.moonSignIndex,
                                   ayanamsa: d.ayanamsa ?? "lahiri", days: days, start: options.start)
        return try encoder.encode(AstralEngine.daily(request, nowUTC: utc))
    }
    if operation == "matching" {
        let pair = try decoder.decode(Pair.self, from: data)
        validate(pair.boy)
        validate(pair.girl)
        let a = AstralEngine.kundli(pair.boy, at: moment, lifeEvents: false)
        let b = AstralEngine.kundli(pair.girl, at: moment, lifeEvents: false)
        let result = AstralEngine.compatibility(a, b, nameA: a.name, nameB: b.name)
        return try encoder.encode(Comparison(matching: result.gunaMilan, insights: result.insights,
                                             boyChart: a, girlChart: b))
    }
    let birth = try decoder.decode(BirthDetails.self, from: data)
    validate(birth)
    if operation == "birth-chart" { return try encoder.encode(BirthChart(birth)) }
    if operation == "solar-return", let year = options.returnYear {
        guard (options.returnLat == nil) == (options.returnLon == nil),
              validPlace(options.returnLat ?? birth.lat, options.returnLon ?? birth.lon,
                         options.returnTzOffset ?? birth.tzOffset) else { exit(2) }
        return try encoder.encode(SolarReturn(birth, year: year,
                                              placeLat: options.returnLat, placeLon: options.returnLon,
                                              placeOffset: options.returnTzOffset, placeName: options.returnPlace))
    }
    if operation == "almanac" {
        return try encoder.encode(Almanac(birth, context: try decoder.decode(AlmanacInput.self, from: data)))
    }
    if operation == "sensitivity" {
        return try encoder.encode(AstralEngine.sensitivity(birth, windowMinutes: window, at: moment))
    }
    if operation == "transit-snapshot" {
        let natal = AstralEngine.kundli(birth, at: moment, lifeEvents: false)
        let tr = AstralEngine.transits(for: natal, nowUTC: utc)
        let tOffset = options.transitTzOffset ?? birth.tzOffset
        let tLat = options.transitLat ?? birth.lat
        let tLon = options.transitLon ?? birth.lon
        guard validPlace(tLat, tLon, tOffset) else { exit(2) }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: Int((tOffset * 3600).rounded()))!
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: moment)
        // Match the native Gochar table's fixed transit convention.
        var skyDetails = birth
        skyDetails.ayanamsa = "lahiri"
        skyDetails.nodeType = "mean"
        skyDetails.year = comps.year ?? 2026
        skyDetails.month = comps.month ?? 1
        skyDetails.day = comps.day ?? 1
        skyDetails.hour = comps.hour ?? 12
        skyDetails.minute = comps.minute ?? 0
        skyDetails.second = comps.second ?? 0
        skyDetails.lat = tLat
        skyDetails.lon = tLon
        skyDetails.tzOffset = tOffset
        guard AstralEngine.supports(skyDetails) else { exit(2) }
        return try encoder.encode(TransitSnapshot(transits: tr, skyChart: BirthChart(skyDetails)))
    }
    let chart = AstralEngine.kundli(birth, at: moment, lifeEvents: ["calculate", "reading"].contains(operation))
    switch operation {
    case "reading":
        return try encoder.encode(WebReading(chart, birth: birth, accuracy: options.timeAccuracy,
                                             moment: moment, todayISO: options.today))
    case "calculate": return try encoder.encode(chart)
    case "transits": return try encoder.encode(AstralEngine.transits(for: chart, nowUTC: utc))
    case "alerts": return try encoder.encode(AstralEngine.alerts(for: chart, startUTC: utc, days: days))
    case "strength":
        let shadbala = AstralEngine.shadbala(for: chart)
        return try encoder.encode(StrengthReport(shadbala: shadbala,
                                               houses: AstralEngine.houseStrength(for: chart, shadbala: shadbala)))
    default: exit(2)
    }
}

// Only the operation appears in process arguments. Birth records arrive on stdin.
do {
    let input = FileHandle.standardInput.readDataToEndOfFile()
    let result = try calculate(CommandLine.arguments.dropFirst().first ?? "birth-chart", input)
    FileHandle.standardOutput.write(result)
} catch is DecodingError {
    exit(2)
} catch {
    exit(1)
}
