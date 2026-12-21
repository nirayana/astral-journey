import AstralEngine
import Foundation
import MapKit

/// A birthplace with the time zone rules that applied there.
struct Place: Equatable {
    var name: String
    var lat: Double
    var lon: Double
    /// The place's time zone, when known; gives the exact offset for any historical date, DST included.
    var timeZone: TimeZone?
    /// Fallback standard offset (offline city list).
    var standardOffset: Double?

    /// UTC offset in hours in force at a local civil time.
    func offset(year: Int, month: Int, day: Int, hour: Int, minute: Int) -> Double {
        guard let tz = timeZone else { return standardOffset ?? 0 }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let date = cal.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)) ?? Date()
        return Double(tz.secondsFromGMT(for: date)) / 3600
    }
}

/// City search: Apple Maps autocomplete, and the bundled gazetteer when there's no connection.
@Observable
final class PlaceSearch: NSObject, @preconcurrency MKLocalSearchCompleterDelegate {
    var query = "" {
        didSet {
            completer.queryFragment = query
            offline = query.count >= 2 ? Gazetteer.shared.search(query, limit: 6) : []
        }
    }
    private(set) var suggestions: [MKLocalSearchCompletion] = []
    private(set) var offline: [Gazetteer.Entry] = []
    private(set) var failed = false
    private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.resultTypes = [.address]
        completer.delegate = self
        Task.detached(priority: .utility) { _ = Gazetteer.shared }
    }

    // MapKit calls the delegate on the main thread.
    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        suggestions = Array(completer.results.prefix(6))
        failed = false
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        failed = true
    }

    func resolve(_ completion: MKLocalSearchCompletion) async -> Place? {
        guard let response = try? await MKLocalSearch(request: MKLocalSearch.Request(completion: completion)).start(),
              let item = response.mapItems.first else { return nil }
        let coordinate: CLLocationCoordinate2D
        if #available(iOS 26, *) {
            coordinate = item.location.coordinate
        } else {
            coordinate = item.placemark.coordinate
        }
        let name = [completion.title, completion.subtitle].filter { !$0.isEmpty }.joined(separator: ", ")
        return Place(name: name, lat: coordinate.latitude, lon: coordinate.longitude, timeZone: item.timeZone)
    }

    static func place(from entry: Gazetteer.Entry) -> Place {
        Place(name: entry.label, lat: entry.lat, lon: entry.lon, timeZone: TimeZone(identifier: entry.tz))
    }
}

/// Every place of 15,000 or more people, with its time zone, from GeoNames (CC BY 4.0).
/// Regenerate with ios/scripts/make_places.py.
nonisolated final class Gazetteer: Sendable {
    struct Entry: Sendable, Identifiable {
        let name: String
        let region: String
        let country: String
        let lat: Double
        let lon: Double
        let tz: String
        fileprivate let keys: [String]
        var id: String { "\(name)|\(region)|\(country)|\(lat)" }
        var detail: String { region.isEmpty || region == name ? country : "\(region), \(country)" }
        var label: String { "\(name), \(detail)" }
    }

    static let shared = Gazetteer()
    /// Most populous first, so the first matches are the likeliest.
    private let entries: [Entry]

    private init() {
        guard let url = Bundle.main.url(forResource: "places", withExtension: "tsv"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { entries = []; return }
        entries = text.split(separator: "\n").compactMap { line in
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard f.count == 7, let lat = Double(f[4]), let lon = Double(f[5]) else { return nil }
            let keys = [f[0], f[1]].filter { !$0.isEmpty }.map(Gazetteer.fold)
            return Entry(name: f[0], region: f[2], country: f[3], lat: lat, lon: lon, tz: f[6], keys: keys)
        }
    }

    /// "Pune" or "Springfield, Illinois": a name prefix, optionally narrowed by region or country.
    func search(_ query: String, limit: Int) -> [Entry] {
        let parts = query.split(separator: ",", maxSplits: 1).map { Gazetteer.fold($0.trimmingCharacters(in: .whitespaces)) }
        guard let name = parts.first, !name.isEmpty else { return [] }
        let within = parts.count > 1 ? parts[1] : ""
        var found: [Entry] = []
        for e in entries where e.keys.contains(where: { $0.hasPrefix(name) }) {
            if !within.isEmpty && !Gazetteer.fold(e.region).hasPrefix(within) && !Gazetteer.fold(e.country).hasPrefix(within) { continue }
            found.append(e)
            if found.count == limit { break }
        }
        return found
    }

    /// The nearest listed place, to name a location without a network lookup.
    func nearest(lat: Double, lon: Double) -> Entry? {
        let k = cos(lat * .pi / 180)
        return entries.min { a, b in
            let da = (a.lat - lat) * (a.lat - lat) + (k * (a.lon - lon)) * (k * (a.lon - lon))
            let db = (b.lat - lat) * (b.lat - lat) + (k * (b.lon - lon)) * (k * (b.lon - lon))
            return da < db
        }
    }

    /// The most populous listed place in a time zone.
    func largest(in zone: String) -> Entry? { entries.first { $0.tz == zone } }

    static func fold(_ s: String) -> String { s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) }
}
