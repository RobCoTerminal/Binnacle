import Foundation

// What strangers see: rounded counts per pub, in words, from three people up
// (the owner's "rounded counts", 11 December 2026). The server buckets; the
// phone only reads words. No harbour type holds a count of people: the
// buckets below are the only form a count takes, and the wire's integers are
// rejected when decoding.

/// How many are at anchor at a pub, as strangers see it.
public enum AnchoredCount: String, Codable, CaseIterable, Comparable, Sendable {
    /// Fewer than three: "nothing to report". It reads the same for none, one
    /// and two, and doesn't claim the pub is empty.
    case nothing
    /// Three to five.
    case few
    /// Six or more.
    case several

    /// The server's rule, kept here so both sides and the demo agree:
    /// nothing below `countsFrom`, "a few" up to `severalFrom`, then "several".
    public init(people: Int) {
        self = people < HarbourCounts.countsFrom ? .nothing : people < HarbourCounts.severalFrom ? .few : .several
    }

    public static func < (a: Self, b: Self) -> Bool { a.order < b.order }
    private var order: Int { self == .nothing ? 0 : self == .few ? 1 : 2 }
}

/// How many are heading in to a pub, as strangers see it.
public enum HeadingCount: String, Codable, CaseIterable, Comparable, Sendable {
    /// Fewer than three.
    case nothing
    /// Three to five.
    case some
    /// Six or more.
    case several

    public init(people: Int) {
        self = people < HarbourCounts.countsFrom ? .nothing : people < HarbourCounts.severalFrom ? .some : .several
    }

    public static func < (a: Self, b: Self) -> Bool { a.order < b.order }
    private var order: Int { self == .nothing ? 0 : self == .some ? 1 : 2 }
}

/// The bucket edges (defaults: docs/social.md, "Numbers").
public enum HarbourCounts {
    /// Counts start at three people.
    public static let countsFrom = 3
    /// "Several" from six.
    public static let severalFrom = 6
}

/// One pub's counts: the wire's `{"anchored": "few", "heading": "some", "riding": true}`.
/// A riding light shows only where the anchored bucket does, so the decoder
/// and the initialiser drop one anywhere else.
public struct PlaceTally: Codable, Hashable, Sendable {
    public let anchored: AnchoredCount
    public let heading: HeadingCount
    /// A riding light at this pub: "Room at our table". Never who, or how many.
    public let riding: Bool

    public init(anchored: AnchoredCount, heading: HeadingCount, riding: Bool) {
        self.anchored = anchored
        self.heading = heading
        self.riding = riding && anchored != .nothing
    }

    /// A pub with nothing to report.
    public static let nothing = PlaceTally(anchored: .nothing, heading: .nothing, riding: false)

    public var isNothing: Bool { anchored == .nothing && heading == .nothing }

    enum CodingKeys: String, CodingKey { case anchored, heading, riding }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(anchored: try c.decode(AnchoredCount.self, forKey: .anchored),
                  heading: try c.decode(HeadingCount.self, forKey: .heading),
                  riding: try c.decode(Bool.self, forKey: .riding))
    }
}

/// What the plate's harbour row and the sheet show for a pub.
public enum TallyReading: Hashable, Sendable {
    /// Something to report.
    case tally(PlaceTally)
    /// Fewer than three, or the pub isn't listed.
    case nothingToReport
    /// No answer yet, and nothing has failed: keep the row's height, empty.
    case waiting
    /// A look failed and the last answer is too old to show.
    case noWord
    /// The pub has no Apple Place ID, so the harbour can't count it.
    case uncharted
    /// The harbour's server isn't there yet (the app still has the
    /// placeholder address), so nothing is asked and nothing is known.
    case notOpen
}

/// One square's answer, as of a step.
public struct SquareAnswer: Hashable, Sendable {
    /// The start of the step the answer is as of, seconds since 1970.
    public var step: Int
    /// When the next step starts; the answer doesn't change before then.
    public var nextStep: Int
    /// Only places with something to report.
    public var places: [String: PlaceTally]

    public init(step: Int, nextStep: Int, places: [String: PlaceTally]) {
        self.step = step
        self.nextStep = nextStep
        self.places = places
    }
}

/// The phone's held answers, by square, in memory only. It says which squares
/// a look should ask for and what each pub reads.
public struct HarbourTallies: Hashable, Sendable {
    /// After an answer's step ends, it's still shown for this long while a new
    /// one is on its way, and no longer: "a tally is shown for at most
    /// 5 minutes after a failed look".
    public static let grace = 300

    public private(set) var answers: [HarbourSquare: SquareAnswer] = [:]
    /// When the last look failed, if it failed after the last success.
    public private(set) var failedAt: Int?

    public init() {}

    /// Squares from `squares` with no answer from the current step: the only
    /// ones a look asks for. At most four.
    public func squaresToAsk(_ squares: [HarbourSquare], now: Date) -> [HarbourSquare] {
        let t = HarbourClock.seconds(now)
        var out: [HarbourSquare] = []
        for s in squares where out.count < HarbourRules.maxSquaresPerLook && !out.contains(s) {
            if let a = answers[s], t < a.nextStep, a.step <= t { continue }
            out.append(s)
        }
        return out
    }

    /// Whether a square's held answer is from an earlier step than `now`'s.
    public func isStale(_ square: HarbourSquare, now: Date) -> Bool {
        guard let a = answers[square] else { return true }
        return HarbourClock.seconds(now) >= a.nextStep
    }

    /// Takes a look's answer. Squares the server didn't list keep what they had.
    public mutating func record(_ response: HarbourAPI.LookResponse) {
        for (key, places) in response.squares {
            guard let s = HarbourSquare(key: key) else { continue }
            answers[s] = SquareAnswer(step: response.step, nextStep: response.nextStep, places: places)
        }
        failedAt = nil
    }

    /// Notes a failed look.
    public mutating func recordFailure(at now: Date) {
        if failedAt == nil { failedAt = HarbourClock.seconds(now) }
    }

    /// Forgets answers for squares off the plate and long past, to keep the
    /// dictionary small.
    public mutating func prune(keeping squares: [HarbourSquare], now: Date) {
        let t = HarbourClock.seconds(now)
        answers = answers.filter { squares.contains($0.key) || t < $0.value.nextStep + Self.grace }
    }

    /// What a pub reads at `now`. `place` is nil when the pub has no Place ID.
    public func reading(place: String?, in square: HarbourSquare, now: Date) -> TallyReading {
        guard let place else { return .uncharted }
        let t = HarbourClock.seconds(now)
        if let a = answers[square], t < a.nextStep + Self.grace {
            guard let tally = a.places[place], !tally.isNothing else { return .nothingToReport }
            return .tally(tally)
        }
        return failedAt == nil ? .waiting : .noWord
    }

    /// Clears everything: leaving the harbour, or the demo switched.
    public mutating func clear() {
        answers.removeAll()
        failedAt = nil
    }
}
