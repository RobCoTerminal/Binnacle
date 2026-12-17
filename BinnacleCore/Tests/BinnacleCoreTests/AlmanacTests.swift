import XCTest
@testable import BinnacleCore

/// Rise and set times and phases against the US Naval Observatory's tables
/// (aa.usno.navy.mil/api/rstt/oneday, times in UTC, fetched 17 December 2026).
final class AlmanacTests: XCTestCase {
    let edinburgh = Coordinate(latitude: 55.9533, longitude: -3.1883)
    let lerwick = Coordinate(latitude: 60.1546, longitude: -1.1450)
    let sydney = Coordinate(latitude: -33.8688, longitude: 151.2093)
    let greenwich = Coordinate(latitude: 51.4769, longitude: 0)

    private func utc(_ s: String) -> Date { ISO8601DateFormatter().date(from: s)! }

    /// The first crossing after midnight UTC on `day`, within that day.
    private func crossing(_ c: Almanac.Crossing, _ body: Almanac.Body, _ day: String, _ place: Coordinate) -> Date? {
        Almanac.next(c, of: body, after: utc("\(day)T00:00:00Z"), at: place, within: 24)
    }

    private func assertNear(_ found: Date?, _ expected: String, minutes: Double,
                            file: StaticString = #filePath, line: UInt = #line) {
        guard let found else { return XCTFail("no crossing; expected \(expected)", file: file, line: line) }
        let off = found.timeIntervalSince(utc(expected)) / 60
        XCTAssertLessThan(abs(off), minutes, "off by \(off) min from \(expected)", file: file, line: line)
    }

    func testSunMatchesTheNavalObservatory() {
        assertNear(crossing(.rise, .sun, "2026-12-21", edinburgh), "2026-12-21T08:42:00Z", minutes: 1)
        assertNear(crossing(.set, .sun, "2026-12-21", edinburgh), "2026-12-21T15:40:00Z", minutes: 1)
        assertNear(crossing(.rise, .sun, "2026-12-17", edinburgh), "2026-12-17T08:39:00Z", minutes: 1)
        assertNear(crossing(.set, .sun, "2026-12-17", edinburgh), "2026-12-17T15:38:00Z", minutes: 1)
        assertNear(crossing(.rise, .sun, "2024-06-21", greenwich), "2024-06-21T03:43:00Z", minutes: 1)
        assertNear(crossing(.set, .sun, "2024-06-21", greenwich), "2024-06-21T20:21:00Z", minutes: 1)
        assertNear(crossing(.rise, .sun, "2026-06-21", lerwick), "2026-06-21T02:39:00Z", minutes: 1)
        assertNear(crossing(.set, .sun, "2026-06-21", lerwick), "2026-06-21T21:34:00Z", minutes: 1)
        assertNear(crossing(.set, .sun, "2026-03-20", sydney), "2026-03-20T08:07:00Z", minutes: 1)
        assertNear(crossing(.rise, .sun, "2026-03-20", sydney), "2026-03-20T19:59:00Z", minutes: 1)
    }

    func testMoonMatchesTheNavalObservatory() {
        assertNear(crossing(.rise, .moon, "2026-12-17", edinburgh), "2026-12-17T12:06:00Z", minutes: 2)
        assertNear(crossing(.set, .moon, "2026-12-18", edinburgh), "2026-12-18T01:14:00Z", minutes: 2)
        assertNear(crossing(.rise, .moon, "2026-12-18", edinburgh), "2026-12-18T12:13:00Z", minutes: 2)
        assertNear(crossing(.set, .moon, "2026-12-21", edinburgh), "2026-12-21T05:47:00Z", minutes: 2)
        assertNear(crossing(.rise, .moon, "2026-12-21", edinburgh), "2026-12-21T12:53:00Z", minutes: 2)
        assertNear(crossing(.rise, .moon, "2026-12-28", edinburgh), "2026-12-28T22:16:00Z", minutes: 2)
        assertNear(crossing(.rise, .moon, "2026-12-03", edinburgh), "2026-12-03T01:58:00Z", minutes: 2)
        assertNear(crossing(.set, .moon, "2026-12-03", edinburgh), "2026-12-03T13:09:00Z", minutes: 2)
        assertNear(crossing(.rise, .moon, "2026-06-21", lerwick), "2026-06-21T11:45:00Z", minutes: 2)
        assertNear(crossing(.set, .moon, "2026-06-21", lerwick), "2026-06-21T23:44:00Z", minutes: 2)
        assertNear(crossing(.set, .moon, "2026-03-20", sydney), "2026-03-20T08:34:00Z", minutes: 2)
        assertNear(crossing(.rise, .moon, "2026-03-20", sydney), "2026-03-20T22:05:00Z", minutes: 2)
    }

    /// Tromsø at midwinter: the sun stays below the horizon all day.
    func testAPolarNightHasNoSunrise() {
        let tromso = Coordinate(latitude: 69.6492, longitude: 18.9553)
        XCTAssertNil(crossing(.rise, .sun, "2026-12-21", tromso))
        XCTAssertFalse(Almanac.isUp(.sun, at: utc("2026-12-21T11:00:00Z"), coordinate: tromso))
    }

    /// The principal phases at the Observatory's instants (api/moon/phases):
    /// new 9 Dec 2026 00:52, first quarter 17 Dec 05:42, full 24 Dec 01:28,
    /// last quarter 30 Dec 18:59.
    func testPhaseInstantsMatchTheNavalObservatory() {
        let instants: [(String, Double)] = [
            ("2026-12-09T00:52:00Z", 0), ("2026-12-17T05:42:00Z", 90),
            ("2026-12-24T01:28:00Z", 180), ("2026-12-30T18:59:00Z", 270),
        ]
        for (date, elongation) in instants {
            let e = Sky.moonElongation(at: utc(date))
            XCTAssertLessThan(abs(Geo.normalize(e - elongation + 180) - 180), 0.2, "\(date): \(e)")
        }
    }

    func testPhasesAsTheAlmanacNamesThem() {
        // The Observatory's daily table (at noon UTC): 18 Dec 2026 waxing gibbous 63%, 21 Dec 90%,
        // 28 Dec waning gibbous 74%, 10 Dec waxing crescent 2%, 3 Dec waning crescent 27%. It
        // calls the 17th gibbous too (53%), but the quarter fell at 05:42 that morning, and the
        // almanacs a reader meets name the day of a principal phase after it.
        let cases: [(String, Almanac.Phase, Double)] = [
            ("2026-12-17T12:00:00Z", .firstQuarter, 0.53),
            ("2026-12-18T12:00:00Z", .waxingGibbous, 0.63),
            ("2026-12-21T12:00:00Z", .waxingGibbous, 0.90),
            ("2026-12-24T06:00:00Z", .full, 1.0),
            ("2026-12-28T12:00:00Z", .waningGibbous, 0.74),
            ("2026-12-10T12:00:00Z", .waxingCrescent, 0.02),
            ("2026-12-03T12:00:00Z", .waningCrescent, 0.27),
        ]
        for (date, phase, lit) in cases {
            let moon = Almanac.moon(at: utc(date))
            XCTAssertEqual(moon.phase, phase, date)
            XCTAssertEqual(moon.illumination, lit, accuracy: 0.02, date)
        }
        XCTAssertTrue(Almanac.moon(at: utc("2026-12-21T12:00:00Z")).isWaxing)
        XCTAssertFalse(Almanac.moon(at: utc("2026-12-28T12:00:00Z")).isWaxing)
    }

    func testPrincipalPhasesHoldOnlyAboutHalfADay() {
        XCTAssertEqual(Almanac.phase(elongation: 0), .new)
        XCTAssertEqual(Almanac.phase(elongation: 359), .new)
        XCTAssertEqual(Almanac.phase(elongation: 5), .new)
        XCTAssertEqual(Almanac.phase(elongation: 7), .waxingCrescent)
        XCTAssertEqual(Almanac.phase(elongation: 92), .firstQuarter)
        XCTAssertEqual(Almanac.phase(elongation: 100), .waxingGibbous)
        XCTAssertEqual(Almanac.phase(elongation: 178), .full)
        XCTAssertEqual(Almanac.phase(elongation: 200), .waningGibbous)
        XCTAssertEqual(Almanac.phase(elongation: 266), .lastQuarter)
        XCTAssertEqual(Almanac.phase(elongation: 300), .waningCrescent)
    }

    func testIsUpAgreesWithTheCrossings() {
        let rise = crossing(.rise, .sun, "2026-12-21", edinburgh)!
        XCTAssertFalse(Almanac.isUp(.sun, at: rise.addingTimeInterval(-120), coordinate: edinburgh))
        XCTAssertTrue(Almanac.isUp(.sun, at: rise.addingTimeInterval(120), coordinate: edinburgh))
    }

    /// Edinburgh on 21 December 2026, against the Observatory's day: moonset
    /// 05:47, civil twilight from 07:55, sunrise 08:42, moonrise 12:53, sunset
    /// 15:40, civil twilight to 16:27.
    func testTheDaysEventsInOrder() {
        let events = Almanac.events(from: utc("2026-12-21T00:00:00Z"), to: utc("2026-12-22T00:00:00Z"), at: edinburgh)
        XCTAssertEqual(events.map(\.kind), [.moonset, .dawn, .sunrise, .moonrise, .sunset, .dusk])
        let expected = ["2026-12-21T05:47:00Z", "2026-12-21T07:55:00Z", "2026-12-21T08:42:00Z",
                        "2026-12-21T12:53:00Z", "2026-12-21T15:40:00Z", "2026-12-21T16:27:00Z"]
        for (event, time) in zip(events, expected) {
            assertNear(event.date, time, minutes: 2)
        }
        // At midwinter in Edinburgh the sun rises south of east and sets as far south of west.
        let rise = events[2].azimuth!, set = events[4].azimuth!
        XCTAssertEqual(rise, 133.5, accuracy: 1)
        XCTAssertEqual(rise + set, 360, accuracy: 1)
        XCTAssertNil(events[1].azimuth)
    }

    /// The Observatory's instants: full 24 Dec 2026 01:28, last quarter 30 Dec
    /// 18:59, new moon 7 Jan 2027 20:24. Within a quarter of an hour: the faces
    /// name the day, not the minute.
    func testTheNextPrincipalPhase() {
        let full = Almanac.nextPrincipalPhase(after: utc("2026-12-17T12:00:00Z"))
        XCTAssertEqual(full.phase, .full)
        assertNear(full.date, "2026-12-24T01:28:00Z", minutes: 15)
        let last = Almanac.nextPrincipalPhase(after: utc("2026-12-25T00:00:00Z"))
        XCTAssertEqual(last.phase, .lastQuarter)
        assertNear(last.date, "2026-12-30T18:59:00Z", minutes: 15)
        let new = Almanac.nextPrincipalPhase(after: utc("2026-12-31T00:00:00Z"))
        XCTAssertEqual(new.phase, .new)
        assertNear(new.date, "2027-01-07T20:24:00Z", minutes: 15)
    }

    /// An evening crescent in the north is lit low on its right (the sun has
    /// set below and to the right of it, west of south); a morning one, low on
    /// its left; in Sydney a waxing moon is lit on its left.
    func testTheLitEdgeFacesTheSun() {
        // 11 Dec 2026, two days after new: a thin evening crescent over Edinburgh at 16:30 UTC.
        let evening = Almanac.brightLimb(at: utc("2026-12-11T16:30:00Z"), coordinate: edinburgh)
        XCTAssertGreaterThan(evening, 90); XCTAssertLessThan(evening, 180)
        // 6 Dec 2026, three days before new: a morning crescent at 07:30 UTC.
        let morning = Almanac.brightLimb(at: utc("2026-12-06T07:30:00Z"), coordinate: edinburgh)
        XCTAssertGreaterThan(morning, 180); XCTAssertLessThan(morning, 270)
        // Sydney at first quarter, 17 Dec 2026 at 21:00 AEDT (10:00 UTC): lit on its left.
        let sydneyEvening = Almanac.brightLimb(at: utc("2026-12-17T10:00:00Z"), coordinate: sydney)
        XCTAssertGreaterThan(sydneyEvening, 180)
        // Edinburgh's evening of the same day: lit on its right.
        let edinburghEvening = Almanac.brightLimb(at: utc("2026-12-17T17:00:00Z"), coordinate: edinburgh)
        XCTAssertLessThan(edinburghEvening, 180)
    }
}
