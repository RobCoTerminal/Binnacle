import BinnacleCore
import CoreLocation
import Foundation

/// Where the widgets are, for the sky: one fix at kilometre accuracy, asked
/// for only when the person has let Binnacle's location reach its widgets
/// (Settings shows "While Using the App or Widgets"). Approximate location is
/// plenty for a sunset. The last fix is kept in the extension's own defaults,
/// rounded to 0.01° (about a kilometre), with its date and time zone, so a
/// widget that hasn't been seen for a while still has a sky; it's forgotten
/// as soon as widgets lose the permission. No position is ever shown.
@MainActor
final class WidgetFix: NSObject, CLLocationManagerDelegate {
    struct Fix: Sendable {
        var coordinate: Coordinate
        var date: Date
    }

    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<Coordinate?, Never>?
    private let defaults = UserDefaults.standard

    /// A kept fix older than this, or from another time zone (a journey),
    /// isn't used.
    static let keptFor: TimeInterval = 3 * 86_400

    /// A fresh fix if one comes within `timeout`, else the kept one, else nil.
    func fix(now: Date, timeout: TimeInterval = 8) async -> Fix? {
        guard manager.isAuthorizedForWidgetUpdates else {
            forget()
            return nil
        }
        if let fresh = await request(timeout: timeout) {
            let rounded = Coordinate(latitude: (fresh.latitude * 100).rounded() / 100,
                                     longitude: (fresh.longitude * 100).rounded() / 100)
            keep(rounded, at: now)
            return Fix(coordinate: rounded, date: now)
        }
        return kept(now: now)
    }

    var isAllowed: Bool { manager.isAuthorizedForWidgetUpdates }

    /// The kept fix alone, without asking for a new one: for the gallery's
    /// preview, which has to answer at once.
    func keptFix(now: Date) -> Fix? {
        isAllowed ? kept(now: now) : nil
    }

    private func request(timeout: TimeInterval) async -> Coordinate? {
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        return await withCheckedContinuation { continuation in
            waiting = continuation
            manager.requestLocation()
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(timeout))
                self?.finish(nil)
            }
        }
    }

    private func finish(_ coordinate: Coordinate?) {
        waiting?.resume(returning: coordinate)
        waiting = nil
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let c = locations.last.map { Coordinate(latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude) }
        Task { @MainActor in self.finish(c) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        Task { @MainActor in self.finish(nil) }
    }

    // MARK: The kept fix

    private enum Key {
        static let latitude = "widgetFix.latitude", longitude = "widgetFix.longitude"
        static let date = "widgetFix.date", zone = "widgetFix.timeZone"
    }

    private func keep(_ c: Coordinate, at date: Date) {
        defaults.set(c.latitude, forKey: Key.latitude)
        defaults.set(c.longitude, forKey: Key.longitude)
        defaults.set(date.timeIntervalSince1970, forKey: Key.date)
        defaults.set(TimeZone.current.identifier, forKey: Key.zone)
    }

    private func kept(now: Date) -> Fix? {
        guard defaults.object(forKey: Key.date) != nil,
              defaults.string(forKey: Key.zone) == TimeZone.current.identifier else { return nil }
        let date = Date(timeIntervalSince1970: defaults.double(forKey: Key.date))
        guard now.timeIntervalSince(date) < Self.keptFor else { return nil }
        return Fix(coordinate: Coordinate(latitude: defaults.double(forKey: Key.latitude),
                                          longitude: defaults.double(forKey: Key.longitude)), date: date)
    }

    private func forget() {
        for key in [Key.latitude, Key.longitude, Key.date, Key.zone] { defaults.removeObject(forKey: key) }
    }
}
