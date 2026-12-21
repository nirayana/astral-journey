import SwiftUI

/// The opt-in sunrise note: one notification at each day's sunrise with the day and its reason.
/// A Form `Section`; the lead drops it into Settings next to "Notifications".
struct SunriseSettingsSection: View {
    @Environment(AppModel.self) private var model
    @AppStorage(Notifications.sunriseKey) private var on = false

    var body: some View {
        Section {
            Toggle("Sunrise note", isOn: Binding(
                get: { on },
                set: { value in
                    on = value
                    Task {
                        if value { _ = await Notifications.shared.requestAuthorization() }
                        await Notifications.shared.syncSunrise(chart: model.activeKundli, place: model.here,
                                                               person: model.active?.name ?? "")
                    }
                }))
        } footer: {
            Text("At each sunrise where you are: the day's level and its Tara. Scheduled on this phone for the next seven days.")
        }
    }
}
