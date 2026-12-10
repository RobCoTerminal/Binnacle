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
