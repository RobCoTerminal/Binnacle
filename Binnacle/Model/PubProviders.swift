import Foundation
import MapKit
import BinnacleCore

/// What one sounding found.
struct Sounding: Sendable {
    var pubs: [Pub]
    /// How many each query returned, before anything was dropped: the survey
    /// judges a full answer by these.
    var counts: [Int]
    /// Requests made.
    var requests: Int
    /// Google turned the "pub" type away and "bar" answered: the survey asks
    /// for bars from the start from then on (`GooglePlacesProvider.barsOnly`).
    var typesRejected = false
    /// Every query was asked. Apple's skips "bar" when "pub" found 10 or
    /// more, and then can't say a carried bar in its square has gone.
    var askedEverything = true
}

/// A source of pubs for the survey: one sounding of one square of the chart.
protocol PubProvider: Sendable {
    var traits: SourceTraits { get }
    func sound(_ area: SoundingArea) async throws -> Sounding
}

enum PubSourceError: LocalizedError {
    case badRequest
    case keyRejected
    /// Apple's `loadingThrottled`, Google's 429: the survey backs off.
    case throttled
    case server(Int)

    var errorDescription: String? {
        switch self {
        case .badRequest: "The charts didn't understand the request."
        case .keyRejected: "Google turned the key away. Check it in Settings."
        case .throttled, .server: "The charts are out of reach. Trying again shortly."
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

    /// Whether a failed request never reached the source (no signal, no
    /// route to it), so it can't have been billed. A timeout or a dropped
    /// connection may have, so they count.
    static func neverReached(_ error: Error) -> Bool {
        guard let error = error as? URLError else { return false }
        switch error.code {
        case .notConnectedToInternet, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed,
             .internationalRoamingOff, .dataNotAllowed:
            return true
        default:
            return false
        }
    }
}

/// Apple Maps: no key, no cost. It can't see ratings or opening hours.
///
/// Each sounding is the text search the app has always made, over the tile's
/// square: "pub", then "bar" if "pub" came back with fewer than 10 (a square
/// where "bar" wasn't asked can't say a carried bar there has gone). Apple
/// documents no cap on results, so whether an answer was full is judged by
/// the survey (`ObservedCap`) from `counts`. The square is required
/// (`regionPriority`, iOS 18 and later). (The category search,
/// `MKLocalPointsOfInterestRequest`, waits for a phone to show it finds the
/// pubs this does: plan phase 3.)
struct AppleMapsProvider: PubProvider {
    var traits: SourceTraits { .appleMaps }

    func sound(_ area: SoundingArea) async throws -> Sounding {
        let region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: area.centre.latitude, longitude: area.centre.longitude),
            latitudinalMeters: area.side,
            longitudinalMeters: area.side
        )
        var found: [Pub] = []
        var seen: Set<String> = []
        var counts: [Int] = []
        for query in ["pub", "bar"] {
            // A chart set aside meanwhile drops the answer: "bar" isn't asked for it.
            if query == "bar" { try Task.checkCancellation() }
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = query
            request.region = region
            request.resultTypes = .pointOfInterest
            request.regionPriority = .required
            do {
                let response = try await MKLocalSearch(request: request).start()
                counts.append(response.mapItems.count)
                // Everything it returned, inside the square or not: more pubs only tighten the need.
                for pub in response.mapItems.compactMap(Self.pub(from:)) where seen.insert(pub.id).inserted {
                    found.append(pub)
                }
            } catch let error as MKError where error.code == .placemarkNotFound {
                counts.append(0)
            } catch let error as MKError where error.code == .loadingThrottled {
                throw PubSourceError.throttled
            }
            // Any other failure fails the sounding: half an answer would chart the square as complete.
            if let pubs = counts.first, pubs >= 10 { break }
        }
        return Sounding(pubs: found, counts: counts, requests: counts.count, askedEverything: counts.count == 2)
    }

    static func pub(from item: MKMapItem) -> Pub? {
        guard let name = item.name, !name.isEmpty else { return nil }
        let c = item.location.coordinate
        guard CLLocationCoordinate2DIsValid(c) else { return nil }
        return Pub(
            id: "apple:" + name.lowercased() + "@" + String(format: "%.4f,%.4f", c.latitude, c.longitude),
            name: name,
            coordinate: Coordinate(latitude: c.latitude, longitude: c.longitude),
            address: item.address?.shortAddress,
            source: .appleMaps,
            // The harbour counts by Apple's Place ID (iOS 18).
            placeID: item.identifier?.rawValue
        )
    }
}

/// Google Places (New): ratings and live opening hours. Needs your own key,
/// restricted to this app's bundle identifier.
struct GooglePlacesProvider: PubProvider {
    let apiKey: String
    /// Google turned the "pub" type away once and "bar" answered: ask for bars
    /// from the start, so a sounding is one request, as the budget takes it.
    var barsOnly = false

    var traits: SourceTraits { .googlePlaces }

    /// The circle round the tile, nearest first (`rankPreference: DISTANCE`).
    func sound(_ area: SoundingArea) async throws -> Sounding {
        if barsOnly {
            let answer = try await search(center: area.centre, radius: area.radius, types: GooglePlaces.fallbackTypes)
            return Sounding(pubs: answer.pubs, counts: [answer.returned], requests: 1)
        }
        do {
            let answer = try await search(center: area.centre, radius: area.radius, types: GooglePlaces.preferredTypes)
            return Sounding(pubs: answer.pubs, counts: [answer.returned], requests: 1)
        } catch PubSourceError.badRequest {
            // Older keys or regions may not know the "pub" type; bars cover it.
            // This once, the sounding costs two; the survey remembers.
            try Task.checkCancellation()
            let answer = try await search(center: area.centre, radius: area.radius, types: GooglePlaces.fallbackTypes)
            return Sounding(pubs: answer.pubs, counts: [answer.returned], requests: 2, typesRejected: true)
        }
    }

    private func search(center: Coordinate, radius: Double, types: [String]) async throws -> GooglePlaces.Answer {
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
        case 200: return try GooglePlaces.decodeAnswer(from: data)
        case 400: throw PubSourceError.badRequest
        case 401, 403: throw PubSourceError.keyRejected
        case 429: throw PubSourceError.throttled
        default: throw PubSourceError.server(status)
        }
    }
}

/// Fixed pubs around the Shore at Leith, for previews, screenshots and App
/// Review. One sounding of the whole chart, never full, so the demo runs the
/// real chart offline.
struct DemoPubProvider: PubProvider {
    var traits: SourceTraits { .demo }

    func sound(_ area: SoundingArea) async throws -> Sounding {
        try await Task.sleep(for: .milliseconds(400))
        let pubs = Demo.pubs(now: Date())
        return Sounding(pubs: pubs, counts: [pubs.count], requests: 1)
    }
}

/// Country and region for a logged pub, in English so the pins can read them.
enum PlaceLookup {
    struct Details {
        var countryCode: String?
        var region: String?
        var locality: String?
    }

    /// `CLGeocoder` is deprecated from iOS 26, the app's minimum, so this is
    /// the build's one deprecation warning (two lines). It stays because its
    /// replacement, `MKReverseGeocodingRequest`, gives the country and the
    /// town but no first-level region, and Northern Waters reads "Scotland"
    /// from it. Off it: Scotland from the coordinate, as Sixty North and
    /// Arctic Circle are (docs/plan.md).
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
