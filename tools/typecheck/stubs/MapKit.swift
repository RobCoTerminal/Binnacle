// MapKit stand-in (developer.apple.com/documentation/mapkit/...).
@_exported import CoreLocation

public struct MKCoordinateSpan: Sendable {
    public var latitudeDelta: CLLocationDegrees
    public var longitudeDelta: CLLocationDegrees
    public init() { latitudeDelta = 0; longitudeDelta = 0 }
    public init(latitudeDelta: CLLocationDegrees, longitudeDelta: CLLocationDegrees) { self.latitudeDelta = latitudeDelta; self.longitudeDelta = longitudeDelta }
}
// struct MKCoordinateRegion (BitwiseSendable)
public struct MKCoordinateRegion: Sendable {
    public var center: CLLocationCoordinate2D
    public var span: MKCoordinateSpan
    public init() { center = CLLocationCoordinate2D(); span = MKCoordinateSpan() }
    public init(center: CLLocationCoordinate2D, span: MKCoordinateSpan) { self.center = center; self.span = span }
    public init(center centerCoordinate: CLLocationCoordinate2D, latitudinalMeters: CLLocationDistance, longitudinalMeters: CLLocationDistance) { center = centerCoordinate; span = MKCoordinateSpan() }
}

public protocol MKAnnotation: NSObjectProtocol {
    var coordinate: CLLocationCoordinate2D { get }
}

// class MKPlacemark: CLPlacemark, MKAnnotation (deprecated iOS 26; warnings only)
@available(iOS, deprecated: 26.0)
open class MKPlacemark: CLPlacemark, MKAnnotation, @unchecked Sendable {
    public override init() { super.init() }
    // mkplacemark/init(coordinate:) iOS 10 (ObjC -initWithCoordinate:, a convenience init)
    public convenience init(coordinate: CLLocationCoordinate2D) { self.init() }
    open var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D() }
}

// class MKMapItem (not Sendable)
open class MKMapItem: NSObject {
    public override init() { super.init() }
    // mkmapitem/init(placemark:) iOS 6, deprecated iOS 26 ("Use init(location:address:)")
    @available(iOS, deprecated: 26.0)
    public init(placemark: MKPlacemark) { super.init() }
    open var name: String?
    @available(iOS, deprecated: 26.0)
    open var placemark: MKPlacemark { MKPlacemark() }
    // iOS 26 (docs JSON, read 15 December 2026): init(location: CLLocation, address: MKAddress?),
    // var location: CLLocation { get }, var address: MKAddress? { get }.
    public init(location: CLLocation, address: MKAddress?) { super.init() }
    open var location: CLLocation { CLLocation(latitude: 0, longitude: 0) }
    open var address: MKAddress? { nil }

    // --- Added for the harbour, H3 (backup: MapKit.swift.before-h3). ---
    // mapkit/mkmapitem/identifier (iOS 18): `var identifier: MKMapItem.Identifier? { get }`,
    // saved at scratchpad/h3/docs/mapkit_mkmapitem_identifier_swift_property.json.
    open var identifier: MKMapItem.Identifier? { nil }

    // mapkit/mkmapitem/identifier-swift.class (iOS 18): `class Identifier`, inherits
    // NSObject, conforms to RawRepresentable, Hashable, Codable, NSCopying (not
    // Sendable); `init?(identifierString: String)`. Saved at
    // scratchpad/h3/docs2/mapkit_mkmapitem_identifier-swift.class.json. Its
    // RawRepresentable conformance gives `rawValue: String` and `init?(rawValue:)`.
    open class Identifier: NSObject, RawRepresentable {
        public let rawValue: String
        public required init?(rawValue: String) { self.rawValue = rawValue; super.init() }
        public convenience init?(identifierString: String) { self.init(rawValue: identifierString) }
    }
}

// mapkit/mkmapitemrequest (iOS 16): `class MKMapItemRequest`, inherits NSObject (not
// Sendable); `init(mapItemIdentifier: MKMapItem.Identifier)` (iOS 18) and
// `var mapItem: MKMapItem { get async throws }`, saved at
// scratchpad/h3/docs/mapkit_mkmapitemrequest.json and
// scratchpad/h3/docs/mapkit_mkmapitemrequest_getmapitem_completionhandler__.json.
open class MKMapItemRequest: NSObject {
    public init(mapItemIdentifier: MKMapItem.Identifier) { super.init() }
    open var mapItem: MKMapItem { get async throws { MKMapItem() } }
    open func cancel() {}
}

// struct MKDirectionsTransportType: OptionSet, Sendable (mkdirectionstransporttype)
public struct MKDirectionsTransportType: OptionSet, @unchecked Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static var automobile: MKDirectionsTransportType { .init(rawValue: 1) }
    public static var walking: MKDirectionsTransportType { .init(rawValue: 2) }
    public static var transit: MKDirectionsTransportType { .init(rawValue: 4) }
    public static var any: MKDirectionsTransportType { .init(rawValue: 0x0FFFFFFF) }
}

// class MKDirections (iOS 7), not Sendable
open class MKDirections: NSObject {
    // class MKDirections.Request: NSCopying (ObjC MKDirectionsRequest)
    open class Request: NSObject {
        public override init() { super.init() }
        open var source: MKMapItem?
        open var destination: MKMapItem?
        open var transportType: MKDirectionsTransportType = .automobile
        open var requestsAlternateRoutes: Bool = false
        open var departureDate: Date?
        open var arrivalDate: Date?
    }
    // class MKDirections.ETAResponse (ObjC MKETAResponse); distance: iOS 9
    open class ETAResponse: NSObject {
        open var source: MKMapItem { MKMapItem() }
        open var destination: MKMapItem { MKMapItem() }
        open var expectedTravelTime: TimeInterval { 0 }
        open var distance: CLLocationDistance { 0 }
        open var expectedArrivalDate: Date { Date() }
        open var expectedDepartureDate: Date { Date() }
        open var transportType: MKDirectionsTransportType { .automobile }
    }
    public init(request: MKDirections.Request) { super.init() }
    open func calculateETA(completionHandler: @escaping @MainActor @Sendable (MKDirections.ETAResponse?, (any Error)?) -> Void) {}
    open func calculateETA() async throws -> MKDirections.ETAResponse { ETAResponse() }
    open func cancel() {}
    open var isCalculating: Bool { false }
}

// enum MKLocalSearchRegionPriority, iOS 18.0 (mklocalsearchregionpriority): cases `default` and
// `required` (topic "Setting region priority"), `init?(rawValue: Int)`. The raw values aren't
// documented; these are placeholders, and the app never reads them.
@available(iOS 18.0, *)
public enum MKLocalSearchRegionPriority: Int, @unchecked Sendable {
    case `default` = 0
    case required = 1
}

// class MKLocalSearch
open class MKLocalSearch: NSObject {
    // struct MKLocalSearch.ResultType: OptionSet, Sendable
    public struct ResultType: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static var address: MKLocalSearch.ResultType { .init(rawValue: 1) }
        public static var pointOfInterest: MKLocalSearch.ResultType { .init(rawValue: 2) }
        public static var physicalFeature: MKLocalSearch.ResultType { .init(rawValue: 4) }
    }
    // class MKLocalSearch.Request: NSCopying
    open class Request: NSObject {
        public override init() { super.init() }
        public convenience init(naturalLanguageQuery: String) { self.init() }
        open var naturalLanguageQuery: String?
        open var region: MKCoordinateRegion = MKCoordinateRegion()
        open var resultTypes: MKLocalSearch.ResultType = [.address, .pointOfInterest]
        // mklocalsearch/request/regionpriority: `var regionPriority: MKLocalSearchRegionPriority { get set }`, iOS 18.0
        @available(iOS 18.0, *)
        open var regionPriority: MKLocalSearchRegionPriority { get { .default } set {} }
    }
    // class MKLocalSearch.Response
    open class Response: NSObject {
        open var mapItems: [MKMapItem] { [] }
        open var boundingRegion: MKCoordinateRegion { MKCoordinateRegion() }
    }
    public init(request: MKLocalSearch.Request) { super.init() }
    open func start(completionHandler: @escaping @MainActor @Sendable (MKLocalSearch.Response?, (any Error)?) -> Void) {}
    open func start() async throws -> MKLocalSearch.Response { Response() }
    open func cancel() {}
    open var isSearching: Bool { false }
}

// struct MKError: Error, Sendable; MKError.Code
public struct MKError: Error, Hashable, Sendable {
    public enum Code: UInt, @unchecked Sendable {
        case unknown = 1, serverFailure = 2, loadingThrottled = 3, placemarkNotFound = 4, directionsNotFound = 5, decodingFailed = 6
    }
    public init(_ code: MKError.Code) { self.code = code }
    public let code: MKError.Code
    public static var unknown: MKError.Code { .unknown }
    public static var serverFailure: MKError.Code { .serverFailure }
    public static var loadingThrottled: MKError.Code { .loadingThrottled }
    public static var placemarkNotFound: MKError.Code { .placemarkNotFound }
    public static var directionsNotFound: MKError.Code { .directionsNotFound }
}

// class MKAddress (iOS 26): var shortAddress: String? { get }.
open class MKAddress: NSObject {
    open var shortAddress: String? { nil }
}
