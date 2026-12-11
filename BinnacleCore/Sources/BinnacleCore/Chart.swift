import Foundation

// The survey: the pubs charted around where the compass was first set, kept
// for the evening and asked about again only where the needle needs it.
//
// A chart covers a disc of `Survey.radius` around its origin. Its bookkeeping
// is a quadtree of square tiles over that disc, 20 km across at the root and
// 156 m at the finest. A tile is sounded with one search (a sounding). A
// sounding that comes back with fewer results than the source's cap is
// complete: every pub in it is charted. One that hits the cap is saturated:
// there may be more, so its children are sounded when the needle needs them.
// A source that returns its results nearest-first (Google Places with DISTANCE)
// also certifies the disc out to its last result, even when saturated.
//
// The compass trusts its pick around a position only when every part of the
// chart that could hold a better pub is certified: the disc out to the nearest
// open pub's distance plus PubSelector's detour allowance. What isn't certified
// there is what gets sounded next, nearest first.

/// The survey's fixed numbers. The radius is the same for both passages: the
/// ship never widens the search.
public enum Survey {
    /// The chart's disc, metres from where it was surveyed.
    public static let radius = 10_000.0
    /// No pub farther than this from you is ever offered: today's widest search,
    /// unchanged (`AppModel.searchRadii.last`). The chart's own disc is smaller.
    public static let reach = 12_000.0
    /// Tiles go down to 20 km / 2^7 = 156 m.
    public static let finestLevel = 7
    /// A tile is sounded whole only if it's no more than this many times the
    /// radius wanted across (or no bigger than `probeSide`): coarse far, fine near.
    public static let coarsestUseful = 2.5
    /// The smallest tile worth sounding whole when nothing is known yet: 625 m.
    public static let probeSide = 625.0
    /// A tile expected to hold this share of the source's cap is split before
    /// it's sounded. 1: splitting sooner makes many small soundings that
    /// cost more than the odd one that comes back full.
    public static let splitAt = 1.0
    /// The chart is sounded this far beyond what the needle needs, so a few
    /// minutes' walk asks for nothing. The same on foot and by road. Google
    /// Places bills each request, so it sounds no ring (`SourceTraits.ring`).
    public static let ring = 500.0
    /// The ring ahead never reaches into a survey's last this-many requests,
    /// even if every sounding out asks all it may: they're kept for the
    /// ground underfoot and the pick's disc (`SurveyBudget.mayRingSound`).
    public static let ringReserve = 10
    /// After this long the chart is surveyed afresh (hours change, places shut).
    public static let maxAge: TimeInterval = 4 * 3600
    /// Always charted round you, whatever the needle needs, so a pub you walk
    /// into can be logged: `ServiceRules.arrivalRadius` and room for the fix.
    public static let underfoot = 100.0
    /// With nothing open in the chart, it's trusted until you've moved this far
    /// from where it was surveyed; then it's surveyed again from where you are.
    public static let emptyDrift = 2_000.0
    /// With nothing open, a pick waits for the chart this far round you and no
    /// farther: the policy above starts a new chart after this much drift, so
    /// charting beyond it buys nothing the chart keeps.
    public static let emptyFirm = 2_000.0
    /// A first bearing waits this long, at most, for the chart to stand firm
    /// before it's taken from what's charted. Other picks keep
    /// `RoutePlanner.pickWait`. A pick taken before the chart stood (this
    /// deadline, or the budget's minute) has the firm disc sounded on after
    /// it, and the needle moves once if that turns up a better pub.
    public static let firstPickWait: TimeInterval = 6
    /// "Survey again" can't be pressed again for this long, seconds.
    public static let byHandGap: TimeInterval = 60
}

/// East and north in metres from a chart's origin: flat enough over 10 km.
public struct ChartPoint: Hashable, Sendable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
    public func distance(to p: ChartPoint) -> Double { ((x - p.x) * (x - p.x) + (y - p.y) * (y - p.y)).squareRoot() }
    public var length: Double { (x * x + y * y).squareRoot() }
}

/// Turns coordinates into chart points and back, around one origin.
public struct ChartFrame: Hashable, Sendable {
    public static let metresPerDegree = 111_195.0
    public let origin: Coordinate
    private let east: Double

    public init(origin: Coordinate) {
        self.origin = origin
        east = Self.metresPerDegree * cos(origin.latitude * .pi / 180)
    }

    public func point(_ c: Coordinate) -> ChartPoint {
        ChartPoint(x: (c.longitude - origin.longitude) * east, y: (c.latitude - origin.latitude) * Self.metresPerDegree)
    }

    public func coordinate(_ p: ChartPoint) -> Coordinate {
        Coordinate(latitude: origin.latitude + p.y / Self.metresPerDegree, longitude: origin.longitude + p.x / east)
    }
}

/// One square of the quadtree. Level 0 is the whole 20 km square.
public struct TileKey: Hashable, Comparable, Sendable, CustomStringConvertible {
    public var level: Int
    public var ix: Int
    public var iy: Int

    public init(level: Int, ix: Int, iy: Int) { self.level = level; self.ix = ix; self.iy = iy }

    public static let root = TileKey(level: 0, ix: 0, iy: 0)
    public static var rootSide: Double { 2 * Survey.radius }

    public var side: Double { Self.rootSide / Double(1 << level) }
    public var minX: Double { -Survey.radius + Double(ix) * side }
    public var minY: Double { -Survey.radius + Double(iy) * side }
    public var centre: ChartPoint { ChartPoint(x: minX + side / 2, y: minY + side / 2) }
    /// Half the diagonal: the circle that covers the tile.
    public var coverRadius: Double { side * 0.5.squareRoot() }
    public var corners: [ChartPoint] {
        [ChartPoint(x: minX, y: minY), ChartPoint(x: minX + side, y: minY),
         ChartPoint(x: minX, y: minY + side), ChartPoint(x: minX + side, y: minY + side)]
    }

    public var children: [TileKey] {
        [TileKey(level: level + 1, ix: 2 * ix, iy: 2 * iy), TileKey(level: level + 1, ix: 2 * ix + 1, iy: 2 * iy),
         TileKey(level: level + 1, ix: 2 * ix, iy: 2 * iy + 1), TileKey(level: level + 1, ix: 2 * ix + 1, iy: 2 * iy + 1)]
    }

    public var parent: TileKey? { level == 0 ? nil : TileKey(level: level - 1, ix: ix / 2, iy: iy / 2) }

    /// The nearest point of the tile to `p`, metres away (0 inside).
    public func distance(to p: ChartPoint) -> Double {
        let dx = max(minX - p.x, 0, p.x - (minX + side))
        let dy = max(minY - p.y, 0, p.y - (minY + side))
        return (dx * dx + dy * dy).squareRoot()
    }

    public func contains(_ p: ChartPoint) -> Bool {
        p.x >= minX && p.x < minX + side && p.y >= minY && p.y < minY + side
    }

    /// Whether the tile touches the chart's disc at all.
    public var touchesChart: Bool { distance(to: ChartPoint(x: 0, y: 0)) <= Survey.radius }

    public static func < (a: TileKey, b: TileKey) -> Bool {
        (a.level, a.iy, a.ix) < (b.level, b.iy, b.ix)
    }

    public var description: String { "L\(level)(\(ix),\(iy))" }
}

/// Whether an Apple Maps answer was full, when Apple doesn't say how many it
/// gives. An answer as long as the longest seen so far this session (and at
/// least `floor`) counts as full. That can never call a capped answer
/// complete, since nothing longer than the cap is ever seen; at worst a tile
/// is split that didn't need to be. After the first dense sounding it settles
/// on Apple's real cap.
public struct ObservedCap: Hashable, Sendable {
    /// The least the cap is taken to be: the lowest figure reported (10).
    public static let floor = 10
    public private(set) var longest = 0
    public var fullAt: Int { max(Self.floor, longest) }

    public init() {}

    /// Notes the answers' lengths (one for each query a sounding made) and
    /// says whether any of them was full.
    public mutating func isFull(_ counts: [Int]) -> Bool {
        longest = max(longest, counts.max() ?? 0)
        return counts.contains { $0 >= fullAt }
    }
}

/// What a source can tell us from one sounding.
public struct SourceTraits: Hashable, Sendable {
    /// The most results one request returns. Google: `maxResultCount`, 20,
    /// documented. Apple: undocumented; 25 is reported by developers, not
    /// by Apple, so the app should measure it (plan phase 3).
    public var cap: Int
    /// Results come nearest-first from the query's centre (Google's
    /// `rankPreference: DISTANCE`), so a saturated sounding still certifies
    /// the disc out to its last result.
    public var nearestFirst: Bool
    /// The most requests one sounding can make, taken from the budget before
    /// it goes: Apple's text search asks "pub", then "bar" if "pub" found
    /// fewer than 10. What it really made is recorded with its answer.
    public var requestsPerSounding: Int
    /// How far past the need the chart is sounded ahead of you, metres.
    public var ring: Double
    /// Soundings out at once. Google's one at a time: the request counts were
    /// worked out that way, and a second at once can only add billed requests.
    public var inFlight: Int

    public init(cap: Int, nearestFirst: Bool, requestsPerSounding: Int, ring: Double = Survey.ring, inFlight: Int = 1) {
        self.cap = cap
        self.nearestFirst = nearestFirst
        self.requestsPerSounding = requestsPerSounding
        self.ring = ring
        self.inFlight = inFlight
    }

    /// Google Places Nearby Search: 20 a request, nearest first. It bills each
    /// request, so it sounds no ring.
    public static let googlePlaces = SourceTraits(cap: GooglePlaces.maxResultCount, nearestFirst: true, requestsPerSounding: 1, ring: 0, inFlight: 1)
    /// Apple Maps' text search, as the app has always asked it ("pub", then
    /// "bar" if fewer than 10 came back), one tile at a time. Apple documents
    /// no cap: developers report 25, an old answer 10. 25 is what density
    /// estimates expect; whether an answer was full is judged by
    /// `ObservedCap`, which never assumes more than it has seen.
    public static let appleMaps = SourceTraits(cap: 25, nearestFirst: false, requestsPerSounding: 2, ring: Survey.ring, inFlight: 3)
    /// The demo's invented pubs: never full, nothing on the network.
    public static let demo = SourceTraits(cap: 1_000, nearestFirst: true, requestsPerSounding: 1, ring: 0, inFlight: 1)
}

/// The area one sounding asks about. Google takes the circle; Apple the square.
public struct SoundingArea: Hashable, Sendable {
    public var tile: TileKey
    public var centre: Coordinate
    /// The circle that covers the tile, metres (Google's `locationRestriction`).
    public var radius: Double
    /// The tile's square, metres a side (Apple's `MKCoordinateRegion`).
    public var side: Double
}

/// The chart: what's been sounded, and the pubs found, in memory only.
public struct Chart: Sendable {
    public enum TileState: Hashable, Sendable {
        /// Fewer results than the cap: every pub in the tile is charted.
        case complete
        /// The cap was reached: its children say more. `results` is how many
        /// came back, for the density estimate.
        case saturated(results: Int)
        /// The finest tile, still saturated: taken as charted (a street of pubs).
        case floor
    }

    public let frame: ChartFrame
    public let surveyedAt: Date
    public let traits: SourceTraits
    public private(set) var pubs: [String: Pub] = [:]
    public private(set) var states: [TileKey: TileState] = [:]
    /// Discs a nearest-first sounding vouched for, in chart points.
    public private(set) var vouched: [Disc] = []
    public private(set) var soundings = 0
    public private(set) var requests = 0
    /// Pubs carried over from the chart before, not yet confirmed by a
    /// sounding. They keep the needle steady while the new chart is sounded,
    /// and each is dropped once the ground it stands on is charted without it.
    public private(set) var carried: Set<String> = []
    /// Tiles charted by a sounding that left a query unasked (Apple's "bar",
    /// when "pub" found 10 or more). What they hold is charted for the
    /// needle, but a carried pub on their ground isn't taken as gone: it may
    /// be what the unasked query would have found.
    public private(set) var partial: Set<TileKey> = []

    public struct Disc: Hashable, Sendable {
        public var centre: ChartPoint
        public var radius: Double
        public func covers(_ tile: TileKey) -> Bool {
            tile.corners.allSatisfy { $0.distance(to: centre) <= radius }
        }
        public func touches(_ tile: TileKey) -> Bool { tile.distance(to: centre) < radius }
    }

    public init(origin: Coordinate, surveyedAt: Date, traits: SourceTraits, carrying: [Pub] = []) {
        frame = ChartFrame(origin: origin)
        self.surveyedAt = surveyedAt
        self.traits = traits
        for pub in carrying where frame.point(pub.coordinate).length <= Survey.radius {
            pubs[pub.id] = pub
            carried.insert(pub.id)
        }
    }

    public var origin: Coordinate { frame.origin }

    /// What to ask the source for, to sound `tile`. The root's circle is the
    /// chart's own disc; every other tile's is the circle round its square.
    public func area(for tile: TileKey) -> SoundingArea {
        SoundingArea(tile: tile, centre: frame.coordinate(tile.centre),
                     radius: tile == .root ? Survey.radius : tile.coverRadius, side: tile.side)
    }

    /// Enters what a sounding of `tile` found, as the source counted it.
    /// `found` is everything the source returned, inside the tile or not;
    /// pubs outside the chart's disc are dropped. `full`: a request came back
    /// with as many as the source gives (`cap`), so there may be more.
    /// `requests`: what the sounding really cost. `askedEverything`: false
    /// when a query was left unasked (Apple's "bar"), so the sounding can't
    /// say a carried pub on its ground has gone.
    public mutating func record(_ tile: TileKey, found: [Pub], full: Bool, requests made: Int, askedEverything: Bool = true) {
        soundings += 1
        requests += made
        for pub in found where frame.point(pub.coordinate).length <= Survey.radius {
            pubs[pub.id] = pub
            carried.remove(pub.id)
        }
        if !askedEverything { partial.insert(tile) }
        if !full {
            states[tile] = .complete
        } else {
            states[tile] = tile.level >= Survey.finestLevel ? .floor : .saturated(results: found.count)
            if traits.nearestFirst {
                let c = tile.centre
                let last = found.map { frame.point($0.coordinate).distance(to: c) }.max() ?? 0
                // Everything nearer than the last result came back; ties at the edge may not have.
                if last > 1 { vouched.append(Disc(centre: c, radius: last - 1)) }
            }
        }
        // A carried pub whose ground is now charted by a sounding that asked
        // everything, and that wasn't found there, is gone.
        for id in carried {
            guard let pub = pubs[id], isChartedForEveryQuery(at: frame.point(pub.coordinate)) else { continue }
            pubs[id] = nil
            carried.remove(id)
        }
    }

    /// The same, judging `full` at the traits' `cap` and the cost as a text
    /// search would run it: one request when the first came back full, all
    /// of `requestsPerSounding` otherwise. For tests and the simulation.
    public mutating func record(_ tile: TileKey, found: [Pub], fullAt: Int? = nil) {
        let full = found.count >= (fullAt ?? traits.cap)
        record(tile, found: found, full: full, requests: full ? 1 : traits.requestsPerSounding)
    }

    /// The finest tile holding `p`.
    func finestTile(at p: ChartPoint) -> TileKey {
        let n = 1 << Survey.finestLevel
        let side = TileKey.rootSide / Double(n)
        let ix = min(n - 1, max(0, Int(((p.x + Survey.radius) / side).rounded(.down))))
        let iy = min(n - 1, max(0, Int(((p.y + Survey.radius) / side).rounded(.down))))
        return TileKey(level: Survey.finestLevel, ix: ix, iy: iy)
    }

    /// Whether the ground at `p` is charted: the finest tile holding it is.
    func isCharted(at p: ChartPoint) -> Bool {
        isCharted(finestTile(at: p))
    }

    /// Whether the ground at `p` is charted by a sounding that asked every
    /// query (or vouched for by a nearest-first one, which always does), so
    /// a carried pub there that wasn't found has gone.
    func isChartedForEveryQuery(at p: ChartPoint) -> Bool {
        let finest = finestTile(at: p)
        var t: TileKey? = finest
        while let k = t {
            switch states[k] {
            case .complete?, .floor?:
                if !partial.contains(k) { return true }
            default: break
            }
            t = k.parent
        }
        return vouched.contains { $0.covers(finest) }
    }

    /// Whether `tile`'s every pub is charted: it, or a tile above it, came
    /// back complete; or a nearest-first sounding vouched for all of it.
    public func isCharted(_ tile: TileKey) -> Bool {
        var t: TileKey? = tile
        while let k = t {
            switch states[k] {
            case .complete?, .floor?: return true
            default: break
            }
            t = k.parent
        }
        return vouched.contains { $0.covers(tile) }
    }

    // MARK: What the needle needs

    /// The pubs the compass may offer from `here` at `now`: charted, within
    /// `Survey.reach`, with their hours read for `now`.
    public func candidates(from here: Coordinate, now: Date) -> [Pub] {
        pubs.values.filter { Geo.distance(from: here, to: $0.coordinate) <= Survey.reach }
            .map { $0.asOf(now) }
            .sorted { $0.id < $1.id }
    }

    /// How far round `here` the chart must be certain for the pick to stand:
    /// the nearest open pub's distance plus PubSelector's detour allowance.
    /// Nil with nothing open in the chart.
    public func needRadius(from here: Coordinate, now: Date) -> Double? {
        let ranked = PubSelector.rank(candidates(from: here, now: now), from: here, now: now, maxDistance: Survey.reach)
        guard let nearest = ranked.map(\.distance).min() else { return nil }
        return nearest + max(PubSelector.detourAllowance, nearest * PubSelector.detourFraction)
    }

    /// The tiles to sound next for the disc of `radius` round `here`, nearest
    /// first. Empty when that disc is charted (or lies outside the chart).
    /// A tile isn't sounded whole when its density says it would saturate:
    /// its children are taken instead, which costs nothing to decide.
    public func wanted(around here: Coordinate, radius: Double) -> [TileKey] {
        let p = frame.point(here)
        var out: [TileKey] = []
        func visit(_ tile: TileKey, density: Double) {
            guard tile.touchesChart, tile.distance(to: p) <= radius else { return }
            if isCharted(tile) { return }
            switch states[tile] {
            case .saturated?:
                let d = max(density, self.density(of: tile))
                for c in tile.children { visit(c, density: d) }
            case .complete?, .floor?:
                return
            case nil:
                // Far bigger than the disc wanted, or sure to come back full:
                // take its children instead, which costs nothing to decide.
                let tooBig = tile.side > max(Survey.coarsestUseful * radius, Survey.probeSide)
                if tile.level < Survey.finestLevel && (tooBig || density * queryArea(tile) >= Survey.splitAt * Double(traits.cap)) {
                    for c in tile.children { visit(c, density: density) }
                } else {
                    out.append(tile)
                }
            }
        }
        visit(.root, density: 0)
        return out.sorted { a, b in
            let da = a.distance(to: p), db = b.distance(to: p)
            return da != db ? da < db : a < b
        }
    }

    /// The area one sounding of `tile` asks about, square metres: Google's
    /// circle round the tile, or Apple's square.
    func queryArea(_ tile: TileKey) -> Double {
        let r = tile == .root ? Survey.radius : tile.coverRadius
        return traits.nearestFirst ? Double.pi * r * r : tile.side * tile.side
    }

    /// Pubs a square metre, at least, round a saturated tile: from the disc
    /// its nearest-first sounding vouched for, or the cap over its area.
    func density(of tile: TileKey) -> Double {
        guard case .saturated(let n)? = states[tile] else { return 0 }
        var d = Double(n) / queryArea(tile)
        if traits.nearestFirst, let disc = vouched.first(where: { $0.centre == tile.centre }), disc.radius > 1 {
            d = max(d, Double(n) / (Double.pi * disc.radius * disc.radius))
        }
        return d
    }

    /// What the survey must still sound for the pick from `here` to stand,
    /// and then for the ring ahead.
    public func need(from here: Coordinate, now: Date) -> Need {
        // A chart's first sounding is the whole disc: one request that charts
        // the countryside outright, and in a town says how dense it is.
        if soundings == 0 { return Need(radius: nil, underfoot: [.root], firm: [], ahead: []) }
        let inner = needRadius(from: here, now: now)
        let underfoot = wanted(around: here, radius: Survey.underfoot)
        let firm = wanted(around: here, radius: inner ?? Survey.emptyFirm)
            .filter { !underfoot.contains($0) }
        let ahead = traits.ring > 0
            ? wanted(around: here, radius: (inner ?? 0) + traits.ring).filter { !firm.contains($0) && !underfoot.contains($0) }
            : []
        return Need(radius: inner, underfoot: underfoot, firm: firm, ahead: ahead)
    }

    /// How far round `here` every pub is charted: to the nearest tile that
    /// isn't, or the chart's edge. The readout's "sound for 1.2 km".
    public func soundRadius(from here: Coordinate) -> Double {
        let p = frame.point(here)
        var best = max(0, Survey.radius - p.length)
        // Squares with a sounded square inside them. A square too big to be
        // worth sounding whole is never sounded itself (`wanted` takes its
        // children), so it has to be looked inside, not called uncharted.
        var holdsSoundings: Set<TileKey> = []
        for tile in states.keys {
            var t = tile.parent
            while let k = t, holdsSoundings.insert(k).inserted { t = k.parent }
        }
        func visit(_ tile: TileKey) {
            guard tile.touchesChart, tile.distance(to: p) < best else { return }
            if isCharted(tile) { return }
            if tile.level >= Survey.finestLevel {
                best = min(best, tile.distance(to: p))
                return
            }
            if case .saturated? = states[tile] {
                tile.children.forEach(visit)
            } else if holdsSoundings.contains(tile) || vouched.contains(where: { $0.touches(tile) }) {
                tile.children.forEach(visit)
            } else {
                best = min(best, tile.distance(to: p))
            }
        }
        visit(.root)
        return best
    }

    /// Pubs charted within `radius` of `here`.
    public func count(within radius: Double, of here: Coordinate) -> Int {
        pubs.values.filter { Geo.distance(from: here, to: $0.coordinate) <= radius }.count
    }

    /// Once this chart stands firm round `here`, the pubs carried from the
    /// chart before have done their work: any still unconfirmed lie farther
    /// off than any pick depends on, so they're let go, all but `keeping`
    /// (the needle's own pub, which goes when its ground is charted). So
    /// nothing from an older survey outlives the new one's opening, unless
    /// the new one can't stand (offline, its allowance spent), when the older
    /// survey's pubs stay in use. Returns whether any went.
    @discardableResult
    public mutating func letGoOfCarried(from here: Coordinate, now: Date, keeping: String? = nil) -> Bool {
        let going = carried.filter { $0 != keeping }
        guard !going.isEmpty, soundings > 0, need(from: here, now: now).standsFirm else { return false }
        for id in going {
            pubs[id] = nil
            carried.remove(id)
        }
        return true
    }
}

/// What the survey still has to sound around a position, in the order the
/// app sounds it: underfoot always; firm before a pick resolves (the first
/// bearing, a retake, a passage thrown, a survey by hand) and after one taken
/// before the chart stood; then the ring ahead, where the source has one.
public struct Need: Hashable, Sendable {
    /// The nearest open pub's distance plus the detour allowance; nil with nothing open.
    public var radius: Double?
    /// Tiles within `Survey.underfoot` of you: a pub you walk into must be charted to be logged.
    public var underfoot: [TileKey]
    /// The rest of the tiles without which a pick can't be trusted, nearest first.
    public var firm: [TileKey]
    /// Tiles in the ring ahead.
    public var ahead: [TileKey]
    /// A pick made now would stand: nothing that could hold a better pub is uncharted.
    public var standsFirm: Bool { underfoot.isEmpty && firm.isEmpty }
    /// The next tile to sound, with a pick pending or not.
    public func next(pickPending: Bool) -> TileKey? {
        queue(pickPending: pickPending).first
    }
    /// Everything to sound, in order: underfoot; the firm disc while a pick
    /// waits (or there's no pub on the plate yet); then the ring, last, so
    /// the sounding of it can stop where the survey's reserve begins
    /// (`SurveyBudget.mayRingSound`).
    public func queue(pickPending: Bool) -> [TileKey] {
        underfoot + (pickPending ? firm : []) + ahead
    }
    /// What the plate counts: underfoot and, while a pick waits, the firm disc.
    /// The ring is sounded without a word.
    public func toCount(pickPending: Bool) -> Int {
        underfoot.count + (pickPending ? firm.count : 0)
    }
}

/// When a chart is set aside and the survey starts again from where you are.
public enum ChartPolicy {
    public enum Reason: String, Hashable, Sendable {
        /// No chart yet: the first fix.
        case first
        /// What the needle needs reaches past the chart's edge.
        case leftChart
        /// 06:00: a new night, as the logbook counts them (`ServiceRules`).
        case newNight
        /// Older than `Survey.maxAge`.
        case aged
        /// Asked for in Settings.
        case byHand
        /// The source changed.
        case newSource
        /// The survey's allowance is spent and the ground underfoot isn't
        /// charted, so an arrival there couldn't be logged: a new chart,
        /// carrying this one's pubs. Not once the night's allowance is spent.
        case spent
    }

    /// Whether to survey afresh from `here` now. A chart that would be
    /// surveyed again but can't be (offline, throttled) is kept, and said so.
    /// `budget`: the chart's, to begin another when its allowance is spent
    /// with the ground underfoot uncharted. The new chart's soundings still
    /// keep to the minute's and the night's limits, which a chart doesn't
    /// reset. Not while `soundingsOut` are still out: the last request may
    /// be the one charting the ground underfoot, and a new chart would
    /// throw its answer away.
    public static func resurvey(_ chart: Chart?, from here: Coordinate, now: Date, in zone: TimeZone, budget: SurveyBudget? = nil, soundingsOut: Int = 0) -> Reason? {
        guard let chart else { return .first }
        if ServiceRules.nightKey(chart.surveyedAt, in: zone) != ServiceRules.nightKey(now, in: zone) { return .newNight }
        if now.timeIntervalSince(chart.surveyedAt) > Survey.maxAge { return .aged }
        let p = chart.frame.point(here)
        if let r = chart.needRadius(from: here, now: now), r + chart.traits.ring < Survey.radius {
            // The disc the pick depends on, plus the ring, has to fit in the chart.
            if p.length + r + chart.traits.ring > Survey.radius { return .leftChart }
        } else if p.length > Survey.emptyDrift {
            // Nothing open, or the nearest open pub so far off that its disc
            // fits no chart: a new chart from where you stand would be this
            // one again, so it's trusted until you've drifted.
            return .leftChart
        }
        if let budget, soundingsOut == 0, chart.soundings > 0, budget.surveySpent, !budget.nightSpent,
           !chart.need(from: here, now: now).underfoot.isEmpty {
            return .spent
        }
        return nil
    }
}

/// Coming back to the compass. The needle keeps its pub while you walk; but
/// opened somewhere else, or after a long while, it takes a fresh pick from
/// where you are, as a retake does, rather than keep the pub it had.
public enum Reopening {
    /// Farther than this from where the compass last had a fix, metres.
    public static let moved = 1_000.0
    /// Away longer than this, seconds: hours and what's near have moved on.
    public static let away: TimeInterval = 30 * 60

    /// Whether the first fresh fix since the compass came back takes a fresh
    /// pick. `lastFix`: where it last had one; `awayFor`: how long the
    /// screen was away, nil if it never was.
    public static func retakes(lastFix: Coordinate?, firstFix: Coordinate, awayFor: TimeInterval?) -> Bool {
        if let awayFor, awayFor > away { return true }
        guard let lastFix else { return false }
        return Geo.distance(from: lastFix, to: firstFix) > moved
    }

    /// When the time away began, as the compass is put away at `now`. If a
    /// fresh fix came while it was open, now. If none did, the visit never
    /// saw where you are, so the time away runs on from the last visit that
    /// did (`previous`), and a glance too short for a fix can't make a long
    /// absence look short.
    public static func awaySince(_ previous: Date?, puttingAwayAt now: Date, hadFreshFix: Bool) -> Date {
        guard !hadFreshFix, let previous else { return now }
        return previous
    }
}

/// How often the survey may ask. Apple publishes no limit (developers report
/// about 50 searches a minute, unconfirmed); Google bills each request.
public struct SurveyBudget: Hashable, Sendable {
    /// Requests one chart may make, from its first sounding until it's set aside.
    public var perSurvey: Int
    public var perMinute: Int
    /// Requests a night may make, over all its charts; nil for no limit.
    public var perNight: Int?
    public private(set) var spentThisSurvey = 0
    public private(set) var spentThisNight = 0
    private var recent: [Date] = []
    private var blockedUntil: Date?
    private var backoff: TimeInterval = 60
    private var retryBackoff: TimeInterval = 30
    /// When a failed attempt is tried again; a failure before then is part of it.
    private var retryAt: Date?

    public init(perSurvey: Int, perMinute: Int, perNight: Int? = nil) {
        self.perSurvey = perSurvey
        self.perMinute = perMinute
        self.perNight = perNight
    }

    /// Apple: well under the reported limit (about 50 a minute, unconfirmed),
    /// leaving room for route requests. Counted in requests, two a sounding at most.
    public static let appleMaps = SurveyBudget(perSurvey: 80, perMinute: 24)
    /// Google: each request costs the owner money. At the list price for
    /// Nearby Search Enterprise ($35 a thousand) a night's cap is $4.20.
    public static let googlePlaces = SurveyBudget(perSurvey: 40, perMinute: 10, perNight: 120)

    public mutating func startSurvey() { spentThisSurvey = 0 }
    /// 06:00: the night's count starts again.
    public mutating func startNight() { spentThisNight = 0; spentThisSurvey = 0 }

    /// Whether `n` more requests may go now (one sounding's most). Takes
    /// them from the allowance, all or none. A sounding taken with one
    /// request may ask up to `requestsPerSounding` in all once it's answered
    /// (Apple's "bar"): room is kept in the minute for that, and for what
    /// the `soundingsOut` may still ask, so the minute's limit holds
    /// however many are out.
    public mutating func take(_ n: Int = 1, at now: Date, soundingsOut: Int = 0, requestsPerSounding: Int = 1) -> Bool {
        if let blockedUntil, now < blockedUntil { return false }
        recent.removeAll { now.timeIntervalSince($0) >= 60 }
        let owed = Self.stillToAsk(by: soundingsOut + 1, requestsPerSounding: requestsPerSounding)
        guard spentThisSurvey + n <= perSurvey, recent.count + n + owed <= perMinute else { return false }
        if let perNight, spentThisNight + n > perNight { return false }
        recent += Array(repeating: now, count: n)
        spentThisSurvey += n
        spentThisNight += n
        return true
    }

    /// Counts requests a sounding made beyond the one taken before it went
    /// (Apple's "bar"), without asking: they've been made.
    public mutating func spend(_ n: Int, at now: Date) {
        guard n > 0 else { return }
        recent += Array(repeating: now, count: n)
        spentThisSurvey += n
        spentThisNight += n
    }

    /// Gives back requests taken for a sounding that failed without costing
    /// anything (no signal; or Apple, which never bills), so a spell without
    /// signal can't spend the survey's or the night's allowance. The minute's
    /// count keeps them: they were tried.
    public mutating func refund(_ n: Int) {
        guard n > 0 else { return }
        spentThisSurvey = max(0, spentThisSurvey - n)
        spentThisNight = max(0, spentThisNight - n)
    }

    /// Whether the night's allowance is spent (Google only), so nothing more
    /// can be sounded before 06:00, whatever chart is begun.
    public var nightSpent: Bool {
        perNight.map { spentThisNight >= $0 } ?? false
    }

    /// Whether this survey's allowance is spent: its chart can sound nothing more.
    public var surveySpent: Bool { spentThisSurvey >= perSurvey }

    /// Requests this survey may still make, within the night's allowance too.
    public var requestsLeft: Int {
        let survey = max(0, perSurvey - spentThisSurvey)
        guard let perNight else { return survey }
        return min(survey, max(0, perNight - spentThisNight))
    }

    /// What `soundings` soundings, each taken with one request, may still
    /// ask once they're answered.
    static func stillToAsk(by soundings: Int, requestsPerSounding: Int) -> Int {
        max(0, soundings) * max(0, requestsPerSounding - 1)
    }

    /// Whether one more sounding of the ring ahead may go, with
    /// `soundingsOut` already out: only if, with every one of them and this
    /// one asking all it may, the survey still keeps its last
    /// `Survey.ringReserve` requests for the ground underfoot and the pick.
    public func mayRingSound(soundingsOut: Int, requestsPerSounding: Int) -> Bool {
        requestsLeft - Self.stillToAsk(by: soundingsOut, requestsPerSounding: requestsPerSounding)
            - requestsPerSounding >= Survey.ringReserve
    }

    /// When a throttled source may be asked again; nil when it isn't held back.
    /// The app schedules one check for then, rather than polling.
    public func resumesAt(after now: Date) -> Date? {
        guard let blockedUntil, blockedUntil > now else { return nil }
        return blockedUntil
    }

    /// When one more request may go: `now` if it may go now; later if it
    /// waits out a throttle or the minute's allowance; nil when this
    /// survey's or this night's allowance is spent. A survey held back by
    /// the minute's allowance has nothing else to wake it while you stand
    /// still, so the app schedules one check for then, rather than polling.
    /// `soundingsOut` and `requestsPerSounding` as for `take`, so the two agree.
    public func nextChance(after now: Date, soundingsOut: Int = 0, requestsPerSounding: Int = 1) -> Date? {
        if spentThisSurvey + 1 > perSurvey { return nil }
        if let perNight, spentThisNight + 1 > perNight { return nil }
        // Requests the minute may hold besides this one and what's owed;
        // none at all only with a minute too small for one sounding.
        let room = perMinute - 1 - Self.stillToAsk(by: soundingsOut + 1, requestsPerSounding: requestsPerSounding)
        guard room >= 0 else { return nil }
        var at = now
        if let blockedUntil, blockedUntil > at { at = blockedUntil }
        let live = recent.filter { at.timeIntervalSince($0) < 60 }.sorted()
        if live.count > room {
            // The request that has to age out before one more fits in the minute.
            at = max(at, live[live.count - room - 1].addingTimeInterval(60))
        }
        return at
    }

    /// The source said "throttled" (Apple) or 429 (Google): wait, longer
    /// each time, to ten minutes. A throttle while one is already being
    /// waited out came from a sounding sent before it (Apple's three out at
    /// once, throttled together): it's part of the same one, and neither
    /// lengthens this wait nor the next.
    public mutating func throttled(at now: Date) {
        if let blockedUntil, blockedUntil > now { return }
        blockedUntil = now.addingTimeInterval(backoff)
        backoff = min(600, backoff * 2)
    }

    /// A sounding failed some other way (no signal, a rejected key, a server
    /// error): when to try again. 30 s, doubling to five minutes, until one
    /// succeeds, so a long spell offline asks a dozen times an hour, not
    /// twice a minute. Five, not a throttle's ten: the retry is the only way
    /// to find the signal back, and someone is waiting on it. A failure
    /// while a retry is already set is part of the same attempt (Apple's
    /// three soundings out at once lose the signal together): it waits for
    /// that retry and doesn't lengthen the next wait.
    public mutating func failed(at now: Date) -> Date {
        if let retryAt, retryAt > now { return retryAt }
        let at = now.addingTimeInterval(retryBackoff)
        retryBackoff = min(300, retryBackoff * 2)
        retryAt = at
        return at
    }

    /// A survey asked for by hand, or a new key: the wait for a retry is
    /// set aside, and the next failure waits 30 s again.
    public mutating func waiveRetry() {
        retryAt = nil
        retryBackoff = 30
    }

    public mutating func succeeded() {
        backoff = 60
        retryBackoff = 30
        retryAt = nil
    }
}
