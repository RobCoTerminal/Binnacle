import XCTest
@testable import BinnacleCore

/// The Almanac widget's rules, at Edinburgh against the Naval Observatory's
/// day (17 Dec 2026, UTC: sunrise 08:39, moonrise 12:06, sunset 15:38, civil
/// twilight ends 16:25; 18 Dec moonset 01:14, sunrise 08:40), and at the
/// edges: a Shetland midsummer, a Tromsø midwinter and midsummer, the
/// solstice, no position.
final class AlmanacPageTests: XCTestCase {
    let edinburgh = Coordinate(latitude: 55.9533, longitude: -3.1883)
    let sydney = Coordinate(latitude: -33.8688, longitude: 151.2093)
    let unst = Coordinate(latitude: 60.76, longitude: -0.85)
    let tromso = Coordinate(latitude: 69.6492, longitude: 18.9553)

    private var london: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/London")!
        return c
    }

    private func utc(_ s: String) -> Date { ISO8601DateFormatter().date(from: s)! }

    private func page(_ s: String, _ place: Coordinate?, allowed: Bool = false, fix: Date? = nil) -> AlmanacPage {
        AlmanacPage(at: utc(s), position: place, fixDate: fix, positionAllowed: allowed, calendar: london)
    }

    private func assertEvent(_ line: AlmanacPage.Line, _ kind: Almanac.Event.Kind, near expected: String, minutes: Double = 2,
                             file: StaticString = #filePath, line l: UInt = #line) {
        guard case let .event(k, date, _) = line else { return XCTFail("\(line) isn't an event", file: file, line: l) }
        XCTAssertEqual(k, kind, file: file, line: l)
        XCTAssertLessThan(abs(date.timeIntervalSince(utc(expected))) / 60, minutes, "\(date)", file: file, line: l)
    }

    func testByDayTheLampAndTonightsMoon() {
        let p = page("2026-12-17T10:00:00Z", edinburgh)
        assertEvent(p.headline, .dusk, near: "2026-12-17T16:25:00Z")
        assertEvent(p.secondary, .moonset, near: "2026-12-18T01:14:00Z")
        XCTAssertEqual(p.rows.map(\.state), [.next, .toCome, .toCome, .toCome])
        assertEvent(p.rows[0].line, .sunset, near: "2026-12-17T15:38:00Z")
        assertEvent(p.rows[1].line, .dusk, near: "2026-12-17T16:25:00Z")
        assertEvent(p.rows[2].line, .moonset, near: "2026-12-18T01:14:00Z")
        assertEvent(p.rows[3].line, .sunrise, near: "2026-12-18T08:40:00Z")
        // Rises and sets carry a direction; the lamp doesn't.
        guard case let .event(_, _, toward) = p.rows[0].line else { return XCTFail() }
        XCTAssertEqual(toward, "SW")
        guard case let .event(_, _, lampToward) = p.rows[1].line else { return XCTFail() }
        XCTAssertNil(lampToward)
        XCTAssertTrue(p.hasPosition)
        XCTAssertNil(p.note)
    }

    func testInTheEveningTwilightTheSunsetIsPast() {
        let p = page("2026-12-17T16:00:00Z", edinburgh)
        assertEvent(p.headline, .dusk, near: "2026-12-17T16:25:00Z")
        XCTAssertEqual(p.rows.map(\.state), [.past, .next, .toCome, .toCome])
    }

    func testByNightTheMoonLeads() {
        let p = page("2026-12-17T21:00:00Z", edinburgh)
        assertEvent(p.headline, .moonset, near: "2026-12-18T01:14:00Z")
        guard case .moonUp = p.secondary else { return XCTFail("\(p.secondary)") }
        XCTAssertEqual(p.rows.map(\.state), [.past, .past, .next, .toCome])
        XCTAssertEqual(p.nextMoonEvent?.kind, .moonset)
        // After moonset, sunrise leads and the moon's lit fraction follows.
        let late = page("2026-12-18T03:00:00Z", edinburgh)
        assertEvent(late.headline, .sunrise, near: "2026-12-18T08:40:00Z")
        guard case .lit = late.secondary else { return XCTFail("\(late.secondary)") }
        XCTAssertEqual(late.rows.map(\.state), [.past, .past, .past, .next])
    }

    /// Unst at midsummer: the sun sets but gets no more than about 5.8° down.
    func testTheSimmerDim() {
        let p = page("2026-06-21T12:00:00Z", unst)
        guard case .event(.sunset, _, _) = p.headline else { return XCTFail("\(p.headline)") }
        XCTAssertEqual(p.secondary, .twilightAllNight)
        XCTAssertEqual(p.rows[1].line, .twilightAllNight)
    }

    /// Tromsø at midwinter: no sunrise, but the sun comes within 6° of the
    /// horizon at noon, so there is a lamp-lit time with no sunset before it.
    func testAPolarWinterStillLightsTheLamp() {
        let p = page("2026-12-21T09:00:00Z", tromso)
        guard case .event(.dusk, _, _) = p.headline else { return XCTFail("\(p.headline)") }
        XCTAssertEqual(p.rows.last?.line, .noSunriseToday)
        XCTAssertFalse(p.rows.contains { if case .event(.sunset, _, _) = $0.line { true } else { false } })
    }

    func testAPolarSummerKeepsTheSunUp() {
        let p = page("2026-06-21T12:00:00Z", tromso)
        XCTAssertEqual(p.secondary, .sunUpAllNight)
        XCTAssertTrue(p.rows.allSatisfy { if case .phase = $0.line { true } else { false } })
    }

    func testWithoutAPositionOnlyTheMoon() {
        let p = page("2026-12-17T10:00:00Z", nil)
        XCTAssertFalse(p.hasPosition)
        guard case .lit(_, .firstQuarter) = p.headline else { return XCTFail("\(p.headline)") }
        guard case .phase(.full, let full) = p.secondary else { return XCTFail("\(p.secondary)") }
        XCTAssertLessThan(abs(full.timeIntervalSince(utc("2026-12-24T01:28:00Z"))), 15 * 60)
        XCTAssertEqual(p.rows.count, 4)
        XCTAssertEqual(p.rows.map(\.state), [.next, .toCome, .toCome, .toCome])
        XCTAssertEqual(p.limb, 90) // waxing, lit on the right in the northern view
        XCTAssertNil(p.note)
        let allowed = page("2026-12-17T10:00:00Z", nil, allowed: true)
        XCTAssertEqual(allowed.secondary, .positionNotKnown)
        XCTAssertEqual(allowed.note, .positionNotKnown)
    }

    /// The December solstice falls at 20:50 UTC on 21 Dec 2026.
    func testTheLongestNight() {
        XCTAssertEqual(page("2026-12-21T18:00:00Z", edinburgh).note, .longestNight)
        XCTAssertEqual(page("2026-12-22T03:00:00Z", edinburgh).note, .longestNight)
        XCTAssertNil(page("2026-12-20T18:00:00Z", edinburgh).note)
        XCTAssertNil(page("2026-12-22T18:00:00Z", edinburgh).note)
        var sydneyTime = Calendar(identifier: .gregorian)
        sydneyTime.timeZone = TimeZone(identifier: "Australia/Sydney")!
        let sydneyNight = AlmanacPage(at: utc("2026-12-21T12:00:00Z"), position: sydney, calendar: sydneyTime)
        XCTAssertEqual(sydneyNight.note, .shortestNight)
    }

    func testAnOldFixIsNamed() {
        let fix = utc("2026-12-15T20:00:00Z")
        XCTAssertEqual(page("2026-12-17T10:00:00Z", edinburgh, fix: fix).note, .fixFrom(fix))
        XCTAssertNil(page("2026-12-17T10:00:00Z", edinburgh, fix: utc("2026-12-17T09:00:00Z")).note)
    }

    func testTheMoonHangsAsItWillWhenItRises() {
        // At 10:00 on the 17th the moon is still down: it's drawn as it will hang when it rises at 12:06.
        let p = page("2026-12-17T10:00:00Z", edinburgh)
        let atRise = Almanac.brightLimb(at: utc("2026-12-17T12:06:00Z"), coordinate: edinburgh)
        XCTAssertEqual(p.limb, atRise, accuracy: 2)
        XCTAssertTrue(p.isSouthern == false)
    }

    func testEntryDates() {
        let start = utc("2026-12-17T10:07:00Z")
        let events = AlmanacPage.events(around: start, through: start.addingTimeInterval(24 * 3600), at: edinburgh)
        let dates = AlmanacPage.entryDates(from: start, events: events, calendar: london)
        XCTAssertEqual(dates.first, start)
        XCTAssertEqual(dates, dates.sorted())
        let eventEntries = Set(events.map { $0.date.addingTimeInterval(1) })
        for (a, b) in zip(dates, dates.dropFirst()) where !eventEntries.contains(a) && !eventEntries.contains(b) {
            XCTAssertGreaterThanOrEqual(b.timeIntervalSince(a), 300)
        }
        for e in events where e.date > start && e.date < start.addingTimeInterval(24 * 3600) {
            XCTAssertTrue(dates.contains { $0 >= e.date && $0 <= e.date.addingTimeInterval(1) }, "\(e.kind) \(e.date)")
        }
        XCTAssertTrue(dates.contains(utc("2026-12-18T00:00:00Z"))) // local midnight
        XCTAssertGreaterThan(dates.count, 48)
    }

    /// An event a few minutes after a timeline starts still gets its entry:
    /// the lamp lit at 16:25 isn't left as the headline until 16:30.
    func testAnEventJustAfterTheStartIsKept() {
        let start = utc("2026-12-17T16:22:00Z")
        let events = AlmanacPage.events(around: start, through: start.addingTimeInterval(24 * 3600), at: edinburgh)
        let dates = AlmanacPage.entryDates(from: start, events: events, calendar: london)
        let dusk = try! XCTUnwrap(events.first { $0.kind == .dusk && $0.date > start })
        XCTAssertLessThan(dusk.date.timeIntervalSince(start), 300)
        XCTAssertTrue(dates.contains(dusk.date.addingTimeInterval(1)))
        XCTAssertFalse(dates.contains { abs($0.timeIntervalSince(dusk.date)) < 299 && $0 != dusk.date.addingTimeInterval(1) && $0 != start })
    }

    /// Inside the Arctic Circle the night's rows never borrow another day's
    /// sunset, moonset or sunrise, whether the page works out its own events
    /// or takes a timeline's, which reach further.
    func testAPolarNightKeepsToItsOwnDay() {
        for s in ["2026-11-28T08:00:00Z", "2026-12-24T09:00:00Z", "2027-01-13T13:00:00Z", "2026-11-27T10:30:00Z"] {
            let now = utc(s)
            let timeline = AlmanacPage.events(around: now, through: now.addingTimeInterval(24 * 3600), at: tromso)
            for p in [page(s, tromso), AlmanacPage(at: now, position: tromso, events: timeline, calendar: london)] {
                for row in p.rows {
                    guard let when = row.line.date else { continue }
                    XCTAssertLessThan(abs(when.timeIntervalSince(now)), 30 * 3600, "\(s): \(row.line)")
                }
                if let when = p.secondary.date {
                    XCTAssertLessThan(abs(when.timeIntervalSince(now)), 30 * 3600, "\(s): \(p.secondary)")
                }
            }
            // One night's rows span less than a day and a bit; the borrowed
            // times did not (27 Nov's sunset to 29 Nov's moonset: 50 hours).
            for p in [page(s, tromso), AlmanacPage(at: now, position: tromso, events: timeline, calendar: london)] {
                let times = p.rows.compactMap(\.line.date)
                if let first = times.min(), let last = times.max() {
                    XCTAssertLessThan(last.timeIntervalSince(first), 26 * 3600, "\(s): \(p.rows.map(\.line))")
                }
            }
            let own = page(s, tromso), fromTimeline = AlmanacPage(at: now, position: tromso, events: timeline, calendar: london)
            XCTAssertEqual(own.rows.map(\.line), fromTimeline.rows.map(\.line), s)
            XCTAssertEqual(own.secondary, fromTimeline.secondary, s)
        }
    }
}
