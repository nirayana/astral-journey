import Foundation

// The engine's built-in city list (Resources/cities.json, exported from backend/engine/cities.py).

public struct City: Codable, Sendable, Hashable, Identifiable {
    public var name: String
    public var state: String
    public var country: String
    public var lat: Double
    public var lon: Double
    /// Standard UTC offset in hours (no daylight saving).
    public var tz: Double
    public var id: String { "\(name)|\(state)|\(country)" }
    public var label: String { "\(name), \(state), \(country)" }
}

public enum Cities {
    public static let all: [City] = {
        guard let url = Bundle.module.url(forResource: "cities", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([City].self, from: data)) ?? []
    }()

    /// Case-insensitive substring search over name, state and country (backend/engine/cities.py).
    public static func search(_ query: String, limit: Int = 15) -> [City] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        if q.isEmpty { return Array(all.prefix(limit)) }
        return Array(all.lazy.filter {
            $0.name.lowercased().contains(q) || $0.state.lowercased().contains(q) || $0.country.lowercased().contains(q)
        }.prefix(limit))
    }
}
