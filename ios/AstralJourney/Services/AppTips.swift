import SwiftUI
import TipKit

/// The five in-context tips (docs/IPHONE_UX.md). Each waits beside its action and retires once the
/// action is used or the tip is closed. TipKit shows at most one a day, and never during the
/// debug screenshot runs.
enum AppTips {
    static func configure() {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-AJTips") {
            try? Tips.resetDatastore()
            Tips.showAllTipsForTesting()
        } else if args.contains("-AJNow") || args.contains("-AJScreen") {
            Tips.hideAllTipsForTesting()
        }
        #endif
        try? Tips.configure([.displayFrequency(.daily)])
    }
}

struct PlanetTip: Tip {
    var title: Text { Text("Planet details") }
    var message: Text? { Text("Tap a planet to see its position and aspects.") }
    var image: Image? { Image(systemName: "hand.tap") }
}

struct TimeRangeTip: Tip {
    var title: Text { Text("What depends on the time") }
    var message: Text? { Text("Adjust the time range to see which chart details change.") }
    var image: Image? { Image(systemName: "clock.arrow.2.circlepath") }
}

/// Offered from the second time the app is opened, until an hour has been tapped.
struct HoraTip: Tip {
    static let appOpened = Event(id: "appOpened")
    var title: Text { Text("The planet of each hour") }
    var message: Text? { Text("Each symbol is the planet ruling one of the day's 24 hours. Tap one to see its planet, times and what it is traditionally good for.") }
    var image: Image? { Image(systemName: "clock") }
    var rules: [Rule] { #Rule(Self.appOpened) { $0.donations.count >= 2 } }
}

struct DateTip: Tip {
    var title: Text { Text("Why a day is marked") }
    var message: Text? { Text("Tap a date to see why it's marked.") }
    var image: Image? { Image(systemName: "calendar") }
}

struct SharePreviewTip: Tip {
    var title: Text { Text("See what leaves") }
    var message: Text? { Text("Preview your chart before sharing it with another app.") }
    var image: Image? { Image(systemName: "eye") }
}
