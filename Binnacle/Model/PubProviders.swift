import Foundation
import MapKit
import BinnacleCore

protocol PubProvider: Sendable {
    func pubs(near center: Coordinate, radius: Double) async throws -> [Pub]
}

enum PubSourceError: LocalizedError {
    case badRequest
    case keyRejected
    case server(Int)

    var errorDescription: String? {
        switch self {
        case .badRequest: "The charts didn't understand the request."
        case .keyRejected: "Google turned the key away. Check it in Settings."
        case .server: "The charts are out of reach. Trying again shortly."
        }
    }
}

enum PubSource {
    static func provider(demo: Bool) -> any PubProvider {
        if demo { return DemoPubProvider() }
        if let key = googleKey { return GooglePlacesProvider(apiKey: key) }
        return AppleMapsProvider()
    }

    /// Whether the search goes to Google Places: it's chosen in Settings and
    /// a key is stored. Chosen without a key, the search falls back to Apple
    /// Maps, and so do its routes. Reads the Keychain, so callers that ask
    /// often keep the answer.
    static var usesGoogle: Bool { googleKey != nil }

    private static var googleKey: String? {
        guard Preferences.placesSource == .googlePlaces,
              let key = Keychain.string(for: Keychain.placesKey), !key.isEmpty else { return nil }
        return key
    }

    static func describe(_ error: Error) -> String {
        if let error = error as? PubSourceError, let text = error.errorDescription { return text }
        if let error = error as? URLError, error.code == .notConnectedToInternet { return "No signal. The compass will try again." }
        return "The charts are out of reach. Trying again shortly."
    }
}

/// Apple Maps: no key, no cost. It can't see ratings or opening hours.
struct AppleMapsProvider: PubProvider {
    func pubs(near center: Coordinate, radius: Double) async throws -> [Pub] {
        let region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: center.latitude, longitude: center.longitude),
            latitudinalMeters: radius * 2,
            longitudinalMeters: radius * 2
        )
        var found: [Pub] = []
        var lastError: Error?
        for query in ["pub", "bar"] {
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = query
            request.region = region
            request.resultTypes = .pointOfInterest
            do {
                let response = try await MKLocalSearch(request: request).start()
                found += response.mapItems.compactMap(Self.pub(from:))
            } catch let error as MKError where error.code == .placemarkNotFound {
                continue
            } catch {
                lastError = error
            }
            if found.count >= 10 { break }
        }
        if found.isEmpty, let lastError { throw lastError }
        return found
    }

    static func pub(from item: MKMapItem) -> Pub? {
        guard let name = item.name, !name.isEmpty else { return nil }
        let c = item.placemark.coordinate
        guard CLLocationCoordinate2DIsValid(c) else { return nil }
        let street = [item.placemark.subThoroughfare, item.placemark.thoroughfare].compactMap { $0 }.joined(separator: " ")
        return Pub(
            id: "apple:" + name.lowercased() + "@" + String(format: "%.4f,%.4f", c.latitude, c.longitude),
            name: name,
            coordinate: Coordinate(latitude: c.latitude, longitude: c.longitude),
            address: street.isEmpty ? item.placemark.locality : street,
            source: .appleMaps
        )
    }
}

/// Google Places (New): ratings and live opening hours. Needs your own key,
/// restricted to this app's bundle identifier.
struct GooglePlacesProvider: PubProvider {
    let apiKey: String

    func pubs(near center: Coordinate, radius: Double) async throws -> [Pub] {
        do {
            return try await search(center: center, radius: radius, types: GooglePlaces.preferredTypes)
        } catch PubSourceError.badRequest {
            // Older keys or regions may not know the "pub" type; bars cover it.
            return try await search(center: center, radius: radius, types: GooglePlaces.fallbackTypes)
        }
    }

    private func search(center: Coordinate, radius: Double, types: [String]) async throws -> [Pub] {
        var request = URLRequest(url: GooglePlaces.endpoint, timeoutInterval: 12)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "X-Goog-Api-Key")
        request.setValue(GooglePlaces.fieldMask, forHTTPHeaderField: "X-Goog-FieldMask")
        if let bundleID = Bundle.main.bundleIdentifier {
            request.setValue(bundleID, forHTTPHeaderField: "X-Ios-Bundle-Identifier")
        }
        request.httpBody = try GooglePlaces.requestBody(center: center, radius: radius, types: types)

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        switch status {
        case 200: return try GooglePlaces.decodePubs(from: data)
        case 400: throw PubSourceError.badRequest
        case 401, 403: throw PubSourceError.keyRejected
        default: throw PubSourceError.server(status)
        }
    }
}

/// Fixed pubs around the Shore at Leith, for previews, screenshots and App Review.
struct DemoPubProvider: PubProvider {
    func pubs(near center: Coordinate, radius: Double) async throws -> [Pub] {
        try await Task.sleep(for: .milliseconds(400))
        return Demo.pubs(now: Date())
    }
}

/// Country and region for a logged pub, in English so the pins can read them.
enum PlaceLookup {
    struct Details {
        var countryCode: String?
        var region: String?
        var locality: String?
    }

    static func details(for coordinate: Coordinate, demo: Bool) async -> Details {
        if demo { return Details(countryCode: "GB", region: "Scotland", locality: "Leith") }
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        do {
            let marks = try await CLGeocoder().reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "en_GB"))
            guard let mark = marks.first else { return Details() }
            return Details(countryCode: mark.isoCountryCode, region: mark.administrativeArea, locality: mark.locality ?? mark.subAdministrativeArea)
        } catch {
            return Details()
        }
    }
}
