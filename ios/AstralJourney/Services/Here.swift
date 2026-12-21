import AstralEngine
import CoreLocation
import Foundation

/// A place today's timings are for, with its time zone so the offset is right on any day.
nonisolated struct SavedPlace: Codable, Hashable {
    var name: String
    var lat: Double
    var lon: Double
    /// IANA identifier, such as "America/Los_Angeles".
    var timeZone: String

    var zone: TimeZone { TimeZone(identifier: timeZone) ?? .current }

    /// The engine's view of this place, with the UTC offset in force now.
    var here: Here { Here(lat: lat, lon: lon, tzOffset: Double(zone.secondsFromGMT(for: AppClock.now)) / 3600) }

    /// A dated sky reading uses this place's offset on that date, including daylight saving.
    func here(on day: String) -> Here {
        guard let date = NaiveDateTime.fromISODate(day) else { return here }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let c = date.components
        let noon = calendar.date(from: DateComponents(year: c.year, month: c.month, day: c.day, hour: 12)) ?? AppClock.now
        return Here(lat: lat, lon: lon, tzOffset: Double(zone.secondsFromGMT(for: noon)) / 3600)
    }

    /// Kilometres to another place, near enough for deciding whether sunrise has moved.
    func distance(to other: SavedPlace) -> Double {
        CLLocation(latitude: lat, longitude: lon).distance(from: CLLocation(latitude: other.lat, longitude: other.lon)) / 1000
    }

    init(name: String, lat: Double, lon: Double, timeZone: String) {
        self.name = name
        self.lat = lat
        self.lon = lon
        self.timeZone = timeZone
    }

    init(_ place: Place) {
        self.init(name: place.name.components(separatedBy: ",").first ?? place.name, lat: place.lat, lon: place.lon,
                  timeZone: (place.timeZone ?? .current).identifier)
    }

    init(_ entry: Gazetteer.Entry) {
        self.init(name: entry.name, lat: entry.lat, lon: entry.lon, timeZone: entry.tz)
    }
}

/// One location reading at a time, approximate, asking permission only when told to.
/// The reading never leaves the device: it is matched to the bundled gazetteer for a name.
final class Locator: NSObject, @preconcurrency CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var pending: CheckedContinuation<CLLocation?, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyReduced
    }

    var status: CLAuthorizationStatus { manager.authorizationStatus }
    var isDenied: Bool { status == .denied || status == .restricted }

    func locate(ask: Bool) async -> CLLocation? {
        guard pending == nil, !isDenied, ask || status != .notDetermined else { return nil }
        return await withCheckedContinuation { continuation in
            pending = continuation
            if status == .notDetermined {
                manager.requestWhenInUseAuthorization()
            } else {
                manager.requestLocation()
            }
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard pending != nil else { return }
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways: manager.requestLocation()
        case .denied, .restricted: finish(nil)
        default: break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        finish(locations.last)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finish(nil)
    }

    private func finish(_ location: CLLocation?) {
        pending?.resume(returning: location)
        pending = nil
    }
}
