import SwiftUI
import TipKit

@main
struct AstralJourneyApp: App {
    @State private var model = AppModel.shared
    @Environment(\.scenePhase) private var scenePhase

    init() { AppTips.configure() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .tint(Theme.matcha)
                .task { await model.start() }
                .onChange(of: scenePhase) { _, phase in
                    guard phase == .active else { return }
                    Task { await HoraTip.appOpened.donate() }
                    model.reload()
                    Task { await model.start() }
                }
        }
    }
}
