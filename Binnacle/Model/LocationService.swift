import CoreLocation
import BinnacleCore
import WidgetKit

/// Wraps CLLocationManager. Uses the system's fused true heading, not the raw
/// magnetometer, and falls back to GPS course on devices without a compass.
@MainActor
final class LocationService: NSObject, CLLocationManagerDelegate {
    private(set) var authorization: CLAuthorizationStatus
    /// The last location permission the widgets were told of.
    private static let widgetsToldKey = "widgets.toldAuthorization"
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
    /// The same while the riding light's stand view shows: the phone lies on
    /// a table, and indoors a fix wanders tens of metres, so a smaller filter
    /// would wake the app (and swing the needle at a pub a few metres off)
    /// for noise. A default, to measure on a phone.
    private static let standFilter: CLLocationDistance = 30
    /// The filter once a fresh fix has come: the usual one, or the stand view's.
    private var settledFilter = LocationService.distanceFilter
    /// The stand view turned heading updates off (Core Motion has true north).
    private var headingPaused = false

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

    /// The purpose key under `NSLocationTemporaryUsageDescriptionDictionary`
    /// in `Support/Info.plist`, whose words say why.
    static let precisePurpose = "Bearings"

    /// Asks for Precise Location while the app is in use, with Precise
    /// Location off for it. `shown` hears whether iOS showed the prompt, not
    /// what was chosen: the choice comes as a change of authorization. iOS
    /// shows nothing (and `shown` hears false) with Precise Location already
    /// on, or with the app in the background (Apple's documentation for
    /// `requestTemporaryFullAccuracyAuthorization(withPurposeKey:completion:)`).
    func requestPrecise(shown: @escaping @MainActor @Sendable (Bool) -> Void) {
        manager.requestTemporaryFullAccuracyAuthorization(withPurposeKey: Self.precisePurpose) { error in
            // Called where the delegate's methods are: the main run loop.
            MainActor.assumeIsolated { shown(error == nil) }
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
        if hasCompass, !headingPaused { manager.startUpdatingHeading() }
    }

    /// The riding light's stand view, on or off: a wider distance filter, and
    /// no heading updates when `keepHeading` is false (Core Motion's true
    /// north turns the card). Accuracy stays as it is, so a fix still renews
    /// an anchor (`ServiceRules.arrivalAccuracy`).
    func setStand(_ on: Bool, keepHeading: Bool) {
        settledFilter = on ? Self.standFilter : Self.distanceFilter
        // Waiting for a fresh fix keeps every fix until it comes.
        if manager.distanceFilter != kCLDistanceFilterNone { manager.distanceFilter = settledFilter }
        let pause = on && !keepHeading
        guard pause != headingPaused else { return }
        headingPaused = pause
        if pause {
            manager.stopUpdatingHeading()
        } else if wantsUpdates, isAuthorized, hasCompass {
            manager.startUpdatingHeading()
        }
    }

    /// Every fix until a fresh one comes, then the settled filter again: for
    /// the stand view's anchor renewal.
    func askForFreshFix() {
        guard wantsUpdates, isAuthorized else { return }
        manager.distanceFilter = kCLDistanceFilterNone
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
            // The Almanac reads the sky from the widgets' own fix, which
            // follows this permission: let it know at once when it differs
            // from the last one it was told of, even if it changed in
            // Settings while the app wasn't running.
            let told = UserDefaults.standard.object(forKey: Self.widgetsToldKey) as? Int32
            if told != status.rawValue {
                UserDefaults.standard.set(status.rawValue, forKey: Self.widgetsToldKey)
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        MainActor.assumeIsolated {
            self.location = latest
            if ServiceRules.isFresh(fixTakenAt: latest.timestamp, now: Date()),
               self.manager.distanceFilter != self.settledFilter {
                self.manager.distanceFilter = self.settledFilter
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
