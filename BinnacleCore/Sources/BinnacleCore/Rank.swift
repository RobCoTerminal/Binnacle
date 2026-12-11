import Foundation

/// Promotion comes from the number of different pubs you've logged over time.
/// Going back to the same pub, or going to more in one night, adds nothing.
public struct Rank: Hashable, Sendable {
    public let title: String
    public let threshold: Int
    public let tier: Int
}

public enum RankLadder {
    public static let ranks: [Rank] = [
        ("Landsman", 0),
        ("Ordinary Seaman", 1),
        ("Able Seaman", 3),
        ("Leading Hand", 6),
        ("Petty Officer", 10),
        ("Chief Petty Officer", 16),
        ("Boatswain", 25),
        ("Lieutenant", 40),
        ("Commander", 60),
        ("Captain", 90),
        ("Commodore", 130),
        ("Admiral", 200),
    ].enumerated().map { Rank(title: $0.element.0, threshold: $0.element.1, tier: $0.offset) }

    public static func rank(forDistinctPubs count: Int) -> Rank {
        ranks.last { $0.threshold <= count } ?? ranks[0]
    }

    public static func next(after rank: Rank) -> Rank? {
        let index = rank.tier + 1
        return index < ranks.count ? ranks[index] : nil
    }

    /// How far you are from the current rank to the next, 0 ... 1.
    public static func progress(forDistinctPubs count: Int) -> (current: Rank, next: Rank?, fraction: Double) {
        let current = rank(forDistinctPubs: count)
        guard let next = next(after: current) else { return (current, nil, 1) }
        let span = Double(next.threshold - current.threshold)
        return (current, next, min(1, max(0, Double(count - current.threshold) / span)))
    }
}

/// How much verdigris the brass has gathered. Comes from the places you've been
/// and, a little, from how long you've carried the compass.
public enum Patina {
    public static let pubsForFullPatina = 120.0

    public static func level(distinctPubs: Int, commissionedOn: Date, now: Date) -> Double {
        let places = pow(min(Double(distinctPubs), pubsForFullPatina) / pubsForFullPatina, 0.7)
        let days = max(0, now.timeIntervalSince(commissionedOn) / 86_400)
        let age = min(1, days / 365)
        return min(1, 0.8 * places + 0.2 * age)
    }
}

/// The paper that goes with a rank: the ratings' Certificate of Service, the
/// boatswain's warrant, the officers' commission. Landsman has none.
public enum PaperKind: String, CaseIterable, Sendable {
    case rating, warrant, commission
}

extension Rank {
    public var paper: PaperKind? {
        switch tier {
        case 0: nil
        case 1...5: .rating
        case 6: .warrant
        default: .commission
        }
    }
}

/// The moment a rank was reached: the counted entry that brought the
/// distinct-pub count to its threshold.
public struct Promotion: Hashable, Sendable {
    public let rank: Rank
    public let date: Date
    public let pubName: String
    public let timeZoneIdentifier: String

    public init(rank: Rank, date: Date, pubName: String, timeZoneIdentifier: String) {
        self.rank = rank
        self.date = date
        self.pubName = pubName
        self.timeZoneIdentifier = timeZoneIdentifier
    }
}

extension RankLadder {
    /// Every promotion so far, in order. Revisits, daytime visits and a third
    /// pub in a night never reach `countedEntries` as new pubs, so they
    /// promote no one.
    public static func promotions(in logbook: Logbook) -> [Promotion] {
        var seen = Set<String>()
        var out: [Promotion] = []
        for entry in logbook.countedEntries where seen.insert(entry.pubID).inserted {
            if let rank = ranks.first(where: { $0.tier > 0 && $0.threshold == seen.count }) {
                out.append(Promotion(rank: rank, date: entry.date, pubName: entry.pubName, timeZoneIdentifier: entry.timeZoneIdentifier))
            }
        }
        return out
    }

    /// The promotion `after` has that `before` didn't: at most one, since a
    /// log adds one pub at most.
    public static func newPromotion(before: Logbook, after: Logbook) -> Promotion? {
        let old = Set(promotions(in: before).map(\.rank.tier))
        return promotions(in: after).last { !old.contains($0.rank.tier) }
    }

    /// The current rank's promotion, for its paper in the logbook. Nil for Landsman.
    public static func currentPromotion(in logbook: Logbook) -> Promotion? {
        promotions(in: logbook).last
    }
}
