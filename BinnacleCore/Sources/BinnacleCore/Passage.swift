import Foundation

/// What the needle points at: the chosen pub, or true north like any compass.
public enum NeedleMode: String, Codable, CaseIterable, Sendable {
    case pub
    case north
}

/// How you'll make the passage. The ship is for passengers only: friends with a
/// sober driver, a taxi, a bus. Nothing here gives directions; a route only
/// decides which pub, how far and how long.
public enum PassageMode: String, Codable, CaseIterable, Sendable {
    case foot
    case road

    /// How much longer than the straight line a route usually runs, used when
    /// no route is to hand (offline, throttled, no route found) and by the demo.
    public var detourFactor: Double { self == .foot ? 1.25 : 1.4 }

    /// Pace for estimates, metres a minute: the walking pace, or a town ride
    /// at 18 km/h, lights and junctions included.
    public var metresPerMinute: Double { self == .foot ? PubSelector.walkingPace : 300 }

    /// A route is asked for again once you're more than this from where it
    /// was taken, metres. Its figures, scaled to the straight line, stay in
    /// use to `RouteBook.usableFor` times this, so a refresh lands first.
    public var reuseRadius: Double { self == .foot ? 100 : 400 }

    /// Routes older than this are taken again, seconds. Traffic changes faster than streets.
    public var maxAge: TimeInterval { self == .foot ? 300 : 180 }

    /// A well-regarded pub may jump the queue if it's no more than this much
    /// longer, seconds, or `PubSelector.detourFraction` of the quickest.
    public static let detourAllowance: TimeInterval = 120

    /// Figures from the straight line alone, when there's no route.
    public func estimate(straightLine metres: Double) -> RouteFigures {
        let d = max(0, metres) * detourFactor
        return RouteFigures(metres: d, seconds: d / metresPerMinute * 60, basis: .estimate)
    }
}

/// How far and how long by the chosen passage.
public struct RouteFigures: Hashable, Sendable {
    public enum Basis: String, Hashable, Sendable {
        /// From a route (Apple Maps, or the demo's stand-in routes).
        case route
        /// From the straight line, with `PassageMode.detourFactor` and pace.
        case estimate
        /// The demo's stand-in route: the straight line times a stated detour,
        /// at the estimating pace. Shown like a route, so CI shots read cleanly.
        case demo
    }

    public var metres: Double
    public var seconds: Double
    public var basis: Basis

    public init(metres: Double, seconds: Double, basis: Basis) {
        self.metres = metres
        self.seconds = seconds
        self.basis = basis
    }

    /// Whole minutes, never less than one, as the plate shows them.
    public var minutes: Int { max(1, Int((seconds / 60).rounded())) }

    /// An estimate is shown with "about", and with the straight-line distance,
    /// never a made-up route distance.
    public var isEstimate: Bool { basis == .estimate }
}

/// A route worked out from one place.
public struct RouteSample: Hashable, Sendable {
    public var pubID: String
    public var mode: PassageMode
    public var origin: Coordinate
    /// The straight line from `origin` to the pub, metres.
    public var straightLine: Double
    public var metres: Double
    public var seconds: Double
    public var takenAt: Date
    public var basis: RouteFigures.Basis

    public init(pubID: String, mode: PassageMode, origin: Coordinate, straightLine: Double, metres: Double, seconds: Double, takenAt: Date, basis: RouteFigures.Basis = .route) {
        self.pubID = pubID
        self.mode = mode
        self.origin = origin
        self.straightLine = straightLine
        self.metres = metres
        self.seconds = seconds
        self.takenAt = takenAt
        self.basis = basis
    }

    /// The route's figures from a nearby place where the straight line is
    /// `straight`. The route's detour ratio and pace carry over, so the
    /// distance counts down smoothly as you walk between refreshes. Within
    /// 100 m the street plan matters less, and the ratio eases to 1.
    public func figures(straightLine straight: Double) -> RouteFigures {
        let ratio = clamp(metres / max(straightLine, 1), 1, 3)
        let r = 1 + (ratio - 1) * smoothstep(0, 100, straight)
        let d = max(0, straight) * r
        let speed = metres / max(seconds, 1)
        return RouteFigures(metres: d, seconds: d / max(speed, 0.1), basis: basis)
    }

    /// The demo's stand-in route: the straight line times a detour factor, at
    /// the mode's estimating pace. Deterministic and offline, for CI: the demo
    /// works these out inline, with no delay, no MapKit and no route book.
    public static func synthesised(pubID: String, mode: PassageMode, origin: Coordinate, destination: Coordinate, detour: Double? = nil, at date: Date) -> RouteSample {
        let straight = Geo.distance(from: origin, to: destination)
        let metres = straight * (detour ?? mode.detourFactor)
        return RouteSample(pubID: pubID, mode: mode, origin: origin, straightLine: straight, metres: metres, seconds: metres / mode.metresPerMinute * 60, takenAt: date, basis: .demo)
    }
}

/// The routes taken so far, by pub and mode, and the pubs no route reaches.
public struct RouteBook: Sendable {
    struct Key: Hashable, Sendable {
        var pubID: String
        var mode: PassageMode
    }

    /// After "no route found", don't ask again for this long.
    public static let unroutableFor: TimeInterval = 600
    /// The most samples kept. A night's walking never comes near it; past it
    /// the oldest go first.
    public static let capacity = 64
    /// The figures keep using a sample to this many times the mode's reuse
    /// radius and age, while `stale` asks for a fresh one from 1×. So the
    /// plate doesn't drop to an estimate and back each time a route expires.
    public static let usableFor = 2.0

    private var samples: [Key: RouteSample] = [:]
    private var unroutable: [Key: Date] = [:]

    public init() {}

    public mutating func record(_ sample: RouteSample) {
        let key = Key(pubID: sample.pubID, mode: sample.mode)
        samples[key] = sample
        unroutable[key] = nil
        while samples.count > Self.capacity,
              let oldest = samples.min(by: { $0.value.takenAt < $1.value.takenAt })?.key {
            samples[oldest] = nil
        }
    }

    public var count: Int { samples.count }

    public mutating func markUnroutable(pubID: String, mode: PassageMode, at date: Date) {
        unroutable[Key(pubID: pubID, mode: mode)] = date
    }

    /// A sample still good from `here`: taken within the mode's reuse radius
    /// and age, each times `slack`.
    public func sample(for pubID: String, mode: PassageMode, from here: Coordinate, now: Date, slack: Double = 1) -> RouteSample? {
        guard let s = samples[Key(pubID: pubID, mode: mode)] else { return nil }
        guard now.timeIntervalSince(s.takenAt) <= mode.maxAge * slack else { return nil }
        guard Geo.distance(from: s.origin, to: here) <= mode.reuseRadius * slack else { return nil }
        return s
    }

    /// The best figures to hand: a usable route scaled to where you are, or an estimate.
    public func figures(for pub: Pub, mode: PassageMode, from here: Coordinate, straightLine: Double, now: Date) -> RouteFigures {
        if let s = sample(for: pub.id, mode: mode, from: here, now: now, slack: Self.usableFor) {
            return s.figures(straightLine: straightLine)
        }
        return mode.estimate(straightLine: straightLine)
    }

    /// Which of `candidates` want a fresh route from here.
    public func stale(_ candidates: [Pub], mode: PassageMode, from here: Coordinate, now: Date) -> [Pub] {
        candidates.filter { pub in
            let key = Key(pubID: pub.id, mode: mode)
            if let since = unroutable[key], now.timeIntervalSince(since) < Self.unroutableFor { return false }
            return sample(for: pub.id, mode: mode, from: here, now: now) == nil
        }
    }
}

/// Where the passage's figures come from, so the plate and the ranking never
/// pass an estimate off as a route.
public enum FigureSource: String, Sendable {
    /// The demo's stand-in routes, worked out inline: no delay, no MapKit, no route book.
    case demo
    /// Straight-line estimates only.
    case estimates
    /// Apple Maps routes from the route book, and estimates where there's none.
    case routes

    /// The demo uses its stand-ins unless `-routes off` asks for estimates.
    /// Otherwise only pubs found by Apple Maps are routed by Apple Maps, and
    /// only while the search goes to Apple Maps (`chosen`): once it goes to
    /// Google Places, a position never goes to Apple for routes, even for
    /// pubs Apple found before the switch. (Google Places chosen with no key
    /// still searches Apple Maps, so `chosen` is Apple Maps then.)
    public static func choose(isDemo: Bool, routesOff: Bool, pubSource: Pub.Source?, chosen: Pub.Source) -> FigureSource {
        if isDemo { return routesOff ? .estimates : .demo }
        return pubSource == .appleMaps && chosen == .appleMaps ? .routes : .estimates
    }

    /// Whether Apple Maps may be asked for routes at all.
    public var asksForRoutes: Bool { self == .routes }

    /// The figures for one pub from `here`, `straightLine` metres away.
    public func figures(for pub: Pub, mode: PassageMode, from here: Coordinate, straightLine: Double, now: Date,
                        book: RouteBook, demoDetours: [String: Double] = [:]) -> RouteFigures {
        switch self {
        case .demo:
            return RouteSample.synthesised(pubID: pub.id, mode: mode, origin: here, destination: pub.coordinate,
                                           detour: mode == .road ? demoDetours[pub.id] : nil, at: now)
                .figures(straightLine: straightLine)
        case .estimates:
            return mode.estimate(straightLine: straightLine)
        case .routes:
            return book.figures(for: pub, mode: mode, from: here, straightLine: straightLine, now: now)
        }
    }
}

/// Which pubs to route, and how often Apple Maps may be asked.
public enum RoutePlanner {
    /// Only a handful: routing is throttled per device.
    public static let candidateCount = 4
    /// A fresh pick (first bearing, a passage thrown, a retaken bearing) waits
    /// this long for routes, seconds, or until the round of requests ends.
    /// Then estimates decide.
    public static let pickWait: TimeInterval = 2.5

    /// The first few by straight-line rank, and always the pub the needle is on.
    public static func candidates(from ranked: [Bearing], keeping targetID: String?) -> [Pub] {
        var picked = Array(ranked.prefix(candidateCount).map(\.pub))
        if let targetID, !picked.contains(where: { $0.id == targetID }),
           let target = ranked.first(where: { $0.pub.id == targetID })?.pub {
            if picked.count == candidateCount { picked.removeLast() }
            picked.append(target)
        }
        return picked
    }
}

/// A token bucket for route requests, with backoff once Apple says "throttled".
public struct RouteBudget: Sendable {
    /// A burst of up to 8 requests, then the allowance comes back at 4 a
    /// minute: 20 in any five minutes once the burst is spent.
    public static let capacity = 8.0
    public static let refill = 1.0 / 15
    /// Never refresh more often than this, seconds.
    public static let minimumGap: TimeInterval = 30
    public static let firstBackoff: TimeInterval = 60
    public static let longestBackoff: TimeInterval = 600

    private var tokens = RouteBudget.capacity
    private var counted: Date?
    private var lastBatch: Date?
    private var blockedUntil: Date?
    private var backoff = RouteBudget.firstBackoff

    public init() {}

    /// How many of `wanted` requests may go now. Takes them from the allowance.
    public mutating func take(_ wanted: Int, at now: Date) -> Int {
        if let blockedUntil, now < blockedUntil { return 0 }
        if let lastBatch, now.timeIntervalSince(lastBatch) < Self.minimumGap { return 0 }
        if let counted { tokens = min(Self.capacity, tokens + now.timeIntervalSince(counted) * Self.refill) }
        counted = now
        let n = min(wanted, Int(tokens.rounded(.down)))
        guard n > 0 else { return 0 }
        tokens -= Double(n)
        lastBatch = now
        return n
    }

    /// Apple Maps answered "throttled": wait, longer each time, up to ten minutes.
    public mutating func throttled(at now: Date) {
        blockedUntil = now.addingTimeInterval(backoff)
        backoff = min(Self.longestBackoff, backoff * 2)
    }

    public mutating func succeeded() {
        backoff = Self.firstBackoff
    }

    /// A passage switched by hand may refresh at once, if the allowance has room.
    public mutating func waiveGap() {
        lastBatch = nil
    }
}

extension PubSelector {
    /// Orders pubs by the passage: closed pubs, and pubs you can't reach
    /// before they shut by this passage, are dropped; the quickest comes first,
    /// unless a well-regarded one is only a little longer. `distance` and
    /// `bearing` stay the straight line, which logging and the needle use.
    public static func rank(
        _ pubs: [Pub],
        from origin: Coordinate,
        now: Date,
        maxDistance: Double = 5_000,
        passage: PassageMode,
        figures: (Pub, Double) -> RouteFigures
    ) -> [Bearing] {
        var seen = Set<String>()
        var bearings: [Bearing] = []
        for pub in pubs where seen.insert(pub.id).inserted {
            if pub.isOpen == false { continue }
            let distance = Geo.distance(from: origin, to: pub.coordinate)
            guard distance <= maxDistance else { continue }
            let f = figures(pub, distance)
            if let closesAt = pub.closesAt, closesAt < now.addingTimeInterval(f.seconds + 10 * 60) { continue }
            bearings.append(Bearing(pub: pub, distance: distance, bearing: Geo.bearing(from: origin, to: pub.coordinate), passage: f))
        }
        func time(_ b: Bearing) -> Double { b.passage?.seconds ?? .infinity }
        bearings.sort { time($0) != time($1) ? time($0) < time($1) : $0.pub.name < $1.pub.name }

        guard let quickest = bearings.first, !quickest.pub.isWellRegarded else { return bearings }
        let reach = time(quickest) + max(PassageMode.detourAllowance, time(quickest) * detourFraction)
        if let index = bearings.firstIndex(where: { $0.pub.isWellRegarded && time($0) <= reach }) {
            bearings.insert(bearings.remove(at: index), at: 0)
        }
        return bearings
    }
}

/// The passage is chosen for a night. The ship never carries over: from the
/// next night (06:00, `ServiceRules.nightEndHour`) the passage is on foot again.
public enum PassagePolicy {
    /// The passenger order's terms. Raise it when the owner's final text
    /// changes what someone agreed to, and the order is shown again.
    public static var termsVersion: Int { Terms.version }

    public static func passage(stored: PassageMode, chosenAt: Date?, now: Date, in zone: TimeZone) -> PassageMode {
        guard stored == .road, let chosenAt else { return .foot }
        return ServiceRules.nightKey(chosenAt, in: zone) == ServiceRules.nightKey(now, in: zone) ? .road : .foot
    }

    public static func needsConfirmation(acceptedVersion: Int) -> Bool {
        acceptedVersion < termsVersion
    }

    /// Long Haul honours a walk: a set-off distance is noted only while the
    /// needle is on a pub and the passage is on foot.
    public static func notesSetOff(needle: NeedleMode, passage: PassageMode) -> Bool {
        needle == .pub && passage == .foot
    }
}

extension Bearing {
    /// The distance the plate shows: the route's, or the straight line when
    /// the time is only an estimate (or there's no passage figure at all).
    public var shownDistance: Double {
        guard let passage, !passage.isEstimate else { return distance }
        return passage.metres
    }
}
