import XCTest
@testable import BinnacleCore

final class GeoTests: XCTestCase {
    let edinburgh = Coordinate(latitude: 55.9533, longitude: -3.1883)
    let glasgow = Coordinate(latitude: 55.8642, longitude: -4.2518)

    func testDistanceEdinburghToGlasgow() {
        // About 67 km as the crow flies.
        XCTAssertEqual(Geo.distance(from: edinburgh, to: glasgow), 66_900, accuracy: 1_500)
    }

    func testBearingCardinals() {
        let origin = Coordinate(latitude: 0, longitude: 0)
        XCTAssertEqual(Geo.bearing(from: origin, to: .init(latitude: 1, longitude: 0)), 0, accuracy: 0.001)
        XCTAssertEqual(Geo.bearing(from: origin, to: .init(latitude: 0, longitude: 1)), 90, accuracy: 0.001)
        XCTAssertEqual(Geo.bearing(from: origin, to: .init(latitude: -1, longitude: 0)), 180, accuracy: 0.001)
        XCTAssertEqual(Geo.bearing(from: origin, to: .init(latitude: 0, longitude: -1)), 270, accuracy: 0.001)
    }

    func testBearingGlasgowIsWestOfEdinburgh() {
        let b = Geo.bearing(from: edinburgh, to: glasgow)
        XCTAssertTrue((250...265).contains(b), "got \(b)")
    }

    func testNormalizeAndDelta() {
        XCTAssertEqual(Geo.normalize(-10), 350)
        XCTAssertEqual(Geo.normalize(720), 0)
        XCTAssertEqual(Geo.normalize(.nan), 0)
        XCTAssertEqual(Geo.signedDelta(from: 350, to: 10), 20)
        XCTAssertEqual(Geo.signedDelta(from: 10, to: 350), -20)
        XCTAssertEqual(Geo.signedDelta(from: 730, to: 0), -10)
    }

    func testQuarters() {
        XCTAssertEqual(Geo.quarter(of: 0), 0)
        XCTAssertEqual(Geo.quarter(of: 344), 0)
        XCTAssertEqual(Geo.quarter(of: 46), 1)
        XCTAssertEqual(Geo.quarter(of: 180), 2)
        XCTAssertEqual(Geo.quarter(of: 269), 3)
    }

    func testUnwrapperTakesShortWayRound() {
        var u = AngleUnwrapper()
        XCTAssertEqual(u.feed(350), 350)
        XCTAssertEqual(u.feed(10), 370)
        XCTAssertEqual(u.feed(340), 340)
        XCTAssertEqual(u.feed(-20), 340)
    }

    func testSeededRandomIsDeterministic() {
        var a = SeededRandom(seed: 417), b = SeededRandom(seed: 417)
        for _ in 0..<10 { XCTAssertEqual(a.next(), b.next()) }
        var c = SeededRandom(seed: 1)
        for _ in 0..<1000 { XCTAssertTrue((0..<1).contains(c.unit())) }
    }
}

final class SelectorTests: XCTestCase {
    let here = Coordinate(latitude: 55.9533, longitude: -3.1883)
    let now = Date(timeIntervalSince1970: 1_765_400_000)

    func pub(_ id: String, north metres: Double, rating: Double? = nil, reviews: Int? = nil, open: Bool? = nil, closesIn minutes: Double? = nil) -> Pub {
        Pub(
            id: id,
            name: id,
            coordinate: Coordinate(latitude: here.latitude + metres / 111_195, longitude: here.longitude),
            rating: rating,
            ratingCount: reviews,
            isOpen: open,
            closesAt: minutes.map { now.addingTimeInterval($0 * 60) },
            source: .googlePlaces
        )
    }

    func testNearestFirst() {
        let ranked = PubSelector.rank([pub("far", north: 900), pub("near", north: 200)], from: here, now: now)
        XCTAssertEqual(ranked.map(\.pub.id), ["near", "far"])
        XCTAssertEqual(ranked[0].bearing, 0, accuracy: 0.5)
    }

    func testClosedAndUnreachableAreDropped() {
        let ranked = PubSelector.rank([
            pub("closed", north: 100, open: false),
            pub("closingSoon", north: 800, open: true, closesIn: 15), // 10 min walk + 10 at the bar > 15
            pub("fine", north: 800, open: true, closesIn: 60),
            pub("unknownHours", north: 1200),
        ], from: here, now: now)
        XCTAssertEqual(ranked.map(\.pub.id), ["fine", "unknownHours"])
    }

    func testWellRegardedShortDetourJumpsQueue() {
        let ranked = PubSelector.rank([
            pub("nearest", north: 300, rating: 3.6, reviews: 200),
            pub("good", north: 420, rating: 4.6, reviews: 900),
            pub("goodButFar", north: 2000, rating: 4.9, reviews: 900),
        ], from: here, now: now)
        XCTAssertEqual(ranked.map(\.pub.id), ["good", "nearest", "goodButFar"])
    }

    func testFewReviewsDontCount() {
        let ranked = PubSelector.rank([
            pub("nearest", north: 300),
            pub("hyped", north: 350, rating: 5, reviews: 3),
        ], from: here, now: now)
        XCTAssertEqual(ranked.first?.pub.id, "nearest")
    }

    func testDuplicatesAndFarAwayRemoved() {
        let ranked = PubSelector.rank([pub("a", north: 100), pub("a", north: 100), pub("x", north: 9_000)], from: here, now: now)
        XCTAssertEqual(ranked.map(\.pub.id), ["a"])
    }
}

final class LogbookTests: XCTestCase {
    let london = TimeZone(identifier: "Europe/London")!
    let leith = Coordinate(latitude: 55.9757, longitude: -3.1702)

    func date(_ string: String) -> Date {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB_POSIX")
        f.timeZone = london
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.date(from: string)!
    }

    func entry(_ pub: String, _ when: String, at c: Coordinate? = nil, country: String? = "GB", region: String? = nil, setOff: Double? = nil) -> LogEntry {
        LogEntry(pubID: pub, pubName: pub, coordinate: c ?? leith, date: date(when), timeZoneIdentifier: "Europe/London", countryCode: country, region: region, setOffDistance: setOff)
    }

    func testNightKeyRollsOverAtSix() {
        XCTAssertEqual(ServiceRules.nightKey(date("2026-12-12 01:30"), in: london), "2026-12-11")
        XCTAssertEqual(ServiceRules.nightKey(date("2026-12-12 06:30"), in: london), "2026-12-12")
    }

    func testEveningWindow() {
        XCTAssertFalse(ServiceRules.isEvening(date("2026-12-12 13:00"), in: london))
        XCTAssertFalse(ServiceRules.isEvening(date("2026-12-12 16:59"), in: london))
        XCTAssertTrue(ServiceRules.isEvening(date("2026-12-12 17:00"), in: london))
        XCTAssertTrue(ServiceRules.isEvening(date("2026-12-13 00:40"), in: london))
        XCTAssertFalse(ServiceRules.isEvening(date("2026-12-13 06:00"), in: london))
    }

    func testDaytimeVisitsAreLoggedButDontCount() {
        let book = Logbook(entries: [entry("roast", "2026-12-13 13:00")])
        XCTAssertEqual(book.entries.count, 1)
        XCTAssertEqual(book.countedEntries.count, 0)
        XCTAssertEqual(book.distinctPubCount, 0)
        XCTAssertTrue(BadgeEvaluator.evaluate(book).isEmpty)
    }

    func testOnlyTwoPubsCountPerNight() {
        let book = Logbook(entries: [
            entry("a", "2026-12-12 19:00"),
            entry("b", "2026-12-12 21:00"),
            entry("c", "2026-12-12 23:00"),
            entry("d", "2026-12-13 01:00"), // still Friday night
            entry("c", "2026-12-13 19:00"), // Saturday: c counts now
        ])
        XCTAssertEqual(book.countedEntries.map(\.pubID), ["a", "b", "c"])
        XCTAssertEqual(book.distinctPubCount, 3)
    }

    func testSamePubTwiceInANightCountsOnce() {
        let book = Logbook(entries: [entry("a", "2026-12-12 19:00"), entry("a", "2026-12-12 22:00"), entry("b", "2026-12-12 23:00")])
        XCTAssertEqual(book.countedEntries.map(\.pubID), ["a", "b"])
    }

    func testHasLogged() {
        let book = Logbook(entries: [entry("a", "2026-12-12 23:30")])
        XCTAssertTrue(book.hasLogged(pubID: "a", onNightOf: date("2026-12-13 01:00"), in: london))
        XCTAssertFalse(book.hasLogged(pubID: "a", onNightOf: date("2026-12-13 19:00"), in: london))
    }

    func testFileRoundTrip() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("logbook.json")
        let file = LogbookFile(url: url)
        XCTAssertNil(try file.load())
        let book = Logbook(entries: [entry("a", "2026-12-12 19:00")], commissionedOn: date("2026-12-01 12:00"), serialNumber: 417)
        try file.save(book)
        XCTAssertEqual(try file.load(), book)
    }
}

final class RankAndBadgeTests: XCTestCase {
    let london = TimeZone(identifier: "Europe/London")!
    let leith = Coordinate(latitude: 55.9757, longitude: -3.1702)

    func entries(count: Int, from start: Date) -> [LogEntry] {
        (0..<count).map { i in
            LogEntry(pubID: "p\(i)", pubName: "Pub \(i)", coordinate: leith, date: start.addingTimeInterval(Double(i) * 86_400), timeZoneIdentifier: "Europe/London")
        }
    }

    var januaryEvening: Date {
        var c = DateComponents()
        c.year = 2026; c.month = 1; c.day = 5; c.hour = 19
        return ServiceRules.calendar(in: london).date(from: c)!
    }

    func testRankLadder() {
        XCTAssertEqual(RankLadder.rank(forDistinctPubs: 0).title, "Landsman")
        XCTAssertEqual(RankLadder.rank(forDistinctPubs: 1).title, "Ordinary Seaman")
        XCTAssertEqual(RankLadder.rank(forDistinctPubs: 9).title, "Leading Hand")
        XCTAssertEqual(RankLadder.rank(forDistinctPubs: 10).title, "Petty Officer")
        XCTAssertEqual(RankLadder.rank(forDistinctPubs: 5_000).title, "Admiral")
        let p = RankLadder.progress(forDistinctPubs: 8)
        XCTAssertEqual(p.current.title, "Leading Hand")
        XCTAssertEqual(p.next?.title, "Petty Officer")
        XCTAssertEqual(p.fraction, 0.5, accuracy: 0.001)
        XCTAssertNil(RankLadder.progress(forDistinctPubs: 300).next)
    }

    func testManyPubsInOneTownEarnNoTownPin() {
        // Fifty different pubs, every one in Edinburgh: a tally run up at the
        // locals earns First Watch and nothing for range.
        let book = Logbook(entries: entries(count: 50, from: januaryEvening).map { var e = $0; e.locality = "Edinburgh"; return e })
        let earned = BadgeEvaluator.evaluate(book)
        XCTAssertNotNil(earned[.firstWatch])
        XCTAssertNil(earned[.chartedWaters])
        XCTAssertNil(earned[.oldHand])
    }

    // MARK: Charted Waters: pubs in five different towns

    // The fixtures name separate towns, not districts of one city: a
    // placemark's locality is its city or town (CLPlacemark's documentation),
    // and a district goes in its sublocality, which the app doesn't keep.

    func town(_ i: Int, _ locality: String?, country: String? = "GB", hour: Int = 20) -> LogEntry {
        LogEntry(pubID: "p\(i)", pubName: "Pub \(i)", coordinate: leith,
                 date: januaryEvening.addingTimeInterval(Double(i) * 86_400 + Double(hour - 19) * 3_600),
                 timeZoneIdentifier: "Europe/London", countryCode: country, locality: locality)
    }

    func testChartedWatersAtTheFifthTown() {
        let book = Logbook(entries: [
            town(0, "Edinburgh"), town(1, "Edinburgh"), town(2, "Musselburgh"), town(3, "Dalkeith"),
            town(4, "Glasgow"), town(5, "Musselburgh"), town(6, "Kirkwall"), town(7, "Stromness"),
        ])
        XCTAssertEqual(BadgeEvaluator.evaluate(book)[.chartedWaters]?.pubName, "Pub 6", "Edinburgh, Musselburgh, Dalkeith, Glasgow, then Kirkwall")
    }

    func testChartedWatersCountsNoEntryWithoutATown() {
        let book = Logbook(entries: [town(0, "Musselburgh"), town(1, nil), town(2, ""), town(3, "  "), town(4, "Edinburgh"), town(5, nil), town(6, "Glasgow"), town(7, "Perth")])
        XCTAssertNil(BadgeEvaluator.evaluate(book)[.chartedWaters], "four towns, and four entries with none")
        XCTAssertNil(BadgeEvaluator.town(of: town(1, nil)))
        XCTAssertNil(BadgeEvaluator.town(of: town(3, "  ")))
    }

    func testChartedWatersTellsTownsByNameAndCountry() {
        // The same town written differently is one town; the same name in
        // another country is another.
        XCTAssertEqual(BadgeEvaluator.town(of: town(0, "Musselburgh")), BadgeEvaluator.town(of: town(1, " musselburgh ")))
        XCTAssertNotEqual(BadgeEvaluator.town(of: town(0, "Perth")), BadgeEvaluator.town(of: town(1, "Perth", country: "AU")))
        let one = Logbook(entries: [town(0, "Musselburgh"), town(1, "MUSSELBURGH"), town(2, "musselburgh "), town(3, "Edinburgh"), town(4, "Glasgow"), town(5, "Dundee")])
        XCTAssertNil(BadgeEvaluator.evaluate(one)[.chartedWaters])
        let two = Logbook(entries: [town(0, "Perth"), town(1, "Perth", country: "AU"), town(2, "Edinburgh"), town(3, "Glasgow"), town(4, "Dundee")])
        XCTAssertEqual(BadgeEvaluator.evaluate(two)[.chartedWaters]?.pubName, "Pub 4")
    }

    func testChartedWatersCountsOnlyCountedVisits() {
        // A daytime visit to a fifth town is logged but earns nothing.
        let book = Logbook(entries: [town(0, "Edinburgh"), town(1, "Musselburgh"), town(2, "Dalkeith"), town(3, "Glasgow"), town(4, "Kirkwall", hour: 13)])
        XCTAssertNil(BadgeEvaluator.evaluate(book)[.chartedWaters])
    }

    // MARK: Old Hand: five years since the first entry

    /// An entry at `time` on `day` ("yyyy-MM-dd"), in `zone`, London by default.
    func entry(_ id: String, _ day: String, _ time: String = "20:00", zone: String = "Europe/London") -> LogEntry {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB_POSIX")
        f.timeZone = TimeZone(identifier: zone)!
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return LogEntry(pubID: id, pubName: id, coordinate: leith, date: f.date(from: day + " " + time)!, timeZoneIdentifier: zone)
    }

    func testOldHandOnTheFifthAnniversaryNight() {
        let first = entry("first", "2026-11-24", "21:30")
        let short = Logbook(entries: [first, entry("eve", "2031-11-23", "23:00")])
        XCTAssertNil(BadgeEvaluator.evaluate(short)[.oldHand], "a night short of five years")
        // On the anniversary, an earlier hour than the first entry's still counts: it's the same night.
        let due = Logbook(entries: [first, entry("eve", "2031-11-23", "23:00"), entry("anniversary", "2031-11-24", "19:00")])
        XCTAssertEqual(BadgeEvaluator.evaluate(due)[.oldHand]?.pubName, "anniversary")
        // Later still, and only once.
        let later = Logbook(entries: [first, entry("later", "2033-06-01"), entry("again", "2034-06-01")])
        XCTAssertEqual(BadgeEvaluator.evaluate(later)[.oldHand]?.pubName, "later")
    }

    func testOldHandCountsNightsNotClockTime() {
        // 01:30 on the anniversary still belongs to the night before.
        let first = entry("first", "2026-11-24", "21:30")
        XCTAssertNil(BadgeEvaluator.evaluate(Logbook(entries: [first, entry("small hours", "2031-11-24", "01:30")]))[.oldHand])
        XCTAssertNotNil(BadgeEvaluator.evaluate(Logbook(entries: [first, entry("small hours", "2031-11-25", "01:30")]))[.oldHand])
        // A first entry at 01:30 belongs to the night before, and so does its anniversary.
        let early = entry("first", "2026-11-25", "01:30")
        XCTAssertNotNil(BadgeEvaluator.evaluate(Logbook(entries: [early, entry("eve", "2031-11-24", "20:00")]))[.oldHand])
    }

    func testOldHandFromALeapDay() {
        // The night of 29 February 2028: no year five on has a 29 February,
        // so it falls due on 1 March, when five full years have passed.
        let first = entry("first", "2028-02-29", "20:00")
        XCTAssertEqual(BadgeEvaluator.oldHandNight(after: first), NightDate(year: 2033, month: 3, day: 1))
        XCTAssertNil(BadgeEvaluator.evaluate(Logbook(entries: [first, entry("eve", "2033-02-28", "22:00")]))[.oldHand])
        XCTAssertNil(BadgeEvaluator.evaluate(Logbook(entries: [first, entry("small hours", "2033-03-01", "02:00")]))[.oldHand],
                     "02:00 on 1 March is still the night of 28 February")
        XCTAssertNotNil(BadgeEvaluator.evaluate(Logbook(entries: [first, entry("due", "2033-03-01", "19:00")]))[.oldHand])
        // An ordinary first night in a leap year keeps its own date.
        XCTAssertEqual(BadgeEvaluator.oldHandNight(after: entry("first", "2028-02-28")), NightDate(year: 2033, month: 2, day: 28))
        XCTAssertEqual(BadgeEvaluator.oldHandNight(after: entry("first", "2028-03-01")), NightDate(year: 2033, month: 3, day: 1))
    }

    func testOldHandCountsFromTheFirstCountedEntry() {
        // A Sunday lunch five years before doesn't start the clock; the first
        // evening's entry does. Nor can a daytime visit earn it.
        let lunch = entry("lunch", "2021-11-21", "13:00")
        let first = entry("first", "2026-11-24", "20:00")
        XCTAssertNil(BadgeEvaluator.evaluate(Logbook(entries: [lunch, first]))[.oldHand])
        XCTAssertNil(BadgeEvaluator.evaluate(Logbook(entries: [first, entry("lunch", "2031-12-07", "13:00")]))[.oldHand])
    }

    func testOldHandAcrossTimeZones() {
        // Each night is counted where it was spent: an evening in New York on
        // the anniversary is that night, though it's past midnight in London.
        let first = entry("first", "2026-11-24", "20:00")
        let away = entry("away", "2031-11-24", "20:30", zone: "America/New_York")
        XCTAssertNotNil(BadgeEvaluator.evaluate(Logbook(entries: [first, away]))[.oldHand])
        let before = entry("before", "2031-11-23", "22:00", zone: "America/New_York")
        XCTAssertNil(BadgeEvaluator.evaluate(Logbook(entries: [first, before]))[.oldHand])
    }

    func testPlaceBadges() {
        let start = januaryEvening
        func at(_ lat: Double, _ lon: Double, day: Int, country: String = "GB", region: String? = nil, setOff: Double? = nil) -> LogEntry {
            LogEntry(pubID: "\(lat),\(lon)", pubName: "Pub \(day)", coordinate: .init(latitude: lat, longitude: lon), date: start.addingTimeInterval(Double(day) * 86_400), timeZoneIdentifier: "Europe/London", countryCode: country, region: region, setOffDistance: setOff)
        }
        let book = Logbook(entries: [
            at(55.9757, -3.1702, day: 0, region: "Scotland"),         // home port, Leith
            at(55.9900, -3.1702, day: 1),                              // ~1.6 km north
            at(55.9757, -3.1400, day: 2),                              // east
            at(55.9600, -3.1702, day: 3),                              // south
            at(55.9757, -3.2000, day: 4, setOff: 3_400),               // west, long walk
            at(58.9810, -2.9600, day: 5),                              // Kirkwall, Orkney
            at(60.1550, -1.1450, day: 6),                              // Lerwick, Shetland
            at(69.6490, 18.9560, day: 7, country: "NO"),               // Tromsø
        ])
        let earned = BadgeEvaluator.evaluate(book)
        for id: BadgeID in [.northernWaters, .boxingTheCompass, .overland, .scapaFlow, .shoreLeave, .sixtyNorth, .arcticCircle, .courtesyFlag] {
            XCTAssertNotNil(earned[id], "\(id) should be earned")
        }
        XCTAssertNil(earned[.allWeathers])
        XCTAssertNil(earned[.chartedWaters], "no entry names a town")
        XCTAssertEqual(earned[.overland]?.pubName, "Pub 4")
        XCTAssertEqual(earned[.courtesyFlag]?.pubName, "Pub 7")
        XCTAssertEqual(earned[.arcticCircle]?.pubName, "Pub 7")
        XCTAssertEqual(earned[.scapaFlow]?.pubName, "Pub 5")
        XCTAssertEqual(earned[.sixtyNorth]?.pubName, "Pub 6")
    }

    func testCaithnessIsNotOrkney() {
        XCTAssertFalse(BadgeEvaluator.isInOrkney(.init(latitude: 58.6717, longitude: -3.3770))) // Dunnet Head
        XCTAssertFalse(BadgeEvaluator.isInOrkney(.init(latitude: 58.6440, longitude: -3.0700))) // John o' Groats
        XCTAssertTrue(BadgeEvaluator.isInOrkney(.init(latitude: 58.9631, longitude: -3.2960)))  // Stromness
    }

    func testSeasonsFlipSouthOfTheEquator() {
        func entry(month: Int, lat: Double) -> LogEntry {
            var c = DateComponents(); c.year = 2026; c.month = month; c.day = 10; c.hour = 20
            return LogEntry(pubID: "x", pubName: "x", coordinate: .init(latitude: lat, longitude: 0), date: ServiceRules.calendar(in: london).date(from: c)!, timeZoneIdentifier: "Europe/London")
        }
        XCTAssertEqual(BadgeEvaluator.season(of: entry(month: 1, lat: 55)), 0)
        XCTAssertEqual(BadgeEvaluator.season(of: entry(month: 12, lat: 55)), 0)
        XCTAssertEqual(BadgeEvaluator.season(of: entry(month: 7, lat: 55)), 2)
        XCTAssertEqual(BadgeEvaluator.season(of: entry(month: 7, lat: -33)), 0)
        XCTAssertEqual(BadgeEvaluator.season(of: entry(month: 1, lat: -33)), 2)
    }

    func testAllWeathers() {
        let months = [1, 4, 7, 10]
        let logged = months.enumerated().map { i, month -> LogEntry in
            var c = DateComponents(); c.year = 2026; c.month = month; c.day = 3; c.hour = 20
            return LogEntry(pubID: "p\(i)", pubName: "p\(i)", coordinate: .init(latitude: 55.97, longitude: -3.17), date: ServiceRules.calendar(in: london).date(from: c)!, timeZoneIdentifier: "Europe/London")
        }
        XCTAssertNotNil(BadgeEvaluator.evaluate(Logbook(entries: logged))[.allWeathers])
    }

    func testNewlyEarned() {
        let before = Logbook(entries: [town(0, "Edinburgh"), town(1, "Musselburgh"), town(2, "Dalkeith"), town(3, "Glasgow")], serialNumber: 1)
        var after = before
        after.append(town(20, "Kirkwall"))
        XCTAssertEqual(BadgeEvaluator.newlyEarned(before: before, after: after).map(\.id), [.chartedWaters])
    }

    func testCatalogueCoversEveryBadge() {
        XCTAssertEqual(Set(BadgeCatalog.all.map(\.id)), Set(BadgeID.allCases))
    }

    func testPatinaGrowsAndCaps() {
        let start = januaryEvening
        XCTAssertEqual(Patina.level(distinctPubs: 0, commissionedOn: start, now: start), 0)
        let some = Patina.level(distinctPubs: 10, commissionedOn: start, now: start)
        let more = Patina.level(distinctPubs: 60, commissionedOn: start, now: start)
        XCTAssertGreaterThan(more, some)
        XCTAssertEqual(Patina.level(distinctPubs: 500, commissionedOn: start, now: start.addingTimeInterval(400 * 86_400)), 1, accuracy: 0.0001)
    }
}

final class DistanceTextTests: XCTestCase {
    func testNautical() {
        XCTAssertEqual(DistanceText.reading(120, style: .nautical), DistanceReading(value: "65", unit: "fathoms"))
        XCTAssertEqual(DistanceText.reading(5, style: .nautical), DistanceReading(value: "5", unit: "fathoms"))
        XCTAssertEqual(DistanceText.reading(185.2, style: .nautical), DistanceReading(value: "1", unit: "cable"))
        XCTAssertEqual(DistanceText.reading(450, style: .nautical), DistanceReading(value: "2.4", unit: "cables"))
        XCTAssertEqual(DistanceText.reading(2_600, style: .nautical), DistanceReading(value: "1.4", unit: "sea miles"))
    }

    func testMetricAndImperial() {
        XCTAssertEqual(DistanceText.reading(343, style: .metric), DistanceReading(value: "340", unit: "m"))
        XCTAssertEqual(DistanceText.reading(1_249, style: .metric), DistanceReading(value: "1.2", unit: "km"))
        XCTAssertEqual(DistanceText.reading(2_000, style: .metric), DistanceReading(value: "2", unit: "km"))
        XCTAssertEqual(DistanceText.reading(250, style: .imperial), DistanceReading(value: "270", unit: "yd"))
        XCTAssertEqual(DistanceText.reading(1_000, style: .imperial), DistanceReading(value: "0.6", unit: "mi"))
    }

    func testWalkingMinutes() {
        XCTAssertEqual(DistanceText.walkingMinutes(10), 1)
        XCTAssertEqual(DistanceText.walkingMinutes(800), 10)
    }
}

final class GooglePlacesTests: XCTestCase {
    func testRequestBody() throws {
        let data = try GooglePlaces.requestBody(center: .init(latitude: 55.95, longitude: -3.19), radius: 3_000, types: ["pub", "bar"])
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["includedTypes"] as? [String], ["pub", "bar"])
        XCTAssertEqual(json["rankPreference"] as? String, "DISTANCE")
        XCTAssertEqual(json["maxResultCount"] as? Int, 20)
        let circle = (json["locationRestriction"] as? [String: Any])?["circle"] as? [String: Any]
        XCTAssertEqual(circle?["radius"] as? Double, 3_000)
    }

    func testDecodePubs() throws {
        let json = """
        {"places":[
          {"id":"abc","displayName":{"text":"The Kings Wark","languageCode":"en"},
           "location":{"latitude":55.9765,"longitude":-3.1706},"rating":4.5,"userRatingCount":1520,
           "currentOpeningHours":{"openNow":true,"nextCloseTime":"2026-12-10T23:00:00Z"},
           "shortFormattedAddress":"36 The Shore, Edinburgh","businessStatus":"OPERATIONAL"},
          {"id":"gone","displayName":{"text":"Shut For Good"},"location":{"latitude":1,"longitude":1},"businessStatus":"CLOSED_PERMANENTLY"},
          {"id":"nameless","location":{"latitude":1,"longitude":1}},
          {"id":"frac","displayName":{"text":"Fractional"},"location":{"latitude":2,"longitude":2},
           "currentOpeningHours":{"nextCloseTime":"2026-12-10T23:00:00.000Z"}}
        ]}
        """
        let pubs = try GooglePlaces.decodePubs(from: Data(json.utf8))
        XCTAssertEqual(pubs.map(\.name), ["The Kings Wark", "Fractional"])
        XCTAssertEqual(pubs[0].id, "google:abc")
        XCTAssertEqual(pubs[0].isOpen, true)
        XCTAssertTrue(pubs[0].isWellRegarded)
        XCTAssertNotNil(pubs[0].closesAt)
        XCTAssertNotNil(pubs[1].closesAt)
        XCTAssertNil(pubs[1].isOpen)
    }

    func testEmptyResponse() throws {
        XCTAssertEqual(try GooglePlaces.decodePubs(from: Data("{}".utf8)), [])
    }
}
