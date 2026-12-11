import Foundation

/// Request and response shapes for Google's Places API (New) Nearby Search.
/// The app does the networking; this part is plain data so it can be tested.
public enum GooglePlaces {
    public static let endpoint = URL(string: "https://places.googleapis.com/v1/places:searchNearby")!

    /// Only these fields are requested, which keeps each call in the cheaper billing tier it can be.
    public static let fieldMask = [
        "places.id",
        "places.displayName",
        "places.location",
        "places.rating",
        "places.userRatingCount",
        "places.currentOpeningHours.openNow",
        "places.currentOpeningHours.nextCloseTime",
        "places.currentOpeningHours.nextOpenTime",
        "places.shortFormattedAddress",
        "places.businessStatus",
    ].joined(separator: ",")

    /// Results a request asks for: Nearby Search (New)'s most, documented as 20.
    /// The survey reads it as Google's cap (`SourceTraits.googlePlaces`).
    public static let maxResultCount = 20

    public static let preferredTypes = ["pub", "bar"]
    public static let fallbackTypes = ["bar"]

    struct SearchRequest: Encodable {
        struct Center: Encodable { let latitude: Double; let longitude: Double }
        struct Circle: Encodable { let center: Center; let radius: Double }
        struct Restriction: Encodable { let circle: Circle }

        let includedTypes: [String]
        let maxResultCount: Int
        let rankPreference: String
        let locationRestriction: Restriction
    }

    public static func requestBody(center: Coordinate, radius: Double, types: [String]) throws -> Data {
        let request = SearchRequest(
            includedTypes: types,
            maxResultCount: maxResultCount,
            rankPreference: "DISTANCE",
            locationRestriction: .init(circle: .init(center: .init(latitude: center.latitude, longitude: center.longitude), radius: min(radius, 50_000)))
        )
        return try JSONEncoder().encode(request)
    }

    struct SearchResponse: Decodable {
        struct Place: Decodable {
            struct Name: Decodable { let text: String? }
            struct Location: Decodable { let latitude: Double; let longitude: Double }
            struct Hours: Decodable { let openNow: Bool?; let nextCloseTime: String?; let nextOpenTime: String? }

            let id: String
            let displayName: Name?
            let location: Location?
            let rating: Double?
            let userRatingCount: Int?
            let currentOpeningHours: Hours?
            let shortFormattedAddress: String?
            let businessStatus: String?
        }

        let places: [Place]?
    }

    /// What one search returned: the pubs kept, and how many places came
    /// back before any were dropped (no name, no location, not operating).
    /// The survey judges a full answer by `returned`: an answer of 20 with a
    /// closed place in it is still full.
    public struct Answer: Hashable, Sendable {
        public var pubs: [Pub]
        public var returned: Int
    }

    public static func decodePubs(from data: Data) throws -> [Pub] {
        try decodeAnswer(from: data).pubs
    }

    public static func decodeAnswer(from data: Data) throws -> Answer {
        let response = try JSONDecoder().decode(SearchResponse.self, from: data)
        let places = response.places ?? []
        let pubs: [Pub] = places.compactMap { place in
            guard let location = place.location, let name = place.displayName?.text, !name.isEmpty else { return nil }
            if let status = place.businessStatus, status != "OPERATIONAL" { return nil }
            return Pub(
                id: "google:" + place.id,
                name: name,
                coordinate: Coordinate(latitude: location.latitude, longitude: location.longitude),
                address: place.shortFormattedAddress,
                rating: place.rating,
                ratingCount: place.userRatingCount,
                isOpen: place.currentOpeningHours?.openNow,
                closesAt: place.currentOpeningHours?.nextCloseTime.flatMap(parseDate),
                opensAt: place.currentOpeningHours?.nextOpenTime.flatMap(parseDate),
                source: .googlePlaces
            )
        }
        return Answer(pubs: pubs, returned: places.count)
    }

    static func parseDate(_ string: String) -> Date? {
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        if let date = plain.date(from: string) { return date }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: string)
    }
}
