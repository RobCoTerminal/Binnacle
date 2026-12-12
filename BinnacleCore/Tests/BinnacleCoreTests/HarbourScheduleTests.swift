import XCTest
@testable import BinnacleCore

final class HarbourScheduleTests: XCTestCase {
    typealias S = HarbourSchedule
    let step = 1_765_484_400
    var t0: Date { HarbourClock.date(step) }

    func testLooksOnlyOnScreenAfterConsent() {
        XCTAssertTrue(S.mayLook(consented: true, sceneActive: true, screen: .compass, closedUntil: nil, now: t0))
        XCTAssertTrue(S.mayLook(consented: true, sceneActive: true, screen: .sheet, closedUntil: nil, now: t0))
        XCTAssertFalse(S.mayLook(consented: false, sceneActive: true, screen: .compass, closedUntil: nil, now: t0), "before consent")
        XCTAssertFalse(S.mayLook(consented: true, sceneActive: false, screen: .compass, closedUntil: nil, now: t0), "in the background")
        XCTAssertFalse(S.mayLook(consented: true, sceneActive: true, screen: .elsewhere, closedUntil: nil, now: t0))
        XCTAssertFalse(S.mayLook(consented: true, sceneActive: true, screen: .stand, closedUntil: nil, now: t0),
                       "the stand view shows nothing from the server")
        XCTAssertFalse(S.mayLook(consented: true, sceneActive: true, screen: .compass, closedUntil: t0.addingTimeInterval(1), now: t0))
        XCTAssertTrue(S.mayLook(consented: true, sceneActive: true, screen: .compass, closedUntil: t0, now: t0))
    }

    func testWithCrewTheNextLookIsNinetyToOneFiftySeconds() {
        XCTAssertEqual(S.nextLook(after: t0, withCrew: true, lowPower: false, unit: 0), t0.addingTimeInterval(90))
        XCTAssertEqual(S.nextLook(after: t0, withCrew: true, lowPower: false, unit: 0.5), t0.addingTimeInterval(120))
        XCTAssertLessThan(S.nextLook(after: t0, withCrew: true, lowPower: false, unit: 1), t0.addingTimeInterval(150))
        XCTAssertEqual(S.nextLook(after: t0, withCrew: true, lowPower: true, unit: 0), t0.addingTimeInterval(210))
        XCTAssertLessThan(S.nextLook(after: t0, withCrew: true, lowPower: true, unit: 1), t0.addingTimeInterval(270))
        XCTAssertEqual(S.nextLook(after: t0, withCrew: true, lowPower: false, unit: .nan), t0.addingTimeInterval(120))
    }

    func testAQuietCrewSlowsToOneLookAStep() {
        // Three looks in a row with every crew member dark: one look a step,
        // like having no crew, until someone shows.
        for dark in 0..<S.quietLooks {
            XCTAssertEqual(S.nextLook(after: t0, withCrew: true, darkLooks: dark, lowPower: false, unit: 0), t0.addingTimeInterval(90))
        }
        XCTAssertEqual(S.nextLook(after: t0, withCrew: true, darkLooks: 3, lowPower: false, unit: 0), t0.addingTimeInterval(600))
        XCTAssertEqual(S.nextLook(after: t0, withCrew: true, darkLooks: 3, lowPower: false, unit: 0.5),
                       S.nextLook(after: t0, withCrew: false, lowPower: false, unit: 0.5))
    }

    func testWithoutCrewOneLookAStepSpreadOverItsFirstTwoMinutes() {
        let mid = t0.addingTimeInterval(345)
        XCTAssertEqual(S.nextLook(after: mid, withCrew: false, lowPower: false, unit: 0), t0.addingTimeInterval(600))
        XCTAssertEqual(S.nextLook(after: mid, withCrew: false, lowPower: false, unit: 0.5), t0.addingTimeInterval(660))
        XCTAssertLessThan(S.nextLook(after: mid, withCrew: false, lowPower: false, unit: 1), t0.addingTimeInterval(720))
    }

    func testPhonesDoNotAskInStep() {
        var rng = SeededRandom(seed: 99)
        let crew = Set((0..<100).map { _ in Int(S.nextLook(after: t0, withCrew: true, lowPower: false, unit: rng.unit()).timeIntervalSince1970) })
        let alone = Set((0..<100).map { _ in Int(S.nextLook(after: t0, withCrew: false, lowPower: false, unit: rng.unit()).timeIntervalSince1970) })
        XCTAssertGreaterThan(crew.count, 40, "100 phones spread over 60 seconds")
        XCTAssertGreaterThan(alone.count, 50, "100 phones spread over 120 seconds")
    }

    func testALookAsksOnlyForWhatItNeeds() {
        let square = HarbourFixtures.lantern.square
        var tallies = HarbourTallies()
        XCTAssertNil(S.look(squares: [], tallies: tallies, tags: [], slots: [], now: t0), "nothing to ask, no look")
        XCTAssertEqual(S.look(squares: [square], tallies: tallies, tags: [], slots: [], now: t0)?.squares, [square.key])
        tallies.record(HarbourAPI.LookResponse(step: step, nextStep: step + 600, squares: [square.key: [:]]))
        XCTAssertNil(S.look(squares: [square], tallies: tallies, tags: [], slots: [], now: t0.addingTimeInterval(100)))
        let crewOnly = S.look(squares: [square], tallies: tallies, tags: ["t"], slots: [], now: t0.addingTimeInterval(100))
        XCTAssertEqual(crewOnly?.squares, [], "most looks with crew carry tags alone")
        XCTAssertEqual(crewOnly?.tags, ["t"])
    }

    func testOpeningLooksWhenTheAnswerIsFromAnEarlierStep() {
        let square = HarbourFixtures.lantern.square
        var tallies = HarbourTallies()
        XCTAssertTrue(S.looksOnOpening(tallies: tallies, squares: [square], withCrew: false, lastLook: nil, now: t0))
        tallies.record(HarbourAPI.LookResponse(step: step, nextStep: step + 600, squares: [square.key: [:]]))
        XCTAssertFalse(S.looksOnOpening(tallies: tallies, squares: [square], withCrew: false, lastLook: t0, now: t0.addingTimeInterval(30)))
        XCTAssertTrue(S.looksOnOpening(tallies: tallies, squares: [square], withCrew: false, lastLook: t0, now: t0.addingTimeInterval(600)))
        XCTAssertFalse(S.looksOnOpening(tallies: tallies, squares: [square], withCrew: true, lastLook: t0, now: t0.addingTimeInterval(30)))
        XCTAssertTrue(S.looksOnOpening(tallies: tallies, squares: [square], withCrew: true, lastLook: t0, now: t0.addingTimeInterval(95)))
    }

    func testRetriesBackOffFromThirtySecondsToFiveMinutes() {
        for (failures, base) in [(0, 30.0), (1, 30), (2, 60), (3, 120), (4, 240), (5, 300), (6, 300), (60, 300)] {
            XCTAssertEqual(S.retryDelay(failures: failures, unit: 0), base * 0.8, accuracy: 1e-9)
            XCTAssertEqual(S.retryDelay(failures: failures, unit: 0.5), base, accuracy: 1e-9)
            XCTAssertLessThan(S.retryDelay(failures: failures, unit: 1), base * 1.2 + 1e-9)
        }
        XCTAssertEqual(S.retryDelay(retryAfter: 12, unit: 0), 12)
        XCTAssertLessThan(S.retryDelay(retryAfter: 12, unit: 1), 42)
        let until = t0.addingTimeInterval(9000)
        XCTAssertEqual(S.retry(after: .closed(until: until), failures: 1, now: t0, unit: 0), until, "nothing until the time given")
        XCTAssertEqual(S.retry(after: .closed(until: until), failures: 1, now: t0, unit: 0.5), until.addingTimeInterval(150))
        XCTAssertLessThan(S.retry(after: .closed(until: until), failures: 1, now: t0, unit: 1)!, until.addingTimeInterval(300),
                          "phones held off until midnight come back over five minutes, not in one second")
        XCTAssertEqual(S.retry(after: .wait(seconds: 10), failures: 1, now: t0, unit: 0), t0.addingTimeInterval(10))
        XCTAssertEqual(S.retry(after: .noWord, failures: 2, now: t0, unit: 0.5), t0.addingTimeInterval(60))
        for done in [HarbourReply.ok, .renewToken, .register, .resign(serverOffset: 60), .lapsed, .used, .refused(.rule), .upgrade] {
            XCTAssertNil(S.retry(after: done, failures: 1, now: t0, unit: 0.5))
        }
    }

    func testBringingAboardPollsAtMostFortyFourTimesInFiveMinutes() {
        XCTAssertEqual(S.hailPolls, 44)
        XCTAssertNil(S.hailPoll(0, unit: 0.5))
        XCTAssertNil(S.hailPoll(45, unit: 0.5))
        XCTAssertEqual(S.hailPoll(1, unit: 0.5), 3)
        XCTAssertEqual(S.hailPoll(20, unit: 0.5), 60)
        XCTAssertEqual(S.hailPoll(21, unit: 0.5), 70)
        XCTAssertEqual(S.hailPoll(44, unit: 0.5), 300)
        var rng = SeededRandom(seed: 4)
        var last = 0.0
        for poll in 1...44 {
            let t = S.hailPoll(poll, unit: rng.unit())!
            XCTAssertGreaterThan(t, last, "polls stay in order whatever the jitter")
            last = t
        }
        let firstMinute = (1...44).compactMap { S.hailPoll($0, unit: 0) }.filter { $0 <= 60 }
        XCTAssertEqual(firstMinute.count, 20)
    }

    func testMissedPollsAreSkippedNotSentInABurst() {
        // In step: each poll is followed by the next.
        XCTAssertEqual(S.nextHailPoll(after: 1, elapsed: 3.2), 2)
        XCTAssertEqual(S.nextHailPoll(after: 20, elapsed: 60.4), 21)
        // Away from 10 s to 130 s: one poll on return, then the first still ahead.
        let back = S.nextHailPoll(after: 3, elapsed: 130)
        XCTAssertEqual(back, 28, "the poll due at 140 s")
        XCTAssertGreaterThan(S.hailPoll(back, unit: 0)!, 130)
        // A 429's wait is honoured by asking from when it ends.
        XCTAssertEqual(S.nextHailPoll(after: 5, elapsed: 15 + 20), 12)
        // Past the last, nothing.
        XCTAssertEqual(S.nextHailPoll(after: 30, elapsed: 400), S.hailPolls + 1)
        XCTAssertNil(S.hailPoll(S.nextHailPoll(after: 44, elapsed: 0), unit: 0.5))
        // Whatever the jitter, the next poll is always ahead of `elapsed`.
        var rng = SeededRandom(seed: 9)
        for _ in 0..<500 {
            let elapsed = rng.unit() * 310
            let after = Int(rng.unit() * 44)
            let next = S.nextHailPoll(after: after, elapsed: elapsed)
            XCTAssertGreaterThan(next, after)
            if let t = S.hailPoll(next, unit: rng.unit()) { XCTAssertGreaterThan(t, elapsed) }
        }
    }

    func testASpentRetryNeverKeepsTheLookLoopTurning() {
        // A retry still ahead is when to look.
        let retry = t0.addingTimeInterval(30)
        XCTAssertEqual(S.nextLookDue(retryAt: retry, lastLook: t0, withCrew: false, darkLooks: 0, lowPower: false, unit: 0.5, now: t0), retry)
        // Retry passed and nothing to ask (the look was skipped at `now`): the pace, from now.
        let now = t0.addingTimeInterval(45)
        let due = S.nextLookDue(retryAt: retry, lastLook: now, withCrew: true, darkLooks: 0, lowPower: false, unit: 0, now: now)
        XCTAssertEqual(due, now.addingTimeInterval(90))
        // Never no wait at all, whatever it's given.
        var rng = SeededRandom(seed: 11)
        for _ in 0..<500 {
            let now = t0.addingTimeInterval(rng.unit() * 3600)
            let retryAt: Date? = rng.unit() < 0.5 ? now.addingTimeInterval(rng.unit() * 600 - 300) : nil
            let lastLook: Date? = rng.unit() < 0.8 ? now.addingTimeInterval(-rng.unit() * 7200) : nil
            let due = S.nextLookDue(retryAt: retryAt, lastLook: lastLook, withCrew: rng.unit() < 0.5, darkLooks: Int(rng.unit() * 5),
                                    lowPower: rng.unit() < 0.5, unit: rng.unit(), now: now)
            XCTAssertGreaterThanOrEqual(due.timeIntervalSince(now), S.lookGap)
        }
    }

    func testTokens() {
        let zone = HarbourFixtures.london
        let evening = HarbourFixtures.local(2026, 12, 11, 20)
        let night = HarbourClock.tagNight(of: evening, in: zone)
        XCTAssertTrue(S.needsToken(expiresAt: nil, issuedNight: nil, now: evening, in: zone))
        XCTAssertFalse(S.needsToken(expiresAt: evening.addingTimeInterval(10 * 3600), issuedNight: night, now: evening, in: zone))
        XCTAssertTrue(S.needsToken(expiresAt: evening.addingTimeInterval(3599), issuedNight: night, now: evening, in: zone), "under an hour left")
        XCTAssertTrue(S.needsToken(expiresAt: evening.addingTimeInterval(10 * 3600), issuedNight: "2026-12-10", now: evening, in: zone),
                      "a new night at noon")
        XCTAssertEqual(HarbourRules.tokenLifetime, 14 * 3600)
    }

    func testWritesAreHeldPastTheServersLimits() {
        var budget = WriteBudget()
        let hourStart = HarbourClock.date(step - step % 3600)
        for i in 0..<12 {
            XCTAssertTrue(budget.allows(at: hourStart.addingTimeInterval(Double(i))))
            budget.record(at: hourStart.addingTimeInterval(Double(i)))
        }
        XCTAssertFalse(budget.allows(at: hourStart.addingTimeInterval(100)))
        XCTAssertEqual(budget.nextAllowed(at: hourStart.addingTimeInterval(100)), hourStart.addingTimeInterval(3600))
        XCTAssertTrue(budget.allows(at: hourStart.addingTimeInterval(3600)), "a new clock hour")
        var t = hourStart.addingTimeInterval(3600)
        while budget.total < 40 {
            if budget.allows(at: t) { budget.record(at: t) } else { t.addTimeInterval(3600) }
        }
        XCTAssertFalse(budget.allows(at: t.addingTimeInterval(7200)))
        XCTAssertNil(budget.nextAllowed(at: t.addingTimeInterval(7200)), "spent until the next token")
        budget.newHandle()
        XCTAssertTrue(budget.allows(at: t))
    }
}
