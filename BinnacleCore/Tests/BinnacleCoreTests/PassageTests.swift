import XCTest
@testable import BinnacleCore

final class PassageTests: XCTestCase {
    // The demo's Shore at Leith and its five pubs (Binnacle/Model/Demo.swift).
    let here = Coordinate(latitude: 55.97590, longitude: -3.17030)
    func offset(_ c: Coordinate, north: Double, east: Double) -> Coordinate {
        Coordinate(latitude: c.latitude + north / 111_195, longitude: c.longitude + east / (111_195 * cos(c.latitude * .pi / 180)))
    }
    func demoPubs(now: Date) -> [Pub] {
        func pub(_ id: String, _ name: String, _ n: Double, _ e: Double, _ rating: Double, _ reviews: Int) -> Pub {
            Pub(id: "demo:" + id, name: name, coordinate: offset(here, north: n, east: e), rating: rating, ratingCount: reviews, isOpen: true, closesAt: now.addingTimeInterval(2 * 3600), source: .googlePlaces)
        }
        return [
            pub("lantern", "The Ship's Lantern", 262, 150, 4.6, 1180),
            pub("customs", "The Old Customs House", -180, -310, 4.3, 640),
            pub("harbour", "The Harbour Light", 520, -90, 4.4, 410),
            pub("anchor", "The Fouled Anchor", -420, 380, 3.9, 220),
            pub("kelpie", "The Kelpie", 900, 640, 4.7, 95),
        ]
    }
    /// The demo's road detours: the Lantern is over a footbridge, so the road goes round.
    let roadDetour = ["demo:lantern": 2.6]

    func demoRank(_ mode: PassageMode, now: Date) -> [Bearing] {
        PubSelector.rank(demoPubs(now: now), from: here, now: now, maxDistance: 12_000, passage: mode) { pub, _ in
            RouteSample.synthesised(pubID: pub.id, mode: mode, origin: here, destination: pub.coordinate,
                                    detour: mode == .road ? roadDetour[pub.id] : nil, at: now)
                .figures(straightLine: Geo.distance(from: here, to: pub.coordinate))
        }
    }

    func testDemoOnFootKeepsTheLanternAndReadsFiveMinutes() {
        let now = Date()
        let ranked = demoRank(.foot, now: now)
        XCTAssertEqual(ranked.first?.pub.name, "The Ship's Lantern")
        let f = try! XCTUnwrap(ranked.first?.passage)
        XCTAssertEqual(f.metres, 302 * 1.25, accuracy: 3)
        XCTAssertEqual(f.minutes, 5)
        XCTAssertEqual(f.basis, .demo, "the demo's stand-in routes say so, and show like routes")
        XCTAssertFalse(f.isEstimate)
        XCTAssertEqual(ranked.first!.shownDistance, f.metres)
        XCTAssertEqual(DistanceText.reading(f.metres, style: .nautical).value, "2")
        // The straight line is kept for the needle and for logging.
        XCTAssertEqual(ranked.first!.distance, 302, accuracy: 3)
        XCTAssertEqual(ranked.first!.bearing, 30, accuracy: 1)
    }

    func testDemoByRoadPicksTheCustomsHouse() {
        let ranked = demoRank(.road, now: Date())
        XCTAssertEqual(ranked.first?.pub.name, "The Old Customs House")
        XCTAssertEqual(ranked.first!.bearing, 240, accuracy: 1)
        XCTAssertEqual(ranked.first!.passage!.minutes, 2)
        XCTAssertEqual(ranked.first { $0.pub.name == "The Ship's Lantern" }!.passage!.minutes, 3)
    }

    func testEstimatesUseTheStatedFactorsAndPace() {
        let foot = PassageMode.foot.estimate(straightLine: 800)
        XCTAssertEqual(foot.metres, 1_000)
        XCTAssertEqual(foot.seconds, 750)
        XCTAssertEqual(foot.basis, .estimate)
        let road = PassageMode.road.estimate(straightLine: 1_000)
        XCTAssertEqual(road.metres, 1_400)
        XCTAssertEqual(road.seconds, 280)
    }

    func testRouteScalesAsYouWalkAndEasesToTheStraightLineAtTheDoor() {
        let s = RouteSample(pubID: "p", mode: .foot, origin: here, straightLine: 400, metres: 600, seconds: 450, takenAt: Date())
        let far = s.figures(straightLine: 400)
        XCTAssertEqual(far.metres, 600, accuracy: 0.01)
        XCTAssertEqual(far.seconds, 450, accuracy: 0.01)
        let nearer = s.figures(straightLine: 200)
        XCTAssertEqual(nearer.metres, 300, accuracy: 0.01)
        XCTAssertEqual(nearer.seconds, 225, accuracy: 0.01)
        XCTAssertEqual(s.figures(straightLine: 0).metres, 0, accuracy: 0.01)
        XCTAssertEqual(s.figures(straightLine: 40).metres, 40 * (1 + 0.5 * smoothstep(0, 100, 40)), accuracy: 0.01)
    }

    func testAbsurdDetoursAreCapped() {
        let s = RouteSample(pubID: "p", mode: .road, origin: here, straightLine: 200, metres: 5_000, seconds: 600, takenAt: Date())
        XCTAssertEqual(s.figures(straightLine: 200).metres, 600, accuracy: 0.01)
    }

    func testRouteBookReusesNearbyFreshRoutesOnly() {
        var book = RouteBook()
        let t0 = Date()
        let pub = demoPubs(now: t0)[0]
        book.record(RouteSample(pubID: pub.id, mode: .foot, origin: here, straightLine: 302, metres: 420, seconds: 320, takenAt: t0))
        XCTAssertNotNil(book.sample(for: pub.id, mode: .foot, from: offset(here, north: 60, east: 0), now: t0))
        XCTAssertNil(book.sample(for: pub.id, mode: .foot, from: offset(here, north: 150, east: 0), now: t0))
        XCTAssertNil(book.sample(for: pub.id, mode: .foot, from: here, now: t0.addingTimeInterval(301)))
        XCTAssertNil(book.sample(for: pub.id, mode: .road, from: here, now: t0))
        XCTAssertEqual(book.figures(for: pub, mode: .road, from: here, straightLine: 302, now: t0).basis, .estimate)
        XCTAssertEqual(book.stale(demoPubs(now: t0), mode: .foot, from: here, now: t0).count, 4)
        book.markUnroutable(pubID: "demo:kelpie", mode: .foot, at: t0)
        XCTAssertEqual(book.stale(demoPubs(now: t0), mode: .foot, from: here, now: t0).count, 3)
        XCTAssertEqual(book.stale(demoPubs(now: t0), mode: .foot, from: here, now: t0.addingTimeInterval(601)).count, 5)
    }

    func testARouteIsAskedForAgainBeforeItsFiguresLapse() {
        var book = RouteBook()
        let t0 = Date()
        let pub = demoPubs(now: t0)[0]
        book.record(RouteSample(pubID: pub.id, mode: .foot, origin: here, straightLine: 302, metres: 420, seconds: 320, takenAt: t0))
        // 150 m on and six minutes later: past the reuse radius and age, so a fresh route is wanted...
        let walked = offset(here, north: 150, east: 0)
        let later = t0.addingTimeInterval(360)
        XCTAssertTrue(book.stale([pub], mode: .foot, from: walked, now: later).contains { $0.id == pub.id })
        // ...while the plate keeps the route's figures until it comes.
        let straight = Geo.distance(from: walked, to: pub.coordinate)
        XCTAssertEqual(book.figures(for: pub, mode: .foot, from: walked, straightLine: straight, now: later).basis, .route)
        // Past twice the radius or twice the age, it's an estimate.
        let far = offset(here, north: 250, east: 0)
        XCTAssertEqual(book.figures(for: pub, mode: .foot, from: far, straightLine: Geo.distance(from: far, to: pub.coordinate), now: t0).basis, .estimate)
        XCTAssertEqual(book.figures(for: pub, mode: .foot, from: here, straightLine: 302, now: t0.addingTimeInterval(601)).basis, .estimate)
    }

    func testRouteBookKeepsAtMostSixtyFourAndDropsTheOldest() {
        var book = RouteBook()
        let t0 = Date()
        for i in 0..<70 {
            book.record(RouteSample(pubID: "p\(i)", mode: .foot, origin: here, straightLine: 100, metres: 120, seconds: 90, takenAt: t0.addingTimeInterval(Double(i))))
        }
        XCTAssertEqual(book.count, RouteBook.capacity)
        XCTAssertNil(book.sample(for: "p0", mode: .foot, from: here, now: t0.addingTimeInterval(70)))
        XCTAssertNotNil(book.sample(for: "p69", mode: .foot, from: here, now: t0.addingTimeInterval(70)))
    }

    func testAnEstimateShowsTheStraightLine() {
        let pub = demoPubs(now: Date())[0]
        let est = Bearing(pub: pub, distance: 302, bearing: 30, passage: PassageMode.foot.estimate(straightLine: 302))
        XCTAssertTrue(est.passage!.isEstimate)
        XCTAssertEqual(est.shownDistance, 302)
        XCTAssertEqual(PassageText.answer(pub: pub.name, figures: est.passage!, passage: .foot), "The Ship's Lantern\u{00A0}· about\u{00A0}5\u{00A0}min on foot")
        let none = Bearing(pub: pub, distance: 302, bearing: 30)
        XCTAssertEqual(none.shownDistance, 302)
    }

    func testArrivalIsTheStraightLineWhateverThePassage() {
        let now = Date()
        let door = offset(demoPubs(now: now)[0].coordinate, north: -18, east: 6)
        for mode in PassageMode.allCases {
            let ranked = PubSelector.rank(demoPubs(now: now), from: door, now: now, maxDistance: 12_000, passage: mode) { _, d in mode.estimate(straightLine: d) }
            XCTAssertEqual(ServiceRules.arrival(in: ranked, accuracy: 10, fresh: true)?.pub.id, "demo:lantern")
            XCTAssertNil(ServiceRules.arrival(in: ranked, accuracy: 66, fresh: true), "the accuracy gate")
            XCTAssertNil(ServiceRules.arrival(in: ranked, accuracy: nil, fresh: true))
            XCTAssertNil(ServiceRules.arrival(in: ranked, accuracy: -1, fresh: true))
        }
    }

    func testCandidatesAreAHandfulAndKeepTheTarget() {
        let ranked = PubSelector.rank(demoPubs(now: Date()), from: here, now: Date(), maxDistance: 12_000)
        let ids = RoutePlanner.candidates(from: ranked, keeping: "demo:kelpie").map(\.id)
        XCTAssertEqual(ids.count, 4)
        XCTAssertTrue(ids.contains("demo:kelpie"))
        XCTAssertEqual(RoutePlanner.candidates(from: ranked, keeping: nil).count, 4)
    }

    func testBudgetLimitsBatchesAndBacksOff() {
        var budget = RouteBudget()
        let t0 = Date()
        XCTAssertEqual(budget.take(4, at: t0), 4)
        XCTAssertEqual(budget.take(4, at: t0.addingTimeInterval(10)), 0, "minimum gap")
        XCTAssertEqual(budget.take(4, at: t0.addingTimeInterval(31)), 4)
        XCTAssertEqual(budget.take(4, at: t0.addingTimeInterval(62)), 4)
        XCTAssertEqual(budget.take(4, at: t0.addingTimeInterval(93)), 2, "the allowance refills at one per 15 s")
        budget.throttled(at: t0.addingTimeInterval(70))
        XCTAssertEqual(budget.take(1, at: t0.addingTimeInterval(120)), 0)
        XCTAssertEqual(budget.take(1, at: t0.addingTimeInterval(131)), 1)
        budget.throttled(at: t0.addingTimeInterval(140))
        XCTAssertEqual(budget.take(1, at: t0.addingTimeInterval(250)), 0, "the second backoff is two minutes")
        // A burst of 8, then 4 a minute: no more than 28 in the first five minutes, 20 in each after.
        var b = RouteBudget()
        var first = 0, second = 0
        for s in stride(from: 0.0, to: 300, by: 30) { first += b.take(4, at: t0.addingTimeInterval(s)) }
        for s in stride(from: 300.0, to: 600, by: 30) { second += b.take(4, at: t0.addingTimeInterval(s)) }
        XCTAssertLessThanOrEqual(first, 28)
        XCTAssertLessThanOrEqual(second, 20)
    }

    func testLateClosingUsesThePassageTime() {
        let now = Date()
        var pub = demoPubs(now: now)[4] // the Kelpie, 1.1 km
        pub.closesAt = now.addingTimeInterval(20 * 60)
        let foot = PubSelector.rank([pub], from: here, now: now, maxDistance: 12_000, passage: .foot) { _, d in PassageMode.foot.estimate(straightLine: d) }
        XCTAssertTrue(foot.isEmpty, "17 min on foot plus ten at the bar is past closing")
        let road = PubSelector.rank([pub], from: here, now: now, maxDistance: 12_000, passage: .road) { _, d in PassageMode.road.estimate(straightLine: d) }
        XCTAssertEqual(road.count, 1)
    }

    func testTheShipDoesNotCarryOverToTheNextNight() {
        let zone = TimeZone(identifier: "Europe/London")!
        var cal = Calendar(identifier: .gregorian); cal.timeZone = zone
        let eight = cal.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 20))!
        let one = cal.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 1))!
        let noon = cal.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 12))!
        XCTAssertEqual(PassagePolicy.passage(stored: .road, chosenAt: eight, now: one, in: zone), .road)
        XCTAssertEqual(PassagePolicy.passage(stored: .road, chosenAt: eight, now: noon, in: zone), .foot)
        XCTAssertEqual(PassagePolicy.passage(stored: .road, chosenAt: nil, now: one, in: zone), .foot)
        XCTAssertEqual(PassagePolicy.passage(stored: .foot, chosenAt: eight, now: one, in: zone), .foot)
    }

    func testTermsAreADraftAndSayTheRule() {
        XCTAssertTrue(Terms.isDraft, "the phase 7 release check fails while this is true")
        XCTAssertEqual(PassagePolicy.termsVersion, Terms.version)
        XCTAssertTrue(Terms.sections.contains { $0.text.contains("don't allow or condone drinking and driving") })
        XCTAssertEqual(Terms.versionLine, "Terms version 1 (draft), December 2026.")
    }

    func testCopyNeverSaysDriveThere() {
        for line in PassageText.all {
            let l = line.lowercased()
            for banned in ["drive to", "driving to", "drive there", "drive you", "designated"] {
                XCTAssertFalse(l.contains(banned), "\"\(line)\" says \(banned)")
            }
        }
        XCTAssertEqual(PassageText.passengerLine, "You're the passenger. Whoever drives doesn't drink.")
        XCTAssertTrue(PassageText.orderBody.hasSuffix(PassageText.disclaimer))
        XCTAssertTrue(PassageText.settingsFooter.hasSuffix(PassageText.disclaimer))
        XCTAssertTrue(PassageText.disclaimer.contains("doesn't allow or condone drinking and driving"))
    }

    func testAnswerLines() {
        let road = RouteFigures(metres: 502, seconds: 100, basis: .demo)
        XCTAssertEqual(PassageText.answer(pub: "The Old Customs House", figures: road, passage: .road), "The Old Customs House\u{00A0}· 2\u{00A0}min by road")
        XCTAssertEqual(PassageText.answerNorth(heading: 23, isTrue: true, point: "North-north-east"), "Heading 023° true\u{00A0}· North-north-east")
        XCTAssertEqual(PassageText.degrees(-1, isTrue: false), "359° magnetic")
        XCTAssertEqual(PassageText.answerWaiting(.road), "Taking a bearing by road…")
        XCTAssertEqual(PassageText.lipValue(needle: .north, passage: .road), "Needle to true north, by road as a passenger.")
        XCTAssertEqual(PassageText.plateBears("The Ship's Lantern", bearing: 30), "The Ship's Lantern bears 030°")
        // A wrapping line never strands "min" from its number, or the number from "about".
        let guess = RouteFigures(metres: 377, seconds: 283, basis: .estimate)
        for line in [PassageText.answer(pub: "The Ship's Lantern", figures: guess, passage: .foot), PassageText.plateMinutes(guess)] {
            XCTAssertFalse(line.contains(" min") || line.contains("about "), "\"\(line)\" can break inside its minutes")
        }
        // The board keeps room for the longest standing line, so it must know them all.
        XCTAssertEqual(Set(PassageText.standingLines), [PassageText.passengerLine, PassageText.footRoutesLine, PassageText.footEstimatesLine])
    }

    func testFiguresComeFromTheRightPlace() {
        let now = Date()
        XCTAssertEqual(FigureSource.choose(isDemo: true, routesOff: false, pubSource: .googlePlaces, chosen: .googlePlaces), .demo)
        XCTAssertEqual(FigureSource.choose(isDemo: true, routesOff: true, pubSource: .googlePlaces, chosen: .googlePlaces), .estimates)
        XCTAssertEqual(FigureSource.choose(isDemo: false, routesOff: false, pubSource: .appleMaps, chosen: .appleMaps), .routes)
        XCTAssertEqual(FigureSource.choose(isDemo: false, routesOff: false, pubSource: .googlePlaces, chosen: .googlePlaces), .estimates,
                       "a Google Places user's position never goes to Apple for routes")
        XCTAssertEqual(FigureSource.choose(isDemo: false, routesOff: false, pubSource: .appleMaps, chosen: .googlePlaces), .estimates,
                       "after the switch to Google Places, the Apple pubs still held aren't routed by Apple")
        XCTAssertEqual(FigureSource.choose(isDemo: false, routesOff: false, pubSource: nil, chosen: .appleMaps), .estimates)
        XCTAssertEqual(FigureSource.choose(isDemo: false, routesOff: true, pubSource: .appleMaps, chosen: .appleMaps), .routes,
                       "-routes off is for the demo only")
        XCTAssertFalse(FigureSource.estimates.asksForRoutes)
        XCTAssertFalse(FigureSource.demo.asksForRoutes)

        let pub = demoPubs(now: now)[0]
        let straight = Geo.distance(from: here, to: pub.coordinate)
        var book = RouteBook()
        let estimate = FigureSource.routes.figures(for: pub, mode: .foot, from: here, straightLine: straight, now: now, book: book)
        XCTAssertEqual(estimate.basis, .estimate, "no route to hand yet")
        book.record(RouteSample(pubID: pub.id, mode: .foot, origin: here, straightLine: straight, metres: 400, seconds: 330, takenAt: now))
        let routed = FigureSource.routes.figures(for: pub, mode: .foot, from: here, straightLine: straight, now: now, book: book)
        XCTAssertEqual(routed.basis, .route)
        XCTAssertEqual(routed.metres, 400, accuracy: 0.5)
        XCTAssertEqual(FigureSource.estimates.figures(for: pub, mode: .foot, from: here, straightLine: straight, now: now, book: book).basis, .estimate)
        let demo = FigureSource.demo.figures(for: pub, mode: .road, from: here, straightLine: straight, now: now, book: book, demoDetours: roadDetour)
        XCTAssertEqual(demo.basis, .demo)
        XCTAssertEqual(demo.metres, straight * 2.6, accuracy: 1)
    }

    func testSpokenLines() {
        let foot = RouteFigures(metres: 377, seconds: 283, basis: .demo)
        let road = RouteFigures(metres: 502, seconds: 100, basis: .demo)
        let guess = RouteFigures(metres: 377, seconds: 283, basis: .estimate)
        XCTAssertEqual(PassageText.announcePub("The Ship's Lantern", figures: foot, passage: .foot), "Pointing to The Ship's Lantern, 5 minutes on foot.")
        XCTAssertEqual(PassageText.spokenTime(guess, passage: .foot), "about 5 minutes on foot")
        XCTAssertEqual(PassageText.announceRoad("The Old Customs House", figures: road), "By road, as a passenger. The Old Customs House, 2 minutes.")
        XCTAssertEqual(PassageText.announceNorth(heading: 23, isTrue: true, point: "North-north-east"), "True north. Heading 23 degrees, north-north-east.")
        XCTAssertEqual(PassageText.spokenNorth(heading: 383, isTrue: true, point: "North-north-east", pub: "The Ship's Lantern", bearing: 30),
                       "Compass. Heading 23 degrees true, north-north-east. The Ship's Lantern bears 30 degrees.")
        XCTAssertEqual(PassageText.announceArrival("The Ship's Lantern"), "At The Ship's Lantern. Close the switches to log your arrival.")
        XCTAssertEqual(PassageText.plateMinutes(guess), "about\u{00A0}5\u{00A0}min")
        XCTAssertEqual(PassageText.plateMinutes(RouteFigures(metres: 10, seconds: 1, basis: .route)), "1\u{00A0}min")
        XCTAssertEqual(PassageText.spokenTime(RouteFigures(metres: 10, seconds: 1, basis: .route), passage: .road), "1 minute by road")
        XCTAssertTrue(PassageText.all.contains(Terms.draftNote))
    }

    func testTermsAndSetOff() {
        XCTAssertTrue(PassagePolicy.needsConfirmation(acceptedVersion: 0))
        XCTAssertFalse(PassagePolicy.needsConfirmation(acceptedVersion: PassagePolicy.termsVersion))
        XCTAssertTrue(PassagePolicy.notesSetOff(needle: .pub, passage: .foot))
        XCTAssertFalse(PassagePolicy.notesSetOff(needle: .pub, passage: .road))
        XCTAssertFalse(PassagePolicy.notesSetOff(needle: .north, passage: .foot))
    }
}

final class CompassPointTests: XCTestCase {
    func testPoints() {
        XCTAssertEqual(CompassPoint.name(of: 0), "North")
        XCTAssertEqual(CompassPoint.name(of: 5.6), "North")
        XCTAssertEqual(CompassPoint.name(of: 5.7), "North by east")
        XCTAssertEqual(CompassPoint.name(of: 23), "North-north-east")
        XCTAssertEqual(CompassPoint.name(of: 34), "North-east by north")
        XCTAssertEqual(CompassPoint.name(of: 90), "East")
        XCTAssertEqual(CompassPoint.name(of: 240), "South-west by west")
        XCTAssertEqual(CompassPoint.name(of: 247.5), "West-south-west")
        XCTAssertEqual(CompassPoint.name(of: 354.4), "North")
        XCTAssertEqual(CompassPoint.name(of: 349), "North by west")
        XCTAssertEqual(CompassPoint.abbreviation(of: 34), "NEbN")
        XCTAssertEqual(CompassPoint.names.count, 32)
        for name in CompassPoint.names {
            XCTAssertEqual(name.prefix(1) + name.dropFirst().lowercased(), name, "\(name) is in sentence case")
        }
        XCTAssertEqual(CompassPoint.abbreviations.count, 32)
    }

    func testReaderHoldsANameAcrossTheEdge() {
        var reader = CompassPoint.Reader()
        XCTAssertEqual(reader.read(5), "North")
        XCTAssertEqual(reader.read(6.5), "North", "within 1.5° past the edge")
        XCTAssertEqual(reader.read(7.2), "North by east")
        XCTAssertEqual(reader.read(4.5), "North by east", "and it holds on the way back too")
        XCTAssertEqual(reader.read(3.9), "North")
    }

    func testVariation() {
        XCTAssertEqual(CompassPoint.variation(-2.3), "Variation 2° W")
        XCTAssertEqual(CompassPoint.variation(0.4), "No variation")
        XCTAssertNil(CompassPoint.variation(nil))
    }

    func testLubberReadsTheCardNotTheSensor() {
        XCTAssertEqual(CompassPoint.lubber(card: -23), 23)
        XCTAssertEqual(CompassPoint.lubber(card: 0.4), 0, "359.6 rounds to north, not 360")
        XCTAssertEqual(CompassPoint.lubber(card: 337.2), 23)
        XCTAssertEqual(CompassPoint.lubber(card: 90), 270)
    }
}

final class SwitchgearTests: XCTestCase {
    func testDetentHoldsThenSnapsOverCentre() {
        var drag = ThrowSwitch.Drag(from: .left)
        let a = drag.move(fingerTravel: 0.3)
        XCTAssertEqual(a.position, 0.165, accuracy: 1e-9)
        XCTAssertFalse(a.snapped)
        let b = drag.move(fingerTravel: 0.5)
        XCTAssertEqual(b.position, 1)
        XCTAssertTrue(b.snapped, "the haptic and the model change happen here, finger still down")
        XCTAssertFalse(drag.move(fingerTravel: 0.7).snapped, "it snaps once")
        XCTAssertEqual(drag.side, .right)
        var back = ThrowSwitch.Drag(from: .right)
        XCTAssertEqual(back.move(fingerTravel: -0.2).position, 0.89, accuracy: 1e-9)
        XCTAssertEqual(back.move(fingerTravel: -0.6).position, 0)
        // Pushing against the stop barely moves it.
        var push = ThrowSwitch.Drag(from: .left)
        XCTAssertEqual(push.move(fingerTravel: -1).position, -0.011, accuracy: 1e-9)
    }

    func testAFingerOnCentreCannotChatter() {
        var drag = ThrowSwitch.Drag(from: .left)
        XCTAssertTrue(drag.move(fingerTravel: 0.51).snapped)
        XCTAssertFalse(drag.move(fingerTravel: 0.45).snapped, "back under centre, but not under the return point")
        XCTAssertFalse(drag.move(fingerTravel: 0.52).snapped)
        XCTAssertEqual(drag.side, .right)
        let home = drag.move(fingerTravel: 0.3)
        XCTAssertTrue(home.snapped, "dragged well back, it snaps home with the same haptic")
        XCTAssertEqual(drag.side, .left)
        XCTAssertEqual(home.position, 0.165, accuracy: 1e-9)
    }

    func testReleaseBeforeCentreSpringsHome() {
        var a = ThrowSwitch.Drag(from: .left); _ = a.move(fingerTravel: 0.49)
        XCTAssertEqual(a.side, .left)
        var b = ThrowSwitch.Drag(from: .left); _ = b.move(fingerTravel: 0.51)
        XCTAssertEqual(b.side, .right)
    }

    func testTapThrow() {
        let calm = ThrowSwitch.keyframes(calm: true)
        XCTAssertTrue(zip(calm, calm.dropFirst()).allSatisfy { $0.position <= $1.position })
        XCTAssertEqual(calm.last?.position, 1)
        XCTAssertEqual(calm.last!.time, 0.20, accuracy: 1e-9)
        let full = ThrowSwitch.keyframes(calm: false)
        XCTAssertEqual(full.map(\.position).min(), 0)
        XCTAssertEqual(full[1].time, ThrowSwitch.snapTime, accuracy: 1e-9)
        XCTAssertEqual(full[1].position, 0.275, accuracy: 1e-9)
        XCTAssertEqual(full.last!.time, 0.27, accuracy: 1e-9)
        XCTAssertEqual(full.map(\.position).filter { $0 < 1 }.last!, 0.985, accuracy: 1e-9, "a 1.5 % rebound")
    }

    func testLandingComesFromTheSpring() {
        let push = BoardThrow.settle(distance: 215, velocity: 0, calm: false)
        XCTAssertGreaterThan(push.time, 0.15)
        XCTAssertLessThan(push.time, 0.45)
        let flick = BoardThrow.settle(distance: 215, velocity: 1_500, calm: false)
        XCTAssertLessThan(flick.time, push.time)
        XCTAssertGreaterThan(BoardThrow.landing(speed: flick.speed), BoardThrow.landing(speed: push.speed))
        XCTAssertGreaterThan(BoardThrow.settle(distance: 215, velocity: 0, calm: true).time, push.time, "critically damped is slower to arrive")
        XCTAssertEqual(BoardThrow.settle(distance: -215, velocity: 0, calm: false).time, push.time, accuracy: 1e-9)
    }

    func testBoardRestsWhereItWouldCoast() {
        XCTAssertTrue(BoardThrow.restsOpen(openness: 0.6, velocity: 0, travel: 215))
        XCTAssertFalse(BoardThrow.restsOpen(openness: 0.3, velocity: 200, travel: 215))
        XCTAssertTrue(BoardThrow.restsOpen(openness: 0.3, velocity: 500, travel: 215))
        XCTAssertTrue(BoardThrow.restsOpen(openness: 0.05, velocity: 700, travel: 215))
        XCTAssertFalse(BoardThrow.restsOpen(openness: 0.95, velocity: -700, travel: 215))
        XCTAssertEqual(BoardThrow.band(excess: 0), 0)
        XCTAssertLessThan(BoardThrow.band(excess: 400), 12)
        XCTAssertEqual(BoardThrow.landing(speed: 4_000), 0.6)
        XCTAssertEqual(BoardThrow.landing(speed: 0), 0.2)
        let spring = BoardThrow.spring(calm: false)
        XCTAssertEqual(spring.stiffness, 169)
        XCTAssertEqual(spring.damping, 21.32, accuracy: 0.001)
        XCTAssertEqual(BoardThrow.spring(calm: true).damping, 26)
    }
}
