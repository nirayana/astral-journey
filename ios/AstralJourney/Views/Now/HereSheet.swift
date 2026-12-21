import SwiftUI
import UIKit

/// Where today's timings are for: follow the device, or pin a place.
struct HereSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var search = PlaceSearch()
    @State private var resolving = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    currentLocation
                    HStack {
                        Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted)
                        TextField("City or town", text: $search.query).autocorrectionDisabled()
                        if resolving { ProgressView() }
                    }
                    .padding(14)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
                    if !search.query.isEmpty { results }
                }
                .padding(20)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Where you are")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private var currentLocation: some View {
        Button {
            if model.locationDenied, let url = URL(string: UIApplication.openSettingsURLString) {
                openURL(url)
            } else {
                Task { await model.setTodayPlace(nil); dismiss() }
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "location.fill").foregroundStyle(Theme.matcha)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Current location").foregroundStyle(Theme.ink)
                    if model.locationDenied {
                        Text("Location is off for Astral Journey").font(.caption).foregroundStyle(Theme.muted)
                    } else if model.followsDevice, let here = model.here {
                        Text(here.name).font(.caption).foregroundStyle(Theme.muted)
                    }
                }
                Spacer()
                if model.followsDevice && !model.locationDenied {
                    Image(systemName: "checkmark").foregroundStyle(Theme.matcha)
                }
            }
            .padding(14)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }

    private var results: some View {
        VStack(spacing: 0) {
            ForEach(search.suggestions, id: \.self) { s in
                row(s.title, s.subtitle) {
                    Task {
                        resolving = true
                        let place = await search.resolve(s)
                        resolving = false
                        if let place { await pin(SavedPlace(place)) }
                    }
                }
            }
            if search.suggestions.isEmpty || search.failed {
                ForEach(search.offline) { c in
                    row(c.name, c.detail) { Task { await pin(SavedPlace(c)) } }
                }
            }
        }
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
    }

    private func pin(_ place: SavedPlace) async {
        await model.setTodayPlace(place)
        dismiss()
    }

    private func row(_ title: String, _ subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(Theme.ink)
                Text(subtitle).font(.caption).foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14).padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
