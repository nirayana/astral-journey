import AstralEngine
import Foundation
import Observation

/// The app's idea of now. Always the real clock in release builds. A debug build launched with
/// `-AJNow 2026-10-07T09:41:00+09:00` starts its clock at that moment instead, and time runs on
/// from there, so every screen agrees on one moment (App Store screenshots, design review).
/// Notifications and Health sync stay on the real clock.
nonisolated enum AppClock {
    static let offset: TimeInterval = {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-AJNow"), i + 1 < args.count,
           let start = ISO8601DateFormatter().date(from: args[i + 1]) {
            return start.timeIntervalSinceNow
        }
        #endif
        return 0
    }()

    static var now: Date { Date().addingTimeInterval(offset) }
    /// A system date, such as a TimelineView's, moved onto the app's clock.
    static func shifted(_ date: Date) -> Date { date.addingTimeInterval(offset) }
    static var utcNow: NaiveDateTime { .utcNow(now) }
    static var localNow: NaiveDateTime { .localNow(now) }
}

/// One clock for Today's two panes. Only the time-sensitive leaves observe its ticks.
@MainActor @Observable
final class TodayClock {
    private(set) var milliseconds = Int(AppClock.now.timeIntervalSince1970 * 1000)

    func run() async {
        milliseconds = Int(AppClock.now.timeIntervalSince1970 * 1000)
        while !Task.isCancelled {
            guard (try? await Task.sleep(for: .seconds(30))) != nil else { return }
            milliseconds = Int(AppClock.now.timeIntervalSince1970 * 1000)
        }
    }

    func currentHora(in today: DayWindows) -> Hora? {
        today.horas.first { $0.start <= milliseconds && milliseconds < $0.end } ?? today.horas.first
    }
}
