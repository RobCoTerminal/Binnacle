// CoreLocation stand-in (developer.apple.com/documentation/corelocation/...).
@_exported import FoundationGaps

public typealias CLLocationDegrees = Double
public typealias CLLocationDirection = Double
public typealias CLLocationDirectionAccuracy = Double
public typealias CLLocationAccuracy = Double
public typealias CLLocationSpeed = Double
public typealias CLLocationDistance = Double

public let kCLLocationAccuracyBest: CLLocationAccuracy = -1
// https://developer.apple.com/documentation/corelocation/kcllocationaccuracykilometer
public let kCLLocationAccuracyKilometer: CLLocationAccuracy = 1000
public let kCLDistanceFilterNone: CLLocationDistance = -1

// struct CLLocationCoordinate2D: Sendable
public struct CLLocationCoordinate2D: Sendable {
    public var latitude: CLLocationDegrees
    public var longitude: CLLocationDegrees
    public init() { latitude = 0; longitude = 0 }
    public init(latitude: CLLocationDegrees, longitude: CLLocationDegrees) { self.latitude = latitude; self.longitude = longitude }
}
public func CLLocationCoordinate2DIsValid(_ coord: CLLocationCoordinate2D) -> Bool { true }

// enum CLAuthorizationStatus: Int32 (imported NS_ENUM: non-frozen), Sendable
public enum CLAuthorizationStatus: Int32, @unchecked Sendable {
    case notDetermined = 0, restricted = 1, denied = 2, authorizedAlways = 3, authorizedWhenInUse = 4
}
// enum CLActivityType: Int, Sendable
public enum CLActivityType: Int, @unchecked Sendable {
    case other = 1, automotiveNavigation = 2, fitness = 3, otherNavigation = 4, airborne = 5
}

// class CLLocation: Sendable
open class CLLocation: NSObject, @unchecked Sendable {
    public init(latitude: CLLocationDegrees, longitude: CLLocationDegrees) { super.init() }
    open var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D() }
    open var altitude: CLLocationDistance { 0 }
    open var horizontalAccuracy: CLLocationAccuracy { 0 }
    open var verticalAccuracy: CLLocationAccuracy { 0 }
    open var course: CLLocationDirection { 0 }
    open var courseAccuracy: CLLocationDirectionAccuracy { 0 }
    open var speed: CLLocationSpeed { 0 }
    open var speedAccuracy: CLLocationSpeed { 0 }
    open var timestamp: Date { Date() }
    open func distance(from location: CLLocation) -> CLLocationDistance { 0 }
}

// class CLHeading (not Sendable)
open class CLHeading: NSObject {
    open var magneticHeading: CLLocationDirection { 0 }
    open var trueHeading: CLLocationDirection { 0 }
    open var headingAccuracy: CLLocationDirection { 0 }
    open var timestamp: Date { Date() }
}

// class CLPlacemark: Sendable (deprecated in later SDKs; warnings only)
open class CLPlacemark: NSObject, @unchecked Sendable {
    open var location: CLLocation? { nil }
    open var name: String? { nil }
    open var isoCountryCode: String? { nil }
    open var country: String? { nil }
    open var administrativeArea: String? { nil }
    open var subAdministrativeArea: String? { nil }
    open var locality: String? { nil }
    open var subLocality: String? { nil }
    open var thoroughfare: String? { nil }
    open var subThoroughfare: String? { nil }
    open var postalCode: String? { nil }
}

// class CLGeocoder (not Sendable; deprecated in iOS 26)
@available(iOS, deprecated: 26.0, message: "Use MapKit")
open class CLGeocoder: NSObject {
    public override init() { super.init() }
    open func reverseGeocodeLocation(_ location: CLLocation, preferredLocale locale: Locale?, completionHandler: @escaping @Sendable ([CLPlacemark]?, (any Error)?) -> Void) {}
    open func reverseGeocodeLocation(_ location: CLLocation, preferredLocale locale: Locale?) async throws -> [CLPlacemark] { [] }
    open func reverseGeocodeLocation(_ location: CLLocation) async throws -> [CLPlacemark] { [] }
}

// protocol CLLocationManagerDelegate: NSObjectProtocol. Every requirement is
// `optional` in the SDK; here each has an empty default instead.
public protocol CLLocationManagerDelegate: NSObjectProtocol {
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager)
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation])
    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading)
    func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool
    func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error)
}
extension CLLocationManagerDelegate {
    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {}
    public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {}
    public func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {}
    public func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool { false }
    public func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {}
}

// https://developer.apple.com/documentation/corelocation/claccuracyauthorization
// enum CLAccuracyAuthorization, Int raw value, cases fullAccuracy and reducedAccuracy.
public enum CLAccuracyAuthorization: Int, Sendable, Hashable {
    case fullAccuracy = 0
    case reducedAccuracy = 1
}

// class CLLocationManager (not Sendable)
open class CLLocationManager: NSObject {
    public override init() { super.init() }
    open class func headingAvailable() -> Bool { true }
    open class func locationServicesEnabled() -> Bool { true }
    weak open var delegate: (any CLLocationManagerDelegate)?
    open var authorizationStatus: CLAuthorizationStatus { .notDetermined }
    // https://developer.apple.com/documentation/corelocation/cllocationmanager/accuracyauthorization
    // var accuracyAuthorization: CLAccuracyAuthorization { get } (iOS 14.0+)
    open var accuracyAuthorization: CLAccuracyAuthorization { .fullAccuracy }
    open var desiredAccuracy: CLLocationAccuracy = kCLLocationAccuracyBest
    open var distanceFilter: CLLocationDistance = kCLDistanceFilterNone
    open var activityType: CLActivityType = .other
    open var headingFilter: CLLocationDegrees = 1
    open var pausesLocationUpdatesAutomatically: Bool = true
    open var location: CLLocation? { nil }
    open var heading: CLHeading? { nil }
    open func requestWhenInUseAuthorization() {}
    // iOS 14.0+: func requestTemporaryFullAccuracyAuthorization(withPurposeKey:completion:)
    open func requestTemporaryFullAccuracyAuthorization(withPurposeKey purposeKey: String, completion: (@Sendable ((any Error)?) -> Void)? = nil) {}
    open func requestAlwaysAuthorization() {}
    // https://developer.apple.com/documentation/corelocation/cllocationmanager/requestlocation()
    open func requestLocation() {}
    // https://developer.apple.com/documentation/corelocation/cllocationmanager/isauthorizedforwidgetupdates
    // var isAuthorizedForWidgetUpdates: Bool { get } (iOS 14.0+)
    open var isAuthorizedForWidgetUpdates: Bool { false }
    open func startUpdatingLocation() {}
    open func stopUpdatingLocation() {}
    open func startUpdatingHeading() {}
    open func stopUpdatingHeading() {}
}
