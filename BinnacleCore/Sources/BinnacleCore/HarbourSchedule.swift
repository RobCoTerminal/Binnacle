import Foundation

// When the phone talks to the harbour (docs/harbour-api.md, "Caching and
// jitter"): looks only while the scene is active and the compass or the
// harbour sheet is on screen, spread at random so phones don't ask in step,
// and backing off when the harbour doesn't answer. Nothing runs in the
// background, and nothing is asked before consent.
//
// Every function is arithmetic on the times and the random `unit` (0 ..< 1)
// it's given, so a view can call them and tests can pin them. Pass
// `Double.random(in: 0..<1)` in the app, or draw from any generator.

public enum HarbourSchedule {
    /// With crew, the next look comes 90–150 s after the last.
    public static let crewLook: ClosedRange<TimeInterval> = 90...150
    /// In Low Power Mode, 210–270 s.
    public static let crewLookLowPower: ClosedRange<TimeInterval> = 210...270
    /// After this many looks in a row with every crew member dark, crew looks
    /// slow to one per step until one of them shows (a default). Opening the
    /// compass or the sheet still looks as `looksOnOpening` says.
    public static let quietLooks = 3
    /// Without crew, one look per step, this far into it at random.
    public static let stepSpread: TimeInterval = 120
    /// Retries start here, double, and stop growing at `retryCeiling`, each ±20%.
    public static let retryFloor: TimeInterval = 30
    public static let retryCeiling: TimeInterval = 300
    public static let retrySpread = 0.2
    /// Added at random to a `Retry-After`.
    public static let retryAfterSpread: TimeInterval = 30
    /// Added at random to the end of a closed harbour, so phones that were
    /// held off until midnight UTC don't all come back in the same second.
    public static let closedSpread: TimeInterval = 300
    /// Bringing aboard in person: every 3 s for the first minute, then every
    /// 10 s, each ±0.5 s.
    public static let hailFast: TimeInterval = 3
    public static let hailSlow: TimeInterval = 10
    public static let hailFastFor: TimeInterval = 60
    public static let hailSpread: TimeInterval = 0.5
    /// A change to your state (other than going dark, which goes at once)
    /// waits this long for the next before it's written, so a switch thrown
    /// back and forth costs one write (a default).
    public static let writeCoalesce: TimeInterval = 1.5

    /// Where the app is, as far as looking goes.
    public enum Screen: Hashable, Sendable {
        /// The compass, with the plate's harbour row.
        case compass
        /// The harbour sheet.
        case sheet
        /// The riding light's stand view. It shows nothing from the server, so
        /// it never looks; lifting the phone back to the compass is an opening
        /// (`looksOnOpening`).
        case stand
        /// Anywhere else: Settings, the logbook, a keepsake.
        case elsewhere
    }

    /// Whether the phone may ask the harbour anything right now: after
    /// consent, with the scene active, on the compass or the sheet, and not
    /// while the harbour has said it's closed.
    public static func mayLook(consented: Bool, sceneActive: Bool, screen: Screen, closedUntil: Date?, now: Date) -> Bool {
        guard consented, sceneActive, screen == .compass || screen == .sheet else { return false }
        if let closedUntil, now < closedUntil { return false }
        return true
    }

    /// When the next look is due after one at `last`. With crew: 90–150 s
    /// later at random (210–270 s in Low Power Mode), until `quietLooks` looks
    /// in a row have found every crew member dark (`darkLooks`). Without crew,
    /// or with a quiet crew: a random 0–120 s into the next step.
    public static func nextLook(after last: Date, withCrew: Bool, darkLooks: Int = 0, lowPower: Bool, unit: Double) -> Date {
        let u = clampUnit(unit)
        if withCrew && darkLooks < quietLooks {
            let r = lowPower ? crewLookLowPower : crewLook
            return last.addingTimeInterval(r.lowerBound + (r.upperBound - r.lowerBound) * u)
        }
        let next = HarbourClock.stepStart(HarbourClock.seconds(last)) + HarbourClock.step
        return HarbourClock.date(next).addingTimeInterval(stepSpread * u)
    }

    /// The least time between two looks from the look loop, so it always
    /// waits between them: a guard, never the pace.
    public static let lookGap: TimeInterval = 1

    /// When the look loop looks next, after a look (or a turn with nothing to
    /// ask) at `now`: a retry's time while it's still ahead, otherwise the pace
    /// after the last look (`nextLook`). A retry whose time has passed is spent
    /// and never comes back, so a retry followed by nothing to ask can't keep
    /// the loop turning; and it's never sooner than `lookGap` from now.
    public static func nextLookDue(retryAt: Date?, lastLook: Date?, withCrew: Bool, darkLooks: Int, lowPower: Bool,
                                   unit: Double, now: Date) -> Date {
        let due: Date
        if let retryAt, retryAt > now {
            due = retryAt
        } else {
            due = nextLook(after: lastLook ?? now, withCrew: withCrew, darkLooks: darkLooks, lowPower: lowPower, unit: unit)
        }
        return max(due, now.addingTimeInterval(lookGap))
    }

    /// Whether to look on opening the compass or the sheet (or lifting the
    /// phone from the stand view): when the answer held for any plate square
    /// is from an earlier step, or there's crew to hear from and no look for a
    /// crew interval.
    public static func looksOnOpening(tallies: HarbourTallies, squares: [HarbourSquare], withCrew: Bool,
                                      lastLook: Date?, now: Date) -> Bool {
        if squares.contains(where: { tallies.isStale($0, now: now) }) { return true }
        guard withCrew else { return false }
        guard let lastLook else { return true }
        return now.timeIntervalSince(lastLook) >= crewLook.lowerBound
    }

    /// The look to send, or nil when there's nothing to ask: squares with no
    /// answer from this step (at most four), this night's crew tags, and any
    /// slots opened by link.
    public static func look(squares: [HarbourSquare], tallies: HarbourTallies, tags: [String], slots: [String],
                            now: Date) -> HarbourAPI.LookRequest? {
        let request = HarbourAPI.LookRequest(squares: tallies.squaresToAsk(squares, now: now), tags: tags, slots: slots)
        return request.isEmpty ? nil : request
    }

    /// How long to wait before retrying, after `failures` failures in a row
    /// (1 for the first): 30 s doubling to 5 minutes, each ±20% at random.
    public static func retryDelay(failures: Int, unit: Double) -> TimeInterval {
        let doublings = min(max(failures, 1) - 1, 10)
        let base = min(retryFloor * Double(1 << doublings), retryCeiling)
        return base * (1 - retrySpread + 2 * retrySpread * clampUnit(unit))
    }

    /// How long to wait after a 429: its `Retry-After`, plus 0–30 s at random.
    public static func retryDelay(retryAfter seconds: Int, unit: Double) -> TimeInterval {
        TimeInterval(max(seconds, 0)) + retryAfterSpread * clampUnit(unit)
    }

    /// When to retry after `reply`, or nil when it isn't to be retried as it
    /// stands (done, needs a token, registering or signing again first, or
    /// refused). A closed harbour comes back 0–5 minutes after the time given.
    public static func retry(after reply: HarbourReply, failures: Int, now: Date, unit: Double) -> Date? {
        switch reply {
        case .wait(let s): return now.addingTimeInterval(retryDelay(retryAfter: s, unit: unit))
        case .closed(let until): return max(until, now).addingTimeInterval(closedSpread * clampUnit(unit))
        case .noWord: return now.addingTimeInterval(retryDelay(failures: failures, unit: unit))
        case .ok, .renewToken, .register, .resign, .lapsed, .used, .refused, .upgrade: return nil
        }
    }

    /// Polls of a bring-aboard slot shown in person: 20 in the first minute
    /// and 24 in the next four.
    public static var hailPolls: Int {
        Int(hailFastFor / hailFast) + Int((TimeInterval(HarbourRules.codeLifetime) - hailFastFor) / hailSlow)
    }

    /// When the `poll`th poll (from 1) of a slot shown in person goes, in
    /// seconds after the code was shown: every 3 s for the first minute, then
    /// every 10 s, each ±0.5 s at random around its slot, so the jitter never
    /// adds up. Nil after the 44th: at most 44 polls a side in 5 minutes. A
    /// link's slot isn't polled; it rides on looks.
    public static func hailPoll(_ poll: Int, unit: Double) -> TimeInterval? {
        guard poll >= 1, poll <= hailPolls else { return nil }
        let fast = Int(hailFastFor / hailFast)
        let slot = poll <= fast ? TimeInterval(poll) * hailFast : hailFastFor + TimeInterval(poll - fast) * hailSlow
        return slot - hailSpread + 2 * hailSpread * clampUnit(unit)
    }

    /// The poll to send after poll `poll`, `elapsed` seconds after the code
    /// was shown: the first whose time is still ahead. Polls that fell due
    /// meanwhile (a slow answer, a 429's wait, or time in the background) are
    /// skipped, never sent one after another. Past the last, `hailPolls + 1`,
    /// for which `hailPoll` answers nil.
    public static func nextHailPoll(after poll: Int, elapsed: TimeInterval) -> Int {
        let fast = Int(hailFastFor / hailFast)
        var next = max(poll, 0) + 1
        while next <= hailPolls {
            let slot = next <= fast ? TimeInterval(next) * hailFast : hailFastFor + TimeInterval(next - fast) * hailSlow
            // Its earliest time, jitter and all, is still ahead.
            if slot - hailSpread > elapsed { return next }
            next += 1
        }
        return hailPolls + 1
    }

    // MARK: Tokens

    /// Whether to ask for a token before the next request: none held, one
    /// from an earlier night (nights turn at noon local), or one with under an
    /// hour left. A new token ends the previous handle on the server, so the
    /// phone sends its state again after getting one.
    public static func needsToken(expiresAt: Date?, issuedNight: String?, now: Date, in zone: TimeZone) -> Bool {
        guard let expiresAt, let issuedNight else { return true }
        if expiresAt.timeIntervalSince(now) < HarbourRules.tokenRenewal { return true }
        return issuedNight != HarbourClock.tagNight(of: now, in: zone)
    }

    @inlinable static func clampUnit(_ u: Double) -> Double {
        u.isFinite ? min(max(u, 0), 0.999_999_999) : 0.5
    }
}

/// The server's write limits, mirrored so the phone holds a write rather than
/// have it refused: 12 an hour (UTC clock hours) and 40 per handle. Going
/// dark is never held. A held write keeps only the latest state, sent when allowed.
public struct WriteBudget: Codable, Hashable, Sendable {
    /// The UTC hour of the last write, as hours since 1970.
    public private(set) var hour: Int
    public private(set) var inHour: Int
    public private(set) var total: Int

    public init() {
        hour = 0
        inHour = 0
        total = 0
    }

    static func hourIndex(_ now: Date) -> Int { HarbourClock.seconds(now) / 3600 }

    /// Whether a write may go now.
    public func allows(at now: Date) -> Bool {
        guard total < HarbourRules.writesPerHandle else { return false }
        return Self.hourIndex(now) != hour || inHour < HarbourRules.writesPerHour
    }

    /// When the next write may go: now, the next UTC hour, or nil once this
    /// handle's writes are spent (until the next token).
    public func nextAllowed(at now: Date) -> Date? {
        guard total < HarbourRules.writesPerHandle else { return nil }
        if allows(at: now) { return now }
        return HarbourClock.date((hour + 1) * 3600)
    }

    /// Counts a write that went.
    public mutating func record(at now: Date) {
        let h = Self.hourIndex(now)
        if h != hour {
            hour = h
            inHour = 0
        }
        inHour += 1
        total += 1
    }

    /// A new token is a new handle, with its own allowance.
    public mutating func newHandle() { self = WriteBudget() }
}
