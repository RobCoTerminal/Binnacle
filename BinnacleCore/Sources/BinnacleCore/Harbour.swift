import Foundation

// The harbour: the opt-in layer for going out together (docs/social.md; the
// wire contract is docs/harbour-api.md). This file holds each person's state
// and its timers, the map squares counts are read by, and the stand view's
// rule. Counts are in HarbourCounts.swift, callsigns in HarbourCallsign.swift,
// crew in HarbourCrew.swift, the wire types in HarbourAPI.swift, when to ask
// in HarbourSchedule.swift, and every word in HarbourText.swift.
//
// Everything here is a pure function of the time it's given. Readouts that a
// view may call every frame (`phase(at:)`, `ridingLight(at:)` and the like) are
// comparisons only: no calendar work and no allocation. The calendar is used
// only when a state changes.

/// The harbour's timers and limits, in one place like `ServiceRules`. The
/// owner set the riding light's 3 hours (11 December 2026); everything else is
/// a default he can change (docs/social.md, "Numbers"). Server caps are
/// mirrored here so the phone never asks for more than the server allows.
public enum HarbourRules {
    // MARK: On the phone

    /// Under way lapses after this.
    public static let underWay: TimeInterval = 45 * 60
    /// At anchor lapses after this, unless renewed near the pub.
    public static let anchored: TimeInterval = 2 * 3600
    /// An anchor is renewed near the pub only once it has less than this
    /// left: about once an hour, so a long evening costs few writes.
    public static let renewWithin: TimeInterval = 3600
    /// The riding light lowers itself after this (the owner's 3 hours).
    /// Raising it again starts a new 3 hours.
    public static let ridingLight: TimeInterval = 3 * 3600
    /// Moving on (crew only) lowers itself after this.
    public static let movingOn: TimeInterval = 30 * 60
    /// A fresh fix within this of the pub renews an anchor, metres.
    public static let renewRadius = 150.0
    /// A fresh fix farther than this plus its accuracy weighs an anchor, metres.
    public static let weighRadius = 150.0

    // MARK: Mirrored from the server

    /// The server caps under way at this from each write.
    public static let serverUnderWayCap: TimeInterval = 60 * 60
    /// The server caps at anchor at this from each write.
    public static let serverAnchoredCap: TimeInterval = 3 * 3600
    /// A token lasts this long.
    public static let tokenLifetime: TimeInterval = 14 * 3600
    /// The phone asks for a new token when the one it holds has less than this left.
    public static let tokenRenewal: TimeInterval = 3600
    /// Tokens an install may have in a UTC day.
    public static let tokensPerDay = 3
    /// Mooring writes per handle per clock hour (UTC), and in all.
    public static let writesPerHour = 12
    public static let writesPerHandle = 40
    /// Bring-aboard slots and reports per handle.
    public static let slotsPerHandle = 10
    public static let reportsPerHandle = 5

    // MARK: Sizes

    /// Crew, and so notes per write and tags per look.
    public static let maxCrew = 24
    public static let maxSquaresPerLook = 4
    public static let maxTagsPerLook = 24
    public static let maxSlotsPerLook = 2
    public static let maxNotesPerWrite = 24
    public static let maxDropTagsPerWrite = 24
    /// A sealed box, bytes.
    public static let maxBoxBytes = 400
    /// A code's slot and a link's slot, seconds.
    public static let codeLifetime = 300
    public static let linkLifetime = 900
    /// A report's text and reply address, characters.
    public static let reportTextLimit = 2000
    public static let replyToLimit = 254

    // MARK: Consent

    /// What joining agrees to, by version: the join card's facts and the
    /// Harbour terms. Raise it when they change in a way someone should
    /// agree to again; a phone that joined under an older version is put
    /// behind the join card again. 0 means not joined.
    public static let consentVersion = 1
}

// MARK: - Clock

/// Times the harbour turns on. Nights here are local time, worked out with the
/// calendar so they hold across clock changes.
public enum HarbourClock {
    /// The count step: answers change on UTC-aligned 10-minute steps.
    public static let step = 600

    /// The first 06:00 local strictly after `date` (`ServiceRules.nightEndHour`):
    /// nothing in the harbour outlasts it.
    public static func nightEnd(after date: Date, in zone: TimeZone) -> Date {
        let calendar = ServiceRules.calendar(in: zone)
        let six = DateComponents(hour: ServiceRules.nightEndHour, minute: 0, second: 0)
        return calendar.nextDate(after: date, matching: six, matchingPolicy: .nextTime)
            ?? date.addingTimeInterval(24 * 3600)
    }

    /// The night `date` belongs to, turning at 06:00 local: 01:30 on Saturday
    /// is Friday night, "2026-12-11". Callsigns are drawn per night.
    public static func night(of date: Date, in zone: TimeZone) -> String {
        dayKey(of: date, turningAt: ServiceRules.nightEndHour, in: zone)
    }

    /// The night crew tags belong to, turning at noon local, so one tag covers
    /// one whole evening and the next day's tags are new.
    public static func tagNight(of date: Date, in zone: TimeZone) -> String {
        dayKey(of: date, turningAt: 12, in: zone)
    }

    /// The calendar date of `date`, or of the day before when the local hour
    /// is earlier than `hour`.
    static func dayKey(of date: Date, turningAt hour: Int, in zone: TimeZone) -> String {
        let calendar = ServiceRules.calendar(in: zone)
        var day = date
        if calendar.component(.hour, from: date) < hour {
            day = calendar.date(byAdding: .day, value: -1, to: date) ?? date.addingTimeInterval(-24 * 3600)
        }
        let p = calendar.dateComponents([.year, .month, .day], from: day)
        return String(format: "%04d-%02d-%02d", p.year ?? 0, p.month ?? 0, p.day ?? 0)
    }

    /// Whole seconds since 1970, as the wire carries them.
    @inlinable public static func seconds(_ date: Date) -> Int {
        Int(date.timeIntervalSince1970.rounded(.down))
    }

    @inlinable public static func date(_ seconds: Int) -> Date {
        Date(timeIntervalSince1970: TimeInterval(seconds))
    }

    /// The start of the step holding `seconds`.
    @inlinable public static func stepStart(_ seconds: Int) -> Int {
        seconds - ((seconds % step) + step) % step
    }

    /// The next 00:00 UTC strictly after `date`, when Cloudflare's free-plan
    /// allowances start again.
    public static func nextUTCMidnight(after date: Date) -> Date {
        let day = 86_400.0
        return Date(timeIntervalSince1970: ((date.timeIntervalSince1970 / day).rounded(.down) + 1) * day)
    }
}

// MARK: - Map squares

/// A map square: a Web Mercator tile at zoom 12 (about 5.5 km at 56° N). Counts
/// are read by square, never by pub, so a look tells the server only an area.
/// Squares come from pubs, never from a fix: there's no public way to make one
/// from a coordinate.
public struct HarbourSquare: Hashable, Comparable, Sendable, CustomStringConvertible {
    public static let zoom = 12
    /// Tiles across the world at that zoom.
    public static let span = 1 << zoom

    public let x: Int
    public let y: Int

    public init?(x: Int, y: Int) {
        guard (0..<Self.span).contains(x), (0..<Self.span).contains(y) else { return nil }
        self.x = x
        self.y = y
    }

    /// The square a pub stands in.
    public init(pub: Pub) { self.init(pub.coordinate) }

    /// The square a harbour pub stands in.
    public init(pub: HarbourPub) { self.init(pub.coordinate) }

    init(_ c: Coordinate) {
        let n = Double(Self.span)
        let lat = min(max(c.latitude, -85.051_128_78), 85.051_128_78) * .pi / 180
        let lon = c.longitude.isFinite ? c.longitude : 0
        let fx = ((lon + 180) / 360 * n).rounded(.down)
        let fy = ((1 - log(tan(lat) + 1 / cos(lat)) / .pi) / 2 * n).rounded(.down)
        let top = Double(Self.span - 1)
        x = Int(min(max(fx.isFinite ? fx : 0, 0), top))
        y = Int(min(max(fy.isFinite ? fy : 0, 0), top))
    }

    /// The wire form, "x.y": the key a square's counts are asked for and
    /// answered under.
    public var key: String { "\(x).\(y)" }

    public init?(key: String) {
        let parts = key.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 2, parts.allSatisfy({ (1...4).contains($0.count) && $0.allSatisfy(\.isASCII) && $0.allSatisfy(\.isNumber) }),
              let x = Int(parts[0]), let y = Int(parts[1]),
              String(x) == parts[0], String(y) == parts[1] else { return nil }
        self.init(x: x, y: y)
    }

    public var description: String { key }

    public static func < (a: HarbourSquare, b: HarbourSquare) -> Bool { (a.x, a.y) < (b.x, b.y) }

    /// The squares a look asks about for the plate's pubs: each pub's square,
    /// in plate order, without repeats, at most four.
    public static func squares(for pubs: [Pub]) -> [HarbourSquare] {
        var out: [HarbourSquare] = []
        out.reserveCapacity(HarbourRules.maxSquaresPerLook)
        for pub in pubs {
            let s = HarbourSquare(pub: pub)
            if !out.contains(s) {
                out.append(s)
                if out.count == HarbourRules.maxSquaresPerLook { break }
            }
        }
        return out
    }
}

// MARK: - Your state

/// A pub as the harbour knows it: its Apple Place ID, the name to show, and
/// its coordinate (the pub's, for its map square and for crew to steer for;
/// never sent in clear).
public struct HarbourPub: Codable, Hashable, Sendable {
    /// Apple's Place ID (`MKMapItem.identifier`, iOS 18).
    public var place: String
    public var name: String
    public var coordinate: Coordinate

    public init(place: String, name: String, coordinate: Coordinate) {
        self.place = place
        self.name = name
        self.coordinate = coordinate
    }

    public var square: HarbourSquare { HarbourSquare(pub: self) }

    /// A charted pub as the harbour knows it, or nil when it has no Apple
    /// Place ID the API would take (Google's pubs, or one Apple gave none):
    /// the harbour can't count it, anchor at it or name it to crew.
    public init?(_ pub: Pub) {
        guard let place = pub.placeID, HarbourAPI.isPlaceID(place) else { return nil }
        self.init(place: place, name: pub.name, coordinate: pub.coordinate)
    }
}

/// Under way to a pub, or at anchor at one. Dark is having neither. The raw
/// values are the wire's `state`.
public enum HarbourWay: String, Codable, CaseIterable, Sendable {
    case underWay
    case anchored
}

/// Who sees you: your crew only (where everyone starts), or your crew and the
/// harbour's counts. It persists from night to night; showing doesn't.
public enum SeenBy: String, Codable, CaseIterable, Sendable {
    case crew
    case crewAndHarbour
}

/// What a fix says about where the phone is, for anchoring only. It never
/// leaves the phone: nothing built from it goes into a request.
public struct HarbourFix: Hashable, Sendable {
    public var coordinate: Coordinate
    /// Horizontal accuracy, metres; nil or negative when unknown.
    public var accuracy: Double?
    /// Taken since the compass opened and young enough (`ServiceRules.isFresh`).
    public var fresh: Bool

    public init(coordinate: Coordinate, accuracy: Double?, fresh: Bool) {
        self.coordinate = coordinate
        self.accuracy = accuracy
        self.fresh = fresh
    }

    /// Fresh and certain to `ServiceRules.arrivalAccuracy`. A stale or
    /// approximate fix can't anchor, weigh or renew.
    public var isGood: Bool {
        guard fresh, let accuracy, accuracy >= 0 else { return false }
        return accuracy <= ServiceRules.arrivalAccuracy
    }
}

/// Your showing: one state, its pub and its timers. Every time in it is
/// absolute and already capped at the night's 06:00, so reading it later
/// needs only comparisons.
public struct Mooring: Codable, Hashable, Sendable {
    public var way: HarbourWay
    public var pub: HarbourPub
    /// When this state at this pub began. A change of state or pub starts it again.
    public var since: Date
    /// When it was last set or renewed.
    public var renewedAt: Date
    /// When it lapses.
    public var expiresAt: Date
    /// When the riding light lowers itself, if it was raised. At anchor only.
    public var ridingUntil: Date?
    /// When Moving on lowers itself, if it was set.
    public var movingOnUntil: Date?

    public init(way: HarbourWay, pub: HarbourPub, since: Date, renewedAt: Date, expiresAt: Date,
                ridingUntil: Date? = nil, movingOnUntil: Date? = nil) {
        self.way = way
        self.pub = pub
        self.since = since
        self.renewedAt = renewedAt
        self.expiresAt = expiresAt
        self.ridingUntil = ridingUntil
        self.movingOnUntil = movingOnUntil
    }
}

/// Where you are in the harbour at a moment.
public enum HarbourPhase: Hashable, Sendable {
    case dark
    case underWay(HarbourPub)
    case anchored(HarbourPub)

    public var way: HarbourWay? {
        switch self {
        case .dark: return nil
        case .underWay: return .underWay
        case .anchored: return .anchored
        }
    }

    public var pub: HarbourPub? {
        switch self {
        case .dark: return nil
        case .underWay(let p), .anchored(let p): return p
        }
    }
}

/// What a fix did to an anchor.
public enum AnchorCheck: Hashable, Sendable {
    /// Nothing changed.
    case kept
    /// Renewed: lapses later now.
    case renewed
    /// Weighed: more than `HarbourRules.weighRadius` plus the fix's accuracy
    /// from the pub. You're dark.
    case weighed
}

/// Your own harbour state on this phone. A night starts dark.
public struct HarbourSelf: Codable, Hashable, Sendable {
    /// Nil while dark.
    public var mooring: Mooring?
    public var seenBy: SeenBy

    public init(mooring: Mooring? = nil, seenBy: SeenBy = .crew) {
        self.mooring = mooring
        self.seenBy = seenBy
    }

    // MARK: Readouts (comparisons only)

    /// Dark, under way or at anchor, at `now`.
    public func phase(at now: Date) -> HarbourPhase {
        guard let m = mooring, now < m.expiresAt else { return .dark }
        return m.way == .anchored ? .anchored(m.pub) : .underWay(m.pub)
    }

    /// Whether anyone can see you at `now`: the header lantern is lit.
    public func isShowing(at now: Date) -> Bool {
        guard let m = mooring else { return false }
        return now < m.expiresAt
    }

    /// When the riding light lowers itself, if it's up at `now`. It's up only
    /// at anchor, and never outlasts the anchor.
    public func ridingLight(at now: Date) -> Date? {
        guard let m = mooring, m.way == .anchored, now < m.expiresAt, let until = m.ridingUntil, now < until else { return nil }
        return until
    }

    /// When Moving on lowers itself, if it's set at `now`. Never outlasts the state.
    public func movingOn(at now: Date) -> Date? {
        guard let m = mooring, now < m.expiresAt, let until = m.movingOnUntil, now < until else { return nil }
        return min(until, m.expiresAt)
    }

    /// The same state with everything that has lapsed by `now` removed: what
    /// to save, and what a write is built from.
    public func settled(at now: Date) -> HarbourSelf {
        guard var m = mooring, now < m.expiresAt else { return HarbourSelf(mooring: nil, seenBy: seenBy) }
        if m.way != .anchored { m.ridingUntil = nil }
        if let r = m.ridingUntil, now >= r { m.ridingUntil = nil }
        if let o = m.movingOnUntil, now >= o { m.movingOnUntil = nil }
        return HarbourSelf(mooring: m, seenBy: seenBy)
    }

    // MARK: Timers

    /// Under way from `now`: 45 minutes, never past 06:00.
    public static func underWayExpiry(from now: Date, in zone: TimeZone) -> Date {
        min(now.addingTimeInterval(HarbourRules.underWay), HarbourClock.nightEnd(after: now, in: zone))
    }

    /// At anchor from `now`: 2 hours, never past 06:00.
    public static func anchoredExpiry(from now: Date, in zone: TimeZone) -> Date {
        min(now.addingTimeInterval(HarbourRules.anchored), HarbourClock.nightEnd(after: now, in: zone))
    }

    /// A riding light raised at `now`: 3 hours, never past 06:00. It also
    /// lowers with the anchor (`ridingLight(at:)`).
    public static func ridingLightExpiry(from now: Date, in zone: TimeZone) -> Date {
        min(now.addingTimeInterval(HarbourRules.ridingLight), HarbourClock.nightEnd(after: now, in: zone))
    }

    /// Moving on set at `now`: 30 minutes, never past 06:00.
    public static func movingOnExpiry(from now: Date, in zone: TimeZone) -> Date {
        min(now.addingTimeInterval(HarbourRules.movingOn), HarbourClock.nightEnd(after: now, in: zone))
    }

    /// Whether a fresh fix lets you anchor at `pub`: the logbook's arrival
    /// gate (`ServiceRules.arrivalRadius` and `arrivalAccuracy`).
    public static func canAnchor(at pub: HarbourPub, fix: HarbourFix) -> Bool {
        fix.isGood && Geo.distance(from: fix.coordinate, to: pub.coordinate) <= ServiceRules.arrivalRadius
    }

    // MARK: Changes

    /// Under way to `pub`: the switch's middle position, bound for the plate's
    /// pub. 45 minutes from now. From anchor, this weighs it.
    public mutating func setUnderWay(to pub: HarbourPub, now: Date, in zone: TimeZone) {
        mooring = Mooring(way: .underWay, pub: pub, since: now, renewedAt: now,
                          expiresAt: Self.underWayExpiry(from: now, in: zone))
    }

    /// Drop anchor at `pub`, if the fix passes the arrival gate. At anchor
    /// there already, it renews and keeps the riding light. Returns false,
    /// changing nothing, when refused.
    @discardableResult
    public mutating func dropAnchor(at pub: HarbourPub, fix: HarbourFix, now: Date, in zone: TimeZone) -> Bool {
        guard Self.canAnchor(at: pub, fix: fix) else { return false }
        let expiry = Self.anchoredExpiry(from: now, in: zone)
        if case .anchored(let here) = phase(at: now), here.place == pub.place, var m = mooring {
            m.renewedAt = now
            m.expiresAt = expiry
            mooring = m
        } else {
            mooring = Mooring(way: .anchored, pub: pub, since: now, renewedAt: now, expiresAt: expiry)
        }
        return true
    }

    /// Weigh anchor, Go dark now, or the switch's Dark: you're dark, with
    /// every light lowered. Seen by is kept.
    public mutating func goDark() {
        mooring = nil
    }

    /// Raise the riding light: at anchor only. It lowers itself 3 hours from
    /// now. Raising it while it's up changes nothing, as on the server; lower
    /// it and raise it again to start a new 3 hours.
    @discardableResult
    public mutating func raiseRidingLight(now: Date, in zone: TimeZone) -> Bool {
        guard case .anchored = phase(at: now), var m = mooring else { return false }
        if ridingLight(at: now) == nil {
            m.ridingUntil = Self.ridingLightExpiry(from: now, in: zone)
            mooring = m
        }
        return true
    }

    public mutating func lowerRidingLight() {
        mooring?.ridingUntil = nil
    }

    /// Set or clear Moving on: crew only, while under way or at anchor.
    @discardableResult
    public mutating func setMovingOn(_ on: Bool, now: Date, in zone: TimeZone) -> Bool {
        guard isShowing(at: now), var m = mooring else { return false }
        m.movingOnUntil = on ? Self.movingOnExpiry(from: now, in: zone) : nil
        mooring = m
        return true
    }

    /// What a fix does to an anchor, on opening the app or while it's open
    /// near the pub. A fresh, certain fix farther than 150 m plus its accuracy
    /// weighs it; one within 150 m renews it once it has under an hour left,
    /// unless 06:00 leaves nothing to add. A stale or approximate fix does
    /// nothing, and nothing changes under way.
    @discardableResult
    public mutating func check(_ fix: HarbourFix, now: Date, in zone: TimeZone) -> AnchorCheck {
        guard case .anchored(let pub) = phase(at: now), var m = mooring, fix.isGood, let accuracy = fix.accuracy else { return .kept }
        let d = Geo.distance(from: fix.coordinate, to: pub.coordinate)
        if d > HarbourRules.weighRadius + accuracy {
            mooring = nil
            return .weighed
        }
        guard d <= HarbourRules.renewRadius, m.expiresAt.timeIntervalSince(now) < HarbourRules.renewWithin else { return .kept }
        let expiry = Self.anchoredExpiry(from: now, in: zone)
        guard expiry > m.expiresAt else { return .kept }
        m.renewedAt = now
        m.expiresAt = expiry
        mooring = m
        return .renewed
    }
}

// MARK: - The stand view

/// The riding light's stand view: the phone face up and still on the table
/// shows the compass with its lamp turned up, so people who come in can find
/// the table. Feed it Core Motion's gravity (device space, in g, pointing
/// down: face up reads (0, 0, -1)) and user acceleration's length (g) from
/// the display link. A struct with two stored values, no allocation.
public struct HarbourStand: Hashable, Sendable {
    /// Face up and still this long before the view shows (a default).
    public static let settle: TimeInterval = 3
    /// Face up means within this of flat, degrees; it ends past `liftTilt`.
    public static let flatTilt = 12.0
    public static let liftTilt = 25.0
    /// Still means user acceleration under this, g; more than `liftShake` ends it.
    public static let stillShake = 0.04
    public static let liftShake = 0.15
    /// The cosines of `flatTilt` and `liftTilt`, worked out once, so `feed`
    /// compares gravity's z with them instead of taking an arccosine every
    /// frame. Cosine falls as the tilt grows, so the comparisons turn round.
    static let flatCosine = cos(flatTilt * .pi / 180)
    static let liftCosine = cos(liftTilt * .pi / 180)
    /// The binnacle lamp while the stand view shows, on `Lighting.lamp`'s
    /// scale (1 is the lamp at night): turned up so the compass glows on the
    /// table. A default, to be tuned from the stand view's CI shot.
    public static let lampLevel = 1.5

    /// When the phone came to rest face up, if it's resting.
    public private(set) var restingSince: Date?
    /// Whether the stand view is showing.
    public private(set) var isShowing = false

    public init() {}

    /// Tilt from face up, degrees: 0 flat on its back, 90 upright, 180 face down.
    public static func tilt(gravity: Vector3) -> Double {
        let l = gravity.length
        guard l > 1e-6 else { return 90 }
        return acos(min(max(-gravity.z / l, -1), 1)) * 180 / .pi
    }

    /// Feed one sample. Returns whether the stand view shows. It shows only
    /// while `ridingLightUp` and `sceneActive`, after the phone has lain face
    /// up and still for `settle` seconds; lifting it (a tilt past `liftTilt`
    /// or a jolt past `liftShake`) returns to the compass at once.
    @discardableResult
    public mutating func feed(gravity: Vector3, shake: Double, at now: Date, ridingLightUp: Bool, sceneActive: Bool) -> Bool {
        guard ridingLightUp, sceneActive else {
            restingSince = nil
            isShowing = false
            return false
        }
        // The cosine of the tilt, as `tilt(gravity:)` reads it: comparisons
        // only, with no arccosine.
        let l = gravity.length
        let up = l > 1e-6 ? -gravity.z / l : 0
        if isShowing {
            if up < Self.liftCosine || shake > Self.liftShake {
                isShowing = false
                restingSince = nil
            }
            return isShowing
        }
        if up >= Self.flatCosine && shake <= Self.stillShake {
            let since = restingSince ?? now
            restingSince = since
            isShowing = now.timeIntervalSince(since) >= Self.settle
        } else {
            restingSince = nil
        }
        return isShowing
    }

    /// Whether the screen is kept awake: only in the stand view, and never
    /// past the riding light's lowering.
    public static func keepsScreenAwake(inStandView: Bool, now: Date, ridingLightLowers: Date?) -> Bool {
        guard inStandView, let lowers = ridingLightLowers else { return false }
        return now < lowers
    }
}
