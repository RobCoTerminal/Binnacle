import CoreLocation
import BinnacleCore

/// Wraps CLLocationManager. Uses the system's fused true heading, not the raw
/// magnetometer, and falls back to GPS course on devices without a compass.
@MainActor
final class LocationService: NSObject, CLLocationManagerDelegate {
    private(set) var authorization: CLAuthorizationStatus
    private(set) var location: CLLocation?
    private(set) var heading: Double?
    private(set) var headingAccuracy: Double?
    /// True north minus magnetic north here, in degrees (east positive), from
    /// the last heading that had both. Turns a magnetic heading into a true one.
    private(set) var declination: Double?

    var onLocation: (@MainActor () -> Void)?
    var onHeading: (@MainActor () -> Void)?
    var onAuthorization: (@MainActor () -> Void)?

    private let manager: CLLocationManager
    private var wantsUpdates = false
    /// Metres moved between fixes, once a fresh one has come.
    private static let distanceFilter: CLLocationDistance = 4

    override init() {
        let manager = CLLocationManager()
        self.manager = manager
        self.authorization = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = Self.distanceFilter
        manager.activityType = .fitness
        manager.headingFilter = 1
        manager.pausesLocationUpdatesAutomatically = true
    }

    var isAuthorized: Bool {
        authorization == .authorizedWhenInUse || authorization == .authorizedAlways
    }

    var hasCompass: Bool { CLLocationManager.headingAvailable() }

    /// Precise Location is off for the app: its fixes are approximate, to a
    /// kilometre or more, and come at most a few times an hour.
    var reducedAccuracy: Bool { manager.accuracyAuthorization == .reducedAccuracy }

    func requestAuthorization() {
        if authorization == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
    }

    func start() {
        wantsUpdates = true
        guard isAuthorized else { return }
        // Every fix until a fresh one comes: the first is often a cached one,
        // which the model ignores, and standing within 4 m of it would bring
        // no other.
        manager.distanceFilter = kCLDistanceFilterNone
        manager.startUpdatingLocation()
        if hasCompass { manager.startUpdatingHeading() }
    }

    func stop() {
        wantsUpdates = false
        manager.stopUpdatingLocation()
        manager.stopUpdatingHeading()
    }

    // MARK: CLLocationManagerDelegate (delivered on the main run loop)

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        MainActor.assumeIsolated {
            self.authorization = status
            if self.wantsUpdates { self.start() }
            self.onAuthorization?()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        MainActor.assumeIsolated {
            self.location = latest
            if ServiceRules.isFresh(fixTakenAt: latest.timestamp, now: Date()),
               self.manager.distanceFilter != Self.distanceFilter {
                self.manager.distanceFilter = Self.distanceFilter
            }
            if !self.hasCompass, latest.course >= 0, latest.speed > 0.8 {
                self.heading = latest.course
                self.headingAccuracy = latest.courseAccuracy
                self.onHeading?()
            }
            self.onLocation?()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let accuracy = newHeading.headingAccuracy
        guard accuracy >= 0 else { return }
        let trueHeading = newHeading.trueHeading
        let magneticHeading = newHeading.magneticHeading
        let value = trueHeading >= 0 ? trueHeading : magneticHeading
        MainActor.assumeIsolated {
            if trueHeading >= 0, magneticHeading >= 0 {
                self.declination = Geo.signedDelta(from: magneticHeading, to: trueHeading)
            }
            self.heading = value
            self.headingAccuracy = accuracy
            self.onHeading?()
        }
    }

    /// The app shows its own hint ("swing the compass") instead of the system overlay.
    nonisolated func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool {
        false
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Transient "location unknown" errors resolve themselves; a refusal
        // arrives through the authorization callback instead.
    }
}
