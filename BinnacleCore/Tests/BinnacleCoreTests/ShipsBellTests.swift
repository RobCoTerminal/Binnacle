import XCTest
@testable import BinnacleCore

final class ShipsBellTests: XCTestCase {
    private var london: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/London")!
        return c
    }

    private func local(_ s: String, _ calendar: Calendar) -> Date {
        let f = DateFormatter()
        f.calendar = calendar; f.timeZone = calendar.timeZone
        f.locale = Locale(identifier: "en_GB_POSIX"); f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.date(from: s)!
    }

    private func strike(_ time: String) -> ShipsBell.Strike {
        ShipsBell.strike(at: local("2026-12-17 \(time)", london), calendar: london)
    }

    /// A day of the bell, the Royal Navy's way.
    func testADayOfTheBell() {
        let table: [(String, Int, ShipsBell.Watch)] = [
            ("00:00", 8, .first), ("00:29", 8, .first), ("00:30", 1, .middle), ("04:00", 8, .middle),
            ("04:30", 1, .morning), ("08:00", 8, .morning), ("08:30", 1, .forenoon), ("12:00", 8, .forenoon),
            ("12:30", 1, .afternoon), ("16:00", 8, .afternoon),
            ("16:30", 1, .firstDog), ("17:00", 2, .firstDog), ("17:30", 3, .firstDog), ("18:00", 4, .firstDog),
            ("18:30", 1, .lastDog), ("19:00", 2, .lastDog), ("19:30", 3, .lastDog), ("20:00", 8, .lastDog),
            ("20:30", 1, .first), ("20:47", 1, .first), ("22:30", 5, .first), ("23:30", 7, .first),
        ]
        for (time, bells, watch) in table {
            let s = strike(time)
            XCTAssertEqual(s.bells, bells, time)
            XCTAssertEqual(s.watch, watch, time)
        }
        XCTAssertEqual(strike("20:00").position, 4)
        XCTAssertEqual(strike("18:00").position, 4)
        XCTAssertEqual(strike("22:30").position, 5)
    }

    func testSixteenBellsSeeInTheNewYear() {
        let s = ShipsBell.strike(at: local("2027-01-01 00:10", london), calendar: london)
        XCTAssertEqual(s.bells, 16)
        XCTAssertTrue(s.isNewYear)
        XCTAssertEqual(s.words, "Sixteen bells")
        XCTAssertEqual(ShipsBell.strike(at: local("2027-01-01 00:30", london), calendar: london).bells, 1)
        XCTAssertFalse(ShipsBell.strike(at: local("2026-12-31 00:00", london), calendar: london).isNewYear)
    }

    func testWordsAndPairs() {
        XCTAssertEqual(ShipsBell.words(1), "One bell")
        XCTAssertEqual(ShipsBell.words(5), "Five bells")
        XCTAssertEqual(ShipsBell.pairs(5), [2, 2, 1])
        XCTAssertEqual(ShipsBell.pairs(8), [2, 2, 2, 2])
        XCTAssertEqual(ShipsBell.pairs(1), [1])
    }

    func testStrikesEveryHalfHour() {
        let start = local("2026-12-17 21:10", london)
        let dates = ShipsBell.strikeDates(after: start, through: start.addingTimeInterval(24 * 3600), calendar: london)
        XCTAssertEqual(dates.count, 48)
        XCTAssertEqual(dates.first, local("2026-12-17 21:30", london))
    }

    /// When the clocks go forward (29 March 2026) there's no 01:00 or 01:30 to
    /// strike; when they go back (25 October 2026) both are struck twice, an
    /// hour apart.
    func testTheNightsTheClocksChange() {
        let spring = ShipsBell.strikeDates(after: local("2026-03-29 00:00", london),
                                           through: local("2026-03-29 03:00", london), calendar: london)
        XCTAssertEqual(spring.count, 4) // 00:30, 02:00, 02:30, 03:00
        let autumnStart = local("2026-10-25 00:00", london)
        let autumn = ShipsBell.strikeDates(after: autumnStart, through: autumnStart.addingTimeInterval(4 * 3600), calendar: london)
        XCTAssertEqual(autumn.count, 8)
        let oneThirty = autumn.filter { ShipsBell.strike(at: $0, calendar: london).bells == 3 && ShipsBell.strike(at: $0, calendar: london).watch == .middle }
        XCTAssertEqual(oneThirty.count, 2) // 01:30 BST and 01:30 GMT
    }

    /// Nepal is 5:45 ahead: its half hours fall on UTC's quarter hours.
    func testAQuarterHourOffset() {
        var nepal = Calendar(identifier: .gregorian)
        nepal.timeZone = TimeZone(identifier: "Asia/Kathmandu")!
        let start = Date(timeIntervalSince1970: 1_797_000_000)
        let dates = ShipsBell.strikeDates(after: start, through: start.addingTimeInterval(6 * 3600), calendar: nepal)
        XCTAssertEqual(dates.count, 12)
        for d in dates { XCTAssertEqual(nepal.component(.minute, from: d) % 30, 0) }
    }
}
