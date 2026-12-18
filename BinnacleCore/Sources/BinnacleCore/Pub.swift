import Foundation

public struct Pub: Codable, Hashable, Identifiable, Sendable {
    public enum Source: String, Codable, Sendable {
        case appleMaps
        case googlePlaces

        /// Where a pub came from, by its ID as `Pub.id` and `LogEntry.pubID`
        /// keep it: Google's place IDs carry the "google:" prefix
        /// (`GooglePlaces.swift`); everything else is Apple's.
        public init(pubID: String) {
            self = pubID.hasPrefix("google:") ? .googlePlaces : .appleMaps
        }
    }

    public var id: String
    public var name: String
    public var coordinate: Coordinate
    public var address: String?
    /// Average review score out of 5, when the data source has one.
    public var rating: Double?
    public var ratingCount: Int?
    /// `nil` when the data source doesn't know the hours.
    public var isOpen: Bool?
    public var closesAt: Date?
    /// When a pub that was shut when it was charted opens again (Google's
    /// `nextOpenTime`); nil when it was open, or the source doesn't know.
    public var opensAt: Date?
    public var source: Source
    /// Apple's Place ID (`MKMapItem.identifier`, iOS 18), which the harbour
    /// counts by. Nil for Google's pubs and the old JSON that predates it.
    public var placeID: String?

    public init(
        id: String,
        name: String,
        coordinate: Coordinate,
        address: String? = nil,
        rating: Double? = nil,
        ratingCount: Int? = nil,
        isOpen: Bool? = nil,
        closesAt: Date? = nil,
        opensAt: Date? = nil,
        source: Source,
        placeID: String? = nil
    ) {
        self.id = id
        self.name = name
        self.coordinate = coordinate
        self.address = address
        self.rating = rating
        self.ratingCount = ratingCount
        self.isOpen = isOpen
        self.closesAt = closesAt
        self.opensAt = opensAt
        self.source = source
        self.placeID = placeID
    }

    /// The pub as it stands at `now`, from hours charted earlier in the
    /// evening: open until its closing time and shut after it; shut until its
    /// opening time and open after it (its closing time unknown then).
    public func asOf(_ now: Date) -> Pub {
        var p = self
        if isOpen == true, let closesAt, now >= closesAt {
            p.isOpen = false
            p.closesAt = nil
        } else if isOpen == false, let opensAt, now >= opensAt {
            p.isOpen = true
            p.opensAt = nil
            p.closesAt = nil
        }
        return p
    }

    public var isWellRegarded: Bool {
        guard let rating, let ratingCount else { return false }
        return rating >= PubSelector.wellRegardedRating && ratingCount >= PubSelector.wellRegardedMinimumReviews
    }
}

/// A pub as the compass sees it from where you stand.
public struct Bearing: Hashable, Sendable {
    public var pub: Pub
    /// Metres from you.
    public var distance: Double
    /// True bearing from you, degrees.
    public var bearing: Double
    /// How far and how long by the chosen passage. `nil` from the straight-line ranking.
    public var passage: RouteFigures?

    public init(pub: Pub, distance: Double, bearing: Double, passage: RouteFigures? = nil) {
        self.pub = pub
        self.distance = distance
        self.bearing = bearing
        self.passage = passage
    }
}

public enum PubSelector {
    public static let wellRegardedRating = 4.2
    public static let wellRegardedMinimumReviews = 40
    /// Walking pace used for "can you get there before it shuts", metres per minute.
    public static let walkingPace = 80.0
    /// A well-regarded pub may jump the queue if it is no more than this much farther.
    public static let detourAllowance = 150.0
    public static let detourFraction = 0.25

    /// Orders pubs the way the compass should offer them: closed pubs and pubs
    /// you can't reach before they shut are dropped; the nearest comes first,
    /// unless a well-regarded one is only a short detour farther.
    public static func rank(
        _ pubs: [Pub],
        from origin: Coordinate,
        now: Date,
        maxDistance: Double = 5_000
    ) -> [Bearing] {
        var seen = Set<String>()
        var bearings: [Bearing] = []

        for pub in pubs where seen.insert(pub.id).inserted {
            if pub.isOpen == false { continue }
            let distance = Geo.distance(from: origin, to: pub.coordinate)
            guard distance <= maxDistance else { continue }
            if let closesAt = pub.closesAt {
                let arrival = now.addingTimeInterval(distance / walkingPace * 60)
                // Ten minutes at the bar, at least, or it isn't worth the walk.
                if closesAt < arrival.addingTimeInterval(10 * 60) { continue }
            }
            bearings.append(Bearing(pub: pub, distance: distance, bearing: Geo.bearing(from: origin, to: pub.coordinate)))
        }

        bearings.sort { lhs, rhs in
            lhs.distance != rhs.distance ? lhs.distance < rhs.distance : lhs.pub.name < rhs.pub.name
        }

        guard let nearest = bearings.first, !nearest.pub.isWellRegarded else { return bearings }
        let reach = nearest.distance + max(detourAllowance, nearest.distance * detourFraction)
        if let index = bearings.firstIndex(where: { $0.pub.isWellRegarded && $0.distance <= reach }) {
            let favourite = bearings.remove(at: index)
            bearings.insert(favourite, at: 0)
        }
        return bearings
    }
}
