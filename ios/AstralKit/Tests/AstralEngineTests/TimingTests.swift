import Foundation
import Testing
@testable import AstralEngine

/// Wall-clock cost of each entry point, printed with TIMING=1 in a release build.
struct TimingTests {
    @Test func timings() throws {
        guard ProcessInfo.processInfo.environment["TIMING"] != nil else { return }
        let fixture = try Fixture("delhi_predawn")
        let birth = fixture.birth
        func time<T>(_ label: String, _ body: () -> T) -> T {
            var samples: [Double] = []
            var result: T?
            for _ in 0..<7 {
                let start = ContinuousClock.now
                result = body()
                let elapsed = start.duration(to: .now).components
                samples.append(Double(elapsed.seconds) * 1000 + Double(elapsed.attoseconds) / 1e15)
            }
            samples.sort()
            print(String(format: "TIME %@ median %.3f ms range %.3f...%.3f ms", label,
                         samples[3], samples.first!, samples.last!))
            return result!
        }
        // The first chart includes the external kernel's one-time load; report it separately.
        let cold = ContinuousClock.now
        let initial = AstralEngine.kundli(birth, now: fixture.nowLocal, lifeEvents: false)
        let elapsed = cold.duration(to: .now).components
        print(String(format: "TIME cold chart %.3f ms", Double(elapsed.seconds) * 1000 + Double(elapsed.attoseconds) / 1e15))
        let chart = time("kundli") { AstralEngine.kundli(birth, now: fixture.nowLocal) }
        let quick = time("kundli fast") { AstralEngine.kundli(birth, now: fixture.nowLocal, lifeEvents: false) }
        #expect(initial == quick)
        let life = time("life scan") { AstralEngine.lifeEvents(for: quick) }
        #expect(life == chart.lifeEvents)
        _ = time("daily 8") { AstralEngine.daily(for: chart, days: 8, nowUTC: fixture.nowUTC) }
        _ = time("daily 365") { AstralEngine.daily(for: chart, days: 365, nowUTC: fixture.nowUTC) }
        _ = time("alerts 365") { AstralEngine.alerts(for: chart, startUTC: fixture.nowUTC, days: 365) }
        _ = time("shadbala") { AstralEngine.shadbala(for: chart) }
        _ = time("houses") { AstralEngine.houseStrength(for: chart) }
        _ = time("sensitivity ±30") { AstralEngine.sensitivity(birth, windowMinutes: 30, now: fixture.nowLocal) }
        _ = time("sensitivity ±120") { AstralEngine.sensitivity(birth, windowMinutes: 120, now: fixture.nowLocal) }
        _ = time("dashas") { computeVimshottariDasha(birth: birth.localDateTime, moonLongitude: chart.planet("Moon").longitude, reference: fixture.nowLocal) }
    }
}
