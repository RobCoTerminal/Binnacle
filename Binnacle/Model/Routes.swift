import Foundation
import MapKit
import BinnacleCore

/// A route's length and time, as Apple Maps gives them.
struct RouteResult: Sendable {
    let metres: Double
    let seconds: Double
}

enum RouteError: Error, Sendable {
    case throttled
    case notFound
    case unavailable
}

/// Apple Maps' travel times, for choosing a pub and saying how long it takes.
/// It never gives directions: only the length and time of the route.
/// Nonisolated and Sendable, like AppleMapsProvider: MapKit's objects stay
/// inside one async call and only Sendable values come out.
struct AppleRouteProvider: Sendable {
    func eta(from origin: Coordinate, to destination: Coordinate, mode: PassageMode) async throws -> RouteResult {
        let request = MKDirections.Request()
        request.source = MKMapItem(location: CLLocation(latitude: origin.latitude, longitude: origin.longitude), address: nil)
        request.destination = MKMapItem(location: CLLocation(latitude: destination.latitude, longitude: destination.longitude), address: nil)
        request.transportType = mode == .foot ? .walking : .automobile
        request.departureDate = Date()
        request.requestsAlternateRoutes = false
        do {
            let eta = try await MKDirections(request: request).calculateETA()
            return RouteResult(metres: eta.distance, seconds: eta.expectedTravelTime)
        } catch let error as MKError where error.code == .loadingThrottled {
            throw RouteError.throttled
        } catch let error as MKError where error.code == .directionsNotFound {
            throw RouteError.notFound
        } catch {
            throw RouteError.unavailable
        }
    }
}
