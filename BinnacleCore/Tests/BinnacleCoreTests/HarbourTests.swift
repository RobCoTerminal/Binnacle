import XCTest
@testable import BinnacleCore

/// Shared fixtures for the harbour's tests.
enum HarbourFixtures {
    static let london = TimeZone(identifier: "Europe/London")!

    static func local(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int = 0, _ s: Int = 0, in zone: TimeZone = london) -> Date {
        ServiceRules.calendar(in: zone).date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi, second: s))!
    }

    static func hour(_ date: Date, in zone: TimeZone = london) -> Int {
        ServiceRules.calendar(in: zone).component(.hour, from: date)
    }

    static let lantern = HarbourPub(place: "I63802885C8189B2B", name: "The Ship's Lantern",
                                    coordinate: Coordinate(latitude: 55.976_10, longitude: -3.170_20))
    static let customs = HarbourPub(place: "I5F1E0A7C2B9D4411", name: "The Old Customs House",
                                    coordinate: Coordinate(latitude: 55.977_40, longitude: -3.175_90))

    /// A point `metres` north of a pub.
    static func north(of pub: HarbourPub, _ metres: Double) -> Coordinate {
        Coordinate(latitude: pub.coordinate.latitude + metres / 111_195, longitude: pub.coordinate.longitude)
    }

    static func fix(_ metres: Double, from pub: HarbourPub = lantern, accuracy: Double? = 10, fresh: Bool = true) -> HarbourFix {
        HarbourFix(coordinate: north(of: pub, metres), accuracy: accuracy, fresh: fresh)
    }

    static func pub(_ id: String, _ lat: Double, _ lon: Double) -> Pub {
        Pub(id: id, name: id, coordinate: Coordinate(latitude: lat, longitude: lon), source: .appleMaps)
    }
}

final class HarbourClockTests: XCTestCase {
    typealias F = HarbourFixtures

    func testTheNightEndsAtTheNextSixLocal() {
        XCTAssertEqual(HarbourClock.nightEnd(after: F.local(2026, 12, 11, 23), in: F.london), F.local(2026, 12, 12, 6))
        XCTAssertEqual(HarbourClock.nightEnd(after: F.local(2026, 12, 12, 1, 30), in: F.london), F.local(2026, 12, 12, 6))
        XCTAssertEqual(HarbourClock.nightEnd(after: F.local(2026, 12, 12, 5, 59, 59), in: F.london), F.local(2026, 12, 12, 6))
        // At 06:00 the night has just ended, so the next one ends tomorrow.
        XCTAssertEqual(HarbourClock.nightEnd(after: F.local(2026, 12, 12, 6), in: F.london), F.local(2026, 12, 13, 6))
    }

    func testTheNightEndsAtSixAcrossBothUKClockChanges() {
        // Sunday 29 March 2026: 01:00 GMT becomes 02:00 BST.
        let spring = HarbourClock.nightEnd(after: F.local(2026, 3, 28, 23), in: F.london)
        XCTAssertEqual(F.hour(spring), 6)
        XCTAssertEqual(spring.timeIntervalSince(F.local(2026, 3, 28, 23)), 6 * 3600, "an hour shorter")
        // Sunday 25 October 2026: 02:00 BST becomes 01:00 GMT.
        let autumn = HarbourClock.nightEnd(after: F.local(2026, 10, 24, 23), in: F.london)
        XCTAssertEqual(F.hour(autumn), 6)
        XCTAssertEqual(autumn.timeIntervalSince(F.local(2026, 10, 24, 23)), 8 * 3600, "an hour longer")
    }

    func testTheNightEndsAtSixLocalInOtherZones() {
        // New York (clocks change 8 March and 1 November 2026) and Sydney
        // (5 April and 4 October 2026, the southern summer the other way).
        for (zone, changes) in [("America/New_York", [(3, 7), (10, 31)]), ("Australia/Sydney", [(4, 4), (10, 3)])] {
            let tz = TimeZone(identifier: zone)!
            for (month, day) in changes {
                let evening = F.local(2026, month, day, 23, in: tz)
                let end = HarbourClock.nightEnd(after: evening, in: tz)
                XCTAssertEqual(F.hour(end, in: tz), 6, "\(zone) \(month)/\(day)")
                XCTAssertNotEqual(end.timeIntervalSince(evening), 7 * 3600, "\(zone) \(month)/\(day): the clocks changed that night")
                XCTAssertEqual(HarbourClock.night(of: end.addingTimeInterval(-1), in: tz), String(format: "2026-%02d-%02d", month, day))
                XCTAssertLessThanOrEqual(HarbourSelf.anchoredExpiry(from: end.addingTimeInterval(-1800), in: tz), end)
            }
            XCTAssertEqual(HarbourClock.tagNight(of: F.local(2026, 12, 12, 11, 59, in: tz), in: tz), "2026-12-11")
            XCTAssertEqual(HarbourClock.tagNight(of: F.local(2026, 12, 12, 12, in: tz), in: tz), "2026-12-12")
        }
    }

    func testNightsTurnAtSixAndTagNightsAtNoonLocal() {
        XCTAssertEqual(HarbourClock.night(of: F.local(2026, 12, 12, 1, 30), in: F.london), "2026-12-11")
        XCTAssertEqual(HarbourClock.night(of: F.local(2026, 12, 12, 6), in: F.london), "2026-12-12")
        // The hour after six on the spring morning, and the hour before it on the autumn one.
        XCTAssertEqual(HarbourClock.night(of: F.local(2026, 3, 29, 6, 30), in: F.london), "2026-03-29")
        XCTAssertEqual(HarbourClock.night(of: F.local(2026, 10, 25, 5, 30), in: F.london), "2026-10-24")
        XCTAssertEqual(HarbourClock.tagNight(of: F.local(2026, 12, 12, 11, 59), in: F.london), "2026-12-11")
        XCTAssertEqual(HarbourClock.tagNight(of: F.local(2026, 12, 12, 12), in: F.london), "2026-12-12")
        XCTAssertEqual(HarbourClock.tagNight(of: F.local(2026, 12, 12, 2), in: F.london), "2026-12-11")
        // One tag night covers the whole evening.
        XCTAssertEqual(HarbourClock.tagNight(of: F.local(2026, 12, 11, 18), in: F.london),
                       HarbourClock.tagNight(of: F.local(2026, 12, 12, 5), in: F.london))
    }

    func testStepsAreUTCAlignedTenMinutes() {
        let t = 1_765_484_400
        XCTAssertEqual(t % 600, 0)
        XCTAssertEqual(HarbourClock.stepStart(t), t)
        XCTAssertEqual(HarbourClock.stepStart(t + 599), t)
        XCTAssertEqual(HarbourClock.stepStart(t + 600), t + 600)
        XCTAssertEqual(HarbourClock.seconds(Date(timeIntervalSince1970: 12.9)), 12)
        XCTAssertEqual(HarbourClock.nextUTCMidnight(after: Date(timeIntervalSince1970: 86_400 * 3 + 5)),
                       Date(timeIntervalSince1970: 86_400 * 4))
        XCTAssertEqual(HarbourClock.nextUTCMidnight(after: Date(timeIntervalSince1970: 86_400 * 3)),
                       Date(timeIntervalSince1970: 86_400 * 4))
    }
}

final class HarbourStateTests: XCTestCase {
    typealias F = HarbourFixtures

    func testANightStartsDarkAndSeenByCrewOnly() {
        let me = HarbourSelf()
        XCTAssertEqual(me.phase(at: Date()), .dark)
        XCTAssertEqual(me.seenBy, .crew)
        XCTAssertFalse(me.isShowing(at: Date()))
        XCTAssertNil(me.ridingLight(at: Date()))
    }

    func testUnderWayLastsFortyFiveMinutes() {
        let now = F.local(2026, 12, 11, 20)
        var me = HarbourSelf()
        me.setUnderWay(to: F.lantern, now: now, in: F.london)
        XCTAssertEqual(me.phase(at: now), .underWay(F.lantern))
        XCTAssertEqual(me.phase(at: now.addingTimeInterval(45 * 60 - 1)), .underWay(F.lantern))
        XCTAssertEqual(me.phase(at: now.addingTimeInterval(45 * 60)), .dark)
        XCTAssertFalse(me.raiseRidingLight(now: now, in: F.london), "the riding light is at anchor only")
        XCTAssertEqual(me.check(F.fix(5_000), now: now, in: F.london), .kept, "fixes don't change under way")
        XCTAssertEqual(me.phase(at: now), .underWay(F.lantern))
    }

    func testAnchoringNeedsTheArrivalGate() {
        let now = F.local(2026, 12, 11, 20)
        var me = HarbourSelf()
        XCTAssertFalse(me.dropAnchor(at: F.lantern, fix: F.fix(61), now: now, in: F.london), "beyond 60 m")
        XCTAssertFalse(me.dropAnchor(at: F.lantern, fix: F.fix(10, fresh: false), now: now, in: F.london), "stale")
        XCTAssertFalse(me.dropAnchor(at: F.lantern, fix: F.fix(10, accuracy: 66), now: now, in: F.london), "uncertain")
        XCTAssertFalse(me.dropAnchor(at: F.lantern, fix: F.fix(10, accuracy: 3_000), now: now, in: F.london), "approximate")
        XCTAssertFalse(me.dropAnchor(at: F.lantern, fix: F.fix(10, accuracy: nil), now: now, in: F.london), "no accuracy")
        XCTAssertEqual(me.phase(at: now), .dark)
        XCTAssertTrue(me.dropAnchor(at: F.lantern, fix: F.fix(59), now: now, in: F.london))
        XCTAssertEqual(me.phase(at: now.addingTimeInterval(2 * 3600 - 1)), .anchored(F.lantern))
        XCTAssertEqual(me.phase(at: now.addingTimeInterval(2 * 3600)), .dark, "two hours, unless renewed")
    }

    func testTheRidingLightLowersItselfAfterThreeHours() {
        let now = F.local(2026, 12, 11, 20)
        var me = HarbourSelf()
        me.dropAnchor(at: F.lantern, fix: F.fix(5), now: now, in: F.london)
        XCTAssertTrue(me.raiseRidingLight(now: now, in: F.london))
        // Renewed near the pub once it has under an hour left, so the anchor outlasts the light.
        for t in [3660.0, 7320] {
            XCTAssertEqual(me.check(F.fix(20), now: now.addingTimeInterval(t), in: F.london), .renewed)
        }
        XCTAssertEqual(me.ridingLight(at: now.addingTimeInterval(3 * 3600 - 1)), now.addingTimeInterval(3 * 3600))
        XCTAssertNil(me.ridingLight(at: now.addingTimeInterval(3 * 3600)), "the owner's 3 hours")
        XCTAssertEqual(me.phase(at: now.addingTimeInterval(3 * 3600)), .anchored(F.lantern), "the anchor stays")
    }

    func testRaisingAgainOnlyRestartsOnceLowered() {
        let now = F.local(2026, 12, 11, 20)
        var me = HarbourSelf()
        me.dropAnchor(at: F.lantern, fix: F.fix(5), now: now, in: F.london)
        me.raiseRidingLight(now: now, in: F.london)
        me.raiseRidingLight(now: now.addingTimeInterval(1800), in: F.london)
        XCTAssertEqual(me.mooring?.ridingUntil, now.addingTimeInterval(3 * 3600), "raising while up changes nothing")
        me.lowerRidingLight()
        XCTAssertNil(me.ridingLight(at: now.addingTimeInterval(1800)))
        me.raiseRidingLight(now: now.addingTimeInterval(3600), in: F.london)
        XCTAssertEqual(me.mooring?.ridingUntil, now.addingTimeInterval(4 * 3600), "a new 3 hours")
    }

    func testTheRidingLightNeverOutlastsTheAnchor() {
        let now = F.local(2026, 12, 11, 20)
        var me = HarbourSelf()
        me.dropAnchor(at: F.lantern, fix: F.fix(5), now: now, in: F.london)
        me.raiseRidingLight(now: now, in: F.london)
        XCTAssertNotNil(me.ridingLight(at: now.addingTimeInterval(2 * 3600 - 1)))
        XCTAssertNil(me.ridingLight(at: now.addingTimeInterval(2 * 3600)), "the anchor lapsed first")
        me.goDark()
        XCTAssertNil(me.ridingLight(at: now))
    }

    func testMovingOnLastsThirtyMinutesAndNeverOutlastsTheState() {
        let now = F.local(2026, 12, 11, 20)
        var me = HarbourSelf()
        XCTAssertFalse(me.setMovingOn(true, now: now, in: F.london), "dark")
        me.dropAnchor(at: F.lantern, fix: F.fix(5), now: now, in: F.london)
        XCTAssertTrue(me.setMovingOn(true, now: now, in: F.london))
        XCTAssertEqual(me.movingOn(at: now.addingTimeInterval(1799)), now.addingTimeInterval(1800))
        XCTAssertNil(me.movingOn(at: now.addingTimeInterval(1800)))
        me.setUnderWay(to: F.customs, now: now.addingTimeInterval(60), in: F.london)
        XCTAssertNil(me.movingOn(at: now.addingTimeInterval(120)), "a new state lowers it")
        me.setMovingOn(true, now: now.addingTimeInterval(44 * 60), in: F.london)
        XCTAssertEqual(me.movingOn(at: now.addingTimeInterval(45 * 60)), now.addingTimeInterval(46 * 60), "capped by under way")
        XCTAssertNil(me.movingOn(at: now.addingTimeInterval(46 * 60)))
    }

    func testUnderWayFromAnchorWeighsAndLowersTheLights() {
        let now = F.local(2026, 12, 11, 20)
        var me = HarbourSelf()
        me.dropAnchor(at: F.lantern, fix: F.fix(5), now: now, in: F.london)
        me.raiseRidingLight(now: now, in: F.london)
        me.setUnderWay(to: F.customs, now: now.addingTimeInterval(600), in: F.london)
        XCTAssertEqual(me.phase(at: now.addingTimeInterval(601)), .underWay(F.customs))
        XCTAssertNil(me.mooring?.ridingUntil)
    }

    func testDroppingAnchorAgainRenewsAndKeepsTheLight() {
        let now = F.local(2026, 12, 11, 20)
        var me = HarbourSelf()
        me.dropAnchor(at: F.lantern, fix: F.fix(5), now: now, in: F.london)
        me.raiseRidingLight(now: now, in: F.london)
        me.dropAnchor(at: F.lantern, fix: F.fix(5), now: now.addingTimeInterval(600), in: F.london)
        XCTAssertEqual(me.mooring?.since, now)
        XCTAssertEqual(me.mooring?.expiresAt, now.addingTimeInterval(600 + 2 * 3600))
        XCTAssertNotNil(me.mooring?.ridingUntil)
        me.dropAnchor(at: F.customs, fix: F.fix(5, from: F.customs), now: now.addingTimeInterval(1200), in: F.london)
        XCTAssertEqual(me.mooring?.since, now.addingTimeInterval(1200))
        XCTAssertNil(me.mooring?.ridingUntil, "a new pub, a new anchor")
    }

    func testAFreshFixWeighsOrRenews() {
        let now = F.local(2026, 12, 11, 20)
        var me = HarbourSelf()
        me.dropAnchor(at: F.lantern, fix: F.fix(5), now: now, in: F.london)
        XCTAssertEqual(me.check(F.fix(20), now: now.addingTimeInterval(60 * 60), in: F.london), .kept, "an hour left: too soon to renew")
        XCTAssertEqual(me.check(F.fix(155, accuracy: 10), now: now.addingTimeInterval(60), in: F.london), .kept,
                       "within 150 m plus the fix's accuracy")
        XCTAssertEqual(me.check(F.fix(400, fresh: false), now: now.addingTimeInterval(60), in: F.london), .kept, "stale")
        XCTAssertEqual(me.check(F.fix(400, accuracy: 3_000), now: now.addingTimeInterval(60), in: F.london), .kept,
                       "approximate")
        XCTAssertEqual(me.check(F.fix(20), now: now.addingTimeInterval(61 * 60), in: F.london), .renewed)
        XCTAssertEqual(me.mooring?.expiresAt, now.addingTimeInterval(61 * 60 + 2 * 3600))
        XCTAssertEqual(me.check(F.fix(20), now: now.addingTimeInterval(62 * 60), in: F.london), .kept, "just renewed")
        XCTAssertEqual(me.check(F.fix(161, accuracy: 10), now: now.addingTimeInterval(63 * 60), in: F.london), .weighed)
        XCTAssertEqual(me.phase(at: now.addingTimeInterval(63 * 60)), .dark)
    }

    func testAnEveningAtThePubRenewsAboutHourly() {
        // Three hours at the table with the stand view up, a good fix every
        // five minutes: each renewal is a write, so few of them.
        let now = F.local(2026, 12, 11, 20)
        var me = HarbourSelf()
        me.dropAnchor(at: F.lantern, fix: F.fix(5), now: now, in: F.london)
        var renewals = 0
        for minute in stride(from: 5, through: 180, by: 5) {
            if me.check(F.fix(20), now: now.addingTimeInterval(Double(minute) * 60), in: F.london) == .renewed { renewals += 1 }
            XCTAssertEqual(me.phase(at: now.addingTimeInterval(Double(minute) * 60)), .anchored(F.lantern))
        }
        XCTAssertEqual(renewals, 2)
    }

    func testNothingOutlastsSixLocal() {
        let late = F.local(2026, 12, 12, 4, 30)
        var me = HarbourSelf()
        me.dropAnchor(at: F.lantern, fix: F.fix(5), now: late, in: F.london)
        me.raiseRidingLight(now: late, in: F.london)
        me.setMovingOn(true, now: F.local(2026, 12, 12, 5, 45), in: F.london)
        let six = F.local(2026, 12, 12, 6)
        XCTAssertEqual(me.mooring?.expiresAt, six)
        XCTAssertEqual(me.mooring?.ridingUntil, six)
        XCTAssertEqual(me.mooring?.movingOnUntil, six)
        XCTAssertEqual(me.check(F.fix(5), now: F.local(2026, 12, 12, 5, 10), in: F.london), .kept,
                       "06:00 leaves nothing to renew, so nothing is written")
        XCTAssertEqual(me.mooring?.expiresAt, six)
        XCTAssertEqual(me.phase(at: six), .dark)
        let settled = me.settled(at: six)
        XCTAssertNil(settled.mooring)
        XCTAssertEqual(settled.seenBy, me.seenBy, "Seen by persists")
    }

    func testEveryTimerStopsAtSixThroughTheYear() {
        // Every 101 minutes for a year, so both clock changes and every hour are
        // crossed, in London and in two zones whose clocks change on other days.
        for tz in [F.london, TimeZone(identifier: "America/New_York")!, TimeZone(identifier: "Australia/Sydney")!] {
            var t = F.local(2026, 1, 1, 0, in: tz)
            while t < F.local(2027, 1, 1, 0, in: tz) {
                let end = HarbourClock.nightEnd(after: t, in: tz)
                XCTAssertEqual(F.hour(end, in: tz), 6)
                XCTAssertGreaterThan(end, t)
                XCTAssertLessThanOrEqual(end.timeIntervalSince(t), 25 * 3600)
                for expiry in [HarbourSelf.underWayExpiry(from: t, in: tz), HarbourSelf.anchoredExpiry(from: t, in: tz),
                               HarbourSelf.ridingLightExpiry(from: t, in: tz), HarbourSelf.movingOnExpiry(from: t, in: tz)] {
                    XCTAssertLessThanOrEqual(expiry, end)
                    XCTAssertGreaterThan(expiry, t)
                }
                t.addTimeInterval(101 * 60)
            }
        }
    }

    func testTheTimersMatchTheSpec() {
        XCTAssertEqual(HarbourRules.ridingLight, 3 * 3600, "the owner's 3 hours")
        XCTAssertEqual(HarbourRules.underWay, 45 * 60)
        XCTAssertEqual(HarbourRules.anchored, 2 * 3600)
        XCTAssertEqual(HarbourRules.renewWithin, 3600)
        XCTAssertEqual(HarbourRules.movingOn, 30 * 60)
        XCTAssertLessThan(HarbourRules.underWay, HarbourRules.serverUnderWayCap)
        XCTAssertLessThan(HarbourRules.anchored, HarbourRules.serverAnchoredCap)
        XCTAssertLessThanOrEqual(HarbourRules.ridingLight, HarbourRules.serverAnchoredCap)
    }

    func testSettledDropsWhatHasLapsed() {
        let now = F.local(2026, 12, 11, 20)
        var me = HarbourSelf(seenBy: .crewAndHarbour)
        me.dropAnchor(at: F.lantern, fix: F.fix(5), now: now, in: F.london)
        me.raiseRidingLight(now: now, in: F.london)
        me.setMovingOn(true, now: now, in: F.london)
        let later = me.settled(at: now.addingTimeInterval(1800))
        XCTAssertNil(later.mooring?.movingOnUntil)
        XCTAssertNotNil(later.mooring?.ridingUntil)
        XCTAssertEqual(later.seenBy, .crewAndHarbour)
    }

    func testStateRoundTripsThroughJSON() throws {
        let now = F.local(2026, 12, 11, 20)
        var me = HarbourSelf(seenBy: .crewAndHarbour)
        me.dropAnchor(at: F.lantern, fix: F.fix(5), now: now, in: F.london)
        me.raiseRidingLight(now: now, in: F.london)
        let back = try JSONDecoder().decode(HarbourSelf.self, from: JSONEncoder().encode(me))
        XCTAssertEqual(back, me)
    }
}

final class HarbourSquareTests: XCTestCase {
    typealias F = HarbourFixtures

    func testSquaresAreWebMercatorZoomTwelve() {
        // OpenStreetMap's tile 12/2046/1362 holds central London.
        XCTAssertEqual(HarbourSquare(pub: F.pub("london", 51.5074, -0.1278)).key, "2046.1362")
        XCTAssertEqual(HarbourSquare(pub: F.pub("origin", 0, 0)).key, "2048.2048")
        XCTAssertEqual(HarbourSquare(pub: F.pub("leith", 55.9761, -3.1702)).key, "2011.1275")
        XCTAssertEqual(HarbourSquare(pub: F.pub("edinburgh", 55.9533, -3.1883)).key, "2011.1276")
        XCTAssertEqual(HarbourSquare(pub: F.pub("north", 89, 179.9999)).key, "4095.0")
        XCTAssertEqual(HarbourSquare(pub: F.pub("south", -89, -180)).key, "0.4095")
        XCTAssertEqual(HarbourSquare(pub: F.pub("east", 0, 180)).x, 4095, "the antimeridian stays on the map")
        XCTAssertEqual(HarbourSquare(pub: F.pub("nan", .nan, .nan)).key, "2048.0", "never out of range")
        XCTAssertEqual(F.lantern.square, HarbourSquare(pub: F.pub("leith", 55.9761, -3.1702)))
    }

    func testKeysRoundTripAndRejectJunk() {
        XCTAssertEqual(HarbourSquare(key: "2025.1268"), HarbourSquare(x: 2025, y: 1268))
        XCTAssertEqual(HarbourSquare(key: "0.4095")?.key, "0.4095")
        for bad in ["", "1", "1.2.3", "4096.1", "1.4096", "-1.2", "01.2", "a.b", " 1.2", "1.2 ", "1..2", "١.٢", "+1.2"] {
            XCTAssertNil(HarbourSquare(key: bad), bad)
        }
        XCTAssertNil(HarbourSquare(x: -1, y: 0))
    }

    func testALookAsksForAtMostFourSquaresInPlateOrder() {
        let pubs = [F.pub("a", 55.9761, -3.1702), F.pub("b", 55.9762, -3.1703), F.pub("c", 56.5, -3.0),
                    F.pub("d", 57.0, -4.0), F.pub("e", 58.0, -5.0), F.pub("f", 59.0, -6.0)]
        let squares = HarbourSquare.squares(for: pubs)
        XCTAssertEqual(squares.count, 4)
        XCTAssertEqual(squares.first, HarbourSquare(pub: pubs[0]))
        XCTAssertEqual(Set(squares).count, 4)
        XCTAssertFalse(squares.contains(HarbourSquare(pub: pubs[5])))
        XCTAssertEqual(HarbourSquare.squares(for: []), [])
    }
}

final class HarbourStandTests: XCTestCase {
    let flat = Vector3(0, 0, -1)
    let t0 = Date(timeIntervalSince1970: 1_765_484_400)

    func feed(_ stand: inout HarbourStand, _ g: Vector3, shake: Double = 0, at s: TimeInterval, up: Bool = true, active: Bool = true) -> Bool {
        stand.feed(gravity: g, shake: shake, at: t0.addingTimeInterval(s), ridingLightUp: up, sceneActive: active)
    }

    func testFaceUpAndStillForThreeSecondsShowsIt() {
        var stand = HarbourStand()
        XCTAssertFalse(feed(&stand, flat, at: 0))
        XCTAssertFalse(feed(&stand, flat, at: 2.9))
        XCTAssertTrue(feed(&stand, flat, at: 3))
        XCTAssertTrue(feed(&stand, Vector3(0.2, 0, -0.98), at: 4), "a slight lean on an uneven table holds")
        XCTAssertFalse(feed(&stand, Vector3(0, -0.6, -0.8), at: 5), "picked up")
        XCTAssertFalse(feed(&stand, flat, at: 6), "and it needs another 3 s")
        XCTAssertTrue(feed(&stand, flat, at: 9))
        XCTAssertFalse(feed(&stand, flat, shake: 0.3, at: 9.1), "a jolt ends it")
    }

    func testMovementRestartsTheWait() {
        var stand = HarbourStand()
        _ = feed(&stand, flat, at: 0)
        _ = feed(&stand, flat, shake: 0.1, at: 2)
        XCTAssertFalse(feed(&stand, flat, at: 3.5))
        XCTAssertFalse(feed(&stand, flat, at: 6.4), "3 s from the last movement, not the first rest")
        XCTAssertTrue(feed(&stand, flat, at: 6.5))
    }

    func testOnlyWithTheRidingLightUpAndTheSceneActive() {
        var stand = HarbourStand()
        XCTAssertFalse(feed(&stand, flat, at: 0, up: false))
        XCTAssertFalse(feed(&stand, flat, at: 10, up: false))
        _ = feed(&stand, flat, at: 10)
        XCTAssertTrue(feed(&stand, flat, at: 13))
        XCTAssertFalse(feed(&stand, flat, at: 14, active: false))
        XCTAssertFalse(feed(&stand, flat, at: 15, up: false), "the light lowered itself")
        XCTAssertFalse(feed(&stand, Vector3(0, 0, 1), at: 30), "face down isn't face up")
        XCTAssertFalse(feed(&stand, Vector3(0, 0, 1), at: 40))
    }

    func testTheScreenStaysAwakeOnlyThereAndNeverPastTheLight() {
        let lowers = t0.addingTimeInterval(3 * 3600)
        XCTAssertTrue(HarbourStand.keepsScreenAwake(inStandView: true, now: t0, ridingLightLowers: lowers))
        XCTAssertFalse(HarbourStand.keepsScreenAwake(inStandView: true, now: lowers, ridingLightLowers: lowers))
        XCTAssertFalse(HarbourStand.keepsScreenAwake(inStandView: false, now: t0, ridingLightLowers: lowers))
        XCTAssertFalse(HarbourStand.keepsScreenAwake(inStandView: true, now: t0, ridingLightLowers: nil))
        XCTAssertEqual(HarbourStand.tilt(gravity: flat), 0, accuracy: 1e-9)
        XCTAssertEqual(HarbourStand.tilt(gravity: Vector3(0, -1, 0)), 90, accuracy: 1e-9)
    }

    /// `feed` compares cosines rather than taking an arccosine each frame;
    /// it must decide as the tilt in degrees would.
    func testTheCosineComparisonsMatchTheTilt() {
        var rng = SeededRandom(seed: 12)
        for _ in 0..<5000 {
            let g = Vector3(Double.random(in: -1...1, using: &rng), Double.random(in: -1...1, using: &rng),
                            Double.random(in: -1.2...0.2, using: &rng))
            let tilt = HarbourStand.tilt(gravity: g)
            // Clear of the edges by a hair, where rounding could tip either way.
            guard abs(tilt - HarbourStand.flatTilt) > 1e-6, abs(tilt - HarbourStand.liftTilt) > 1e-6 else { continue }
            let l = g.length
            let up = l > 1e-6 ? -g.z / l : 0
            XCTAssertEqual(up >= HarbourStand.flatCosine, tilt <= HarbourStand.flatTilt, "\(g)")
            XCTAssertEqual(up < HarbourStand.liftCosine, tilt > HarbourStand.liftTilt, "\(g)")
        }
        // A face-up phone settles and a tilt past 25° lifts it, through `feed`.
        var stand = HarbourStand()
        _ = feed(&stand, Vector3(sin(11 * .pi / 180), 0, -cos(11 * .pi / 180)), at: 0)
        XCTAssertTrue(feed(&stand, Vector3(sin(11 * .pi / 180), 0, -cos(11 * .pi / 180)), at: 3), "11° is face up")
        XCTAssertTrue(feed(&stand, Vector3(sin(24 * .pi / 180), 0, -cos(24 * .pi / 180)), at: 4), "24° holds")
        XCTAssertFalse(feed(&stand, Vector3(sin(26 * .pi / 180), 0, -cos(26 * .pi / 180)), at: 5), "26° lifts it")
        XCTAssertFalse(feed(&stand, Vector3(sin(13 * .pi / 180), 0, -cos(13 * .pi / 180)), at: 6))
        XCTAssertFalse(feed(&stand, Vector3(sin(13 * .pi / 180), 0, -cos(13 * .pi / 180)), at: 10), "13° isn't face up")
        XCTAssertFalse(feed(&stand, .zero, at: 11), "no gravity reads as upright")
    }

    func testTheLampIsTurnedUp() {
        XCTAssertGreaterThan(HarbourStand.lampLevel, 1, "brighter than the lamp at night")
    }
}

final class HarbourPubTests: XCTestCase {
    func testOldPubsDecodeWithoutAPlaceID() throws {
        let old = #"{"id":"apple:x","name":"The Ship","coordinate":{"latitude":55.9,"longitude":-3.1},"source":"appleMaps"}"#
        let pub = try JSONDecoder().decode(Pub.self, from: Data(old.utf8))
        XCTAssertNil(pub.placeID)
        XCTAssertNil(HarbourPub(pub), "no Place ID, so the harbour can't count it")
        var placed = pub
        placed.placeID = "I63802885C8189B2B"
        let back = try JSONDecoder().decode(Pub.self, from: JSONEncoder().encode(placed))
        XCTAssertEqual(back, placed)
        XCTAssertEqual(HarbourPub(placed), HarbourPub(place: "I63802885C8189B2B", name: "The Ship", coordinate: pub.coordinate))
        placed.placeID = "not a place id"
        XCTAssertNil(HarbourPub(placed), "only what the API would take")
    }

    func testConsentAndCoalescing() {
        XCTAssertGreaterThanOrEqual(HarbourRules.consentVersion, 1, "0 means not joined")
        XCTAssertEqual(HarbourSchedule.writeCoalesce, 1.5)
    }
}
