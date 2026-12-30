import Foundation
import Testing
@testable import AstralEngine

/// The Swift engine must return what the Python engine returns. Fixtures come from
/// ios/scripts/make_golden.py; every value the Swift side emits is compared to the
/// Python value at the same path, and every non-null Python value must be present.
struct GoldenTests {
    static let subjects = ["london_kp", "sydney", "tromso", "new_york_tropical",
                           "kolkata_1905", "delhi_predawn"]

    @Test("Full kundli matches Python", arguments: subjects)
    func kundli(subject: String) throws {
        let f = try Fixture(subject)
        let swift = AstralEngine.kundli(f.birth, now: f.nowLocal)
        try expectMatch(swift, f.golden["kundli"]!, context: "\(subject).kundli")
    }

    @Test("Daily timing matches Python", arguments: subjects)
    func daily(subject: String) throws {
        let f = try Fixture(subject)
        let chart = AstralEngine.kundli(f.birth, now: f.nowLocal)
        let swift = AstralEngine.daily(for: chart, days: 30, nowUTC: f.nowUTC)
        try expectMatch(swift, f.golden["daily"]!, context: "\(subject).daily")
        let day = try #require(swift.calendar.first)
        #expect(swift.today.date == day.date)
        #expect(swift.today.tara?.number == day.tara)
        #expect(swift.today.tara?.count == day.taraCount)
        #expect(swift.today.chandraBala?.house == day.chandraHouse)
        #expect(swift.today.chandraBala?.good == day.chandraGood)
        #expect(swift.today.level == day.level)
    }

    @Test("Transits match Python", arguments: subjects)
    func transits(subject: String) throws {
        let f = try Fixture(subject)
        let chart = AstralEngine.kundli(f.birth, now: f.nowLocal)
        let swift = AstralEngine.transits(for: chart, nowUTC: f.nowUTC)
        try expectMatch(swift, f.golden["transits"]!, context: "\(subject).transits")
    }

    @Test("Alerts match Python", arguments: subjects)
    func alerts(subject: String) throws {
        let f = try Fixture(subject)
        let chart = AstralEngine.kundli(f.birth, now: f.nowLocal)
        let swift = AstralEngine.alerts(for: chart, startUTC: f.nowUTC, days: 365)
        try expectMatch(swift, f.golden["alerts"]!, context: "\(subject).alerts")
    }

    @Test("Birth-time sensitivity matches Python", arguments: subjects)
    func sensitivity(subject: String) throws {
        let f = try Fixture(subject)
        let swift = AstralEngine.sensitivity(f.birth, windowMinutes: 30, now: f.nowLocal)
        try expectMatch(swift, f.golden["sensitivity"]!, context: "\(subject).sensitivity")
    }

    @Test("Compatibility matches Python")
    func compatibility() throws {
        let pairs = try JSONValue.load("pairs")
        guard case .array(let items) = pairs else { Issue.record("pairs.json is not a list"); return }
        for item in items {
            guard case .string(let a)? = item["a"], case .string(let b)? = item["b"] else { continue }
            let fa = try Fixture(a), fb = try Fixture(b)
            let ca = AstralEngine.kundli(fa.birth, now: fa.nowLocal)
            let cb = AstralEngine.kundli(fb.birth, now: fb.nowLocal)
            let result = AstralEngine.compatibility(ca, cb, nameA: ca.name, nameB: cb.name)
            try expectMatch(result.gunaMilan, item["guna_milan"]!, context: "\(a)+\(b).guna_milan")
            try expectMatch(result.insights, item["insights"]!, context: "\(a)+\(b).insights")
        }
    }

    @Test("Whole-sign aspects use the selected Rahu convention", arguments: subjects)
    func signAspects(subject: String) throws {
        let offsets = ["Sun": [7], "Moon": [7], "Mars": [4, 7, 8], "Mercury": [7],
                       "Jupiter": [5, 7, 9], "Venus": [7], "Saturn": [3, 7, 10],
                       "Rahu": [5, 7, 9], "Ketu": []]
        for (name, expected) in offsets {
            #expect(HouseTables.signAspectOffsets(name) == expected)
        }
        #expect(HouseTables.signAspectOffsets("Ascendant").isEmpty)
        let f = try Fixture(subject)
        let chart = AstralEngine.kundli(f.birth, now: f.nowLocal, lifeEvents: false)
        let report = AstralEngine.houseStrength(for: chart)
        for (planet, expectedOffsets) in offsets {
            let from = try #require(chart.planets[planet]?.house)
            let expected = Dictionary(uniqueKeysWithValues: ([0] + expectedOffsets).map { aspect in
                (aspect == 0 ? from : (from + aspect - 2) % 12 + 1, aspect)
            })
            let actual = report.houses.flatMap { h in
                h.influences.filter { $0.planet == planet }.map { (h.house, $0.aspect) }
            }
            #expect(actual.count == expected.count)
            for (house, aspect) in actual {
                #expect(expected[house] == aspect)
            }
        }
    }

    @Test("The comparison catches real differences")
    func comparatorIsStrict() throws {
        let f = try Fixture("delhi_predawn")
        var chart = AstralEngine.kundli(f.birth, now: f.nowLocal)
        chart.planets["Moon"]!.longitude += 0.001
        chart.yogas.removeLast()
        var problems: [String] = []
        compare(try JSONValue.from(chart), f.golden["kundli"]!, path: "kundli", into: &problems)
        #expect(problems.contains { $0.hasPrefix("kundli.planets.Moon.longitude") })
        #expect(problems.contains { $0.hasPrefix("kundli.yogas:") })
    }

    @Test("Python datetime arithmetic is reproduced")
    func timedelta() {
        // timedelta(days=x) rounds the fraction to whole microseconds, ties to even
        #expect(TimeDelta(days: 1.5).micros == 129_600_000_000)
        #expect(TimeDelta(days: -0.25).micros == -21_600_000_000)
        #expect(NaiveDateTime(2000, 3, 1).weekday == 2)
        #expect(NaiveDateTime(1600, 2, 29).addingDays(366).isoDate == "1601-03-01")
    }

    @Test("Python rounding is reproduced")
    func rounding() {
        #expect(pyRound(2.675, 2) == 2.67)   // binary value is just below the tie
        #expect(pyRound(0.125, 2) == 0.12)   // exact tie rounds to even
        #expect(pyRound(2.5) == 2)
        #expect(pyMod(-1.0, 360) == 359)
        #expect(pyMod(-7, 12) == 5)
    }
}

// MARK: - Fixture loading

struct Fixture {
    let golden: JSONValue
    let birth: BirthDetails
    let nowLocal: NaiveDateTime
    let nowUTC: NaiveDateTime

    init(_ name: String) throws {
        golden = try JSONValue.load(name)
        let input = try JSONSerialization.data(withJSONObject: golden["input"]!.foundation)
        birth = try JSONDecoder().decode(BirthDetails.self, from: input)
        nowLocal = try Self.parse(golden["now_local"])
        nowUTC = try Self.parse(golden["now_utc"])
    }

    static func parse(_ value: JSONValue?) throws -> NaiveDateTime {
        guard case .string(let s)? = value else { throw FixtureError.missing("timestamp") }
        let date = s.prefix(10).split(separator: "-").compactMap { Int($0) }
        let time = s.dropFirst(11).split(separator: ":").compactMap { Int($0) }
        return NaiveDateTime(date[0], date[1], date[2], time[0], time[1], time[2])
    }
}

enum FixtureError: Error { case missing(String) }

// MARK: - JSON comparison

indirect enum JSONValue: Decodable {
    case null, bool(Bool), number(Double), string(String), array([JSONValue]), object([String: JSONValue])

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let a = try? c.decode([JSONValue].self) { self = .array(a) }
        else { self = .object(try c.decode([String: JSONValue].self)) }
    }

    subscript(key: String) -> JSONValue? {
        if case .object(let o) = self { return o[key] }
        return nil
    }

    var foundation: Any {
        switch self {
        case .null: return NSNull()
        case .bool(let b): return b
        case .number(let n): return n
        case .string(let s): return s
        case .array(let a): return a.map(\.foundation)
        case .object(let o): return o.mapValues(\.foundation)
        }
    }

    static func load(_ name: String) throws -> JSONValue {
        guard let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures") else {
            throw FixtureError.missing(name)
        }
        return try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: url))
    }

    static func from<T: Encodable>(_ value: T) throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: JSONEncoder().encode(value))
    }
}

/// "is_retrograde", "isRetrograde" and "D9" all normalise to comparable keys.
private func norm(_ key: String) -> String { key.replacingOccurrences(of: "_", with: "").lowercased() }

func compare(_ swift: JSONValue, _ python: JSONValue, path: String, into problems: inout [String]) {
    guard problems.count < 25 else { return }
    switch (swift, python) {
    case (.object(let s), .object(let p)):
        var byNorm: [String: (String, JSONValue)] = [:]
        for (k, v) in s { byNorm[norm(k)] = (k, v) }
        for (k, pv) in p {
            if let (_, sv) = byNorm.removeValue(forKey: norm(k)) {
                compare(sv, pv, path: "\(path).\(k)", into: &problems)
            } else if case .null = pv {
                continue
            } else {
                problems.append("\(path).\(k): missing in Swift")
            }
        }
        for (_, (k, _)) in byNorm { problems.append("\(path).\(k): not in Python output") }
    case (.array(let s), .array(let p)):
        if s.count != p.count { problems.append("\(path): \(s.count) items vs Python \(p.count)"); return }
        for (i, (sv, pv)) in zip(s, p).enumerated() { compare(sv, pv, path: "\(path)[\(i)]", into: &problems) }
    case (.number(let s), .number(let p)):
        let tolerance = max(1e-9, abs(p) * 1e-12)
        if abs(s - p) > tolerance { problems.append("\(path): \(s) vs Python \(p)") }
    case (.string(let s), .string(let p)):
        if s != p { problems.append("\(path): \"\(s)\" vs Python \"\(p)\"") }
    case (.bool(let s), .bool(let p)):
        if s != p { problems.append("\(path): \(s) vs Python \(p)") }
    case (.null, .null):
        break
    default:
        problems.append("\(path): type differs (\(swift) vs Python \(python))")
    }
}

func expectMatch<T: Encodable>(_ value: T, _ golden: JSONValue, context: String) throws {
    var problems: [String] = []
    compare(try JSONValue.from(value), golden, path: context, into: &problems)
    #expect(problems.isEmpty, Comment(rawValue: "\(problems.count) differences:\n" + problems.joined(separator: "\n")))
}
