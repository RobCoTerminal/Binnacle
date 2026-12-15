import XCTest
@testable import BinnacleCore

/// A stand-in source over a fixed set of pubs, answering one sounding the way
/// Google Places (nearest-first from the circle's centre, at most `cap`) or
/// Apple Maps (inside the square, in no stated order, at most `cap`) would.
struct FakeSource {
    var pubs: [Pub]
    var traits: SourceTraits
    /// What the stand-in really returns at most, when that isn't what the
    /// chart assumes (`traits.cap`): Apple's real cap is unknown.
    var realCap: Int? = nil
    var cap: Int { realCap ?? traits.cap }

    func answer(_ area: SoundingArea, frame: ChartFrame) -> [Pub] {
        let c = frame.point(area.centre)
        if traits.nearestFirst {
            var near: [(pub: Pub, d: Double)] = []
            for pub in pubs {
                let d = frame.point(pub.coordinate).distance(to: c)
                if d <= area.radius { near.append((pub, d)) }
            }
            near.sort { a, b in a.d != b.d ? a.d < b.d : a.pub.id < b.pub.id }
            return near.prefix(cap).map { $0.pub }
        }
        let half = area.side / 2
        return pubs
            .filter { let p = frame.point($0.coordinate); return abs(p.x - c.x) <= half && abs(p.y - c.y) <= half }
            .sorted { Self.scramble($0.id) < Self.scramble($1.id) }
            .prefix(cap).map { $0 }
    }

    /// A fixed shuffle: Apple says nothing about the order, so tests mustn't lean on one.
    static func scramble(_ id: String) -> UInt64 {
        var h: UInt64 = 1469598103934665603
        for b in id.utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
        return h
    }
}

/// Runs a survey to a standstill the way the app would, one sounding at a
/// time, nearest first: the firm tiles, then the ring ahead.
/// Holds an `ObservedCap` across calls, for Apple runs that judge fullness the way the app does.
final class CapBox { var cap = ObservedCap() }

@discardableResult
func sound(_ chart: inout Chart, from here: Coordinate, now: Date, source: FakeSource,
           budget: inout SurveyBudget, ring: Bool = true, pick: Bool = true, observed: CapBox? = nil) -> Int {
    var made = 0
    while true {
        let need = chart.need(from: here, now: now)
        guard let tile = ring ? need.next(pickPending: pick) : (need.underfoot.first ?? (pick ? need.firm.first : nil)) else { break }
        guard budget.take(at: now.addingTimeInterval(Double(made) * 4)) else { break }
        let found = source.answer(chart.area(for: tile), frame: chart.frame)
        if let observed {
            let full = observed.cap.isFull([found.count])
            chart.record(tile, found: found, full: full, requests: full ? 1 : chart.traits.requestsPerSounding)
        } else {
            chart.record(tile, found: found)
        }
        made += 1
    }
    return made
}

func offset(_ c: Coordinate, north: Double, east: Double) -> Coordinate {
    Coordinate(latitude: c.latitude + north / 111_195, longitude: c.longitude + east / (111_195 * cos(c.latitude * .pi / 180)))
}

/// Invented towns for the tests and the request-count simulation. Not real
/// places or real counts: clusters sized to look like a dense city and the
/// countryside.
enum Towns {
    static let edinburgh = Coordinate(latitude: 55.9533, longitude: -3.1883)
    static let kirkwall = Coordinate(latitude: 58.9810, longitude: -2.9600)

    static func cluster(_ name: String, around c: Coordinate, count: Int, sigma: Double, seed: UInt64, source: Pub.Source) -> [Pub] {
        var rng = SeededRandom(seed: seed)
        return (0..<count).map { i in
            // Box–Muller.
            let u1 = max(1e-12, rng.unit()), u2 = rng.unit()
            let r = sigma * (-2 * log(u1)).squareRoot()
            let a = 2 * Double.pi * u2
            return Pub(id: "\(name)-\(i)", name: "\(name) \(i)", coordinate: offset(c, north: r * sin(a), east: r * cos(a)), source: source)
        }
    }

    static func scatter(_ name: String, around c: Coordinate, count: Int, radius: Double, seed: UInt64, source: Pub.Source) -> [Pub] {
        var rng = SeededRandom(seed: seed)
        return (0..<count).map { i in
            let r = radius * rng.unit().squareRoot(), a = 2 * Double.pi * rng.unit()
            return Pub(id: "\(name)-\(i)", name: "\(name) \(i)", coordinate: offset(c, north: r * sin(a), east: r * cos(a)), source: source)
        }
    }

    /// About 700 pubs and bars within 10 km, most of them in the middle.
    static func city(_ source: Pub.Source) -> [Pub] {
        let o = edinburgh
        return cluster("centre", around: o, count: 280, sigma: 600, seed: 1, source: source)
            + cluster("leith", around: offset(o, north: 2_600, east: 1_400), count: 80, sigma: 500, seed: 2, source: source)
            + cluster("stockbridge", around: offset(o, north: 900, east: -900), count: 30, sigma: 300, seed: 3, source: source)
            + cluster("south", around: offset(o, north: -2_000, east: -300), count: 60, sigma: 700, seed: 4, source: source)
            + cluster("portobello", around: offset(o, north: 300, east: 5_200), count: 25, sigma: 400, seed: 5, source: source)
            + cluster("dalry", around: offset(o, north: -300, east: -1_600), count: 50, sigma: 500, seed: 6, source: source)
            + scatter("suburb", around: o, count: 175, radius: 10_000, seed: 7, source: source)
    }

    /// A small town and a village: 16 pubs within 10 km.
    static func country(_ source: Pub.Source) -> [Pub] {
        cluster("kirkwall", around: kirkwall, count: 14, sigma: 400, seed: 8, source: source)
            + [Pub(id: "finstown", name: "Finstown", coordinate: offset(kirkwall, north: 1_000, east: -9_000), source: source),
               Pub(id: "stoneyhill", name: "Stoneyhill", coordinate: offset(kirkwall, north: -6_000, east: 2_000), source: source)]
    }
}

final class ChartTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_798_060_320) // 2026-12-23 21:12 UTC, the demo's night
    let london = TimeZone(identifier: "Europe/London")!

    // MARK: Tiles

    func testTilesGoFromTwentyKilometresToAHundredAndFiftySixMetres() {
        XCTAssertEqual(TileKey.root.side, 20_000)
        XCTAssertEqual(TileKey(level: Survey.finestLevel, ix: 0, iy: 0).side, 156.25)
        XCTAssertEqual(TileKey.root.children.count, 4)
        XCTAssertEqual(TileKey.root.children[3].parent, .root)
    }

    func testFrameRoundTripsWithinAMetre() {
        let f = ChartFrame(origin: Towns.edinburgh)
        let c = offset(Towns.edinburgh, north: 7_000, east: -6_000)
        let back = f.coordinate(f.point(c))
        XCTAssertLessThan(Geo.distance(from: c, to: back), 1)
        XCTAssertEqual(f.point(c).length, Geo.distance(from: Towns.edinburgh, to: c), accuracy: 15)
    }

    // MARK: Complete and saturated

    func testASoundingUnderTheCapIsCompleteAndAtTheCapIsSaturated() {
        var chart = Chart(origin: Towns.kirkwall, surveyedAt: now, traits: .googlePlaces)
        chart.record(.root, found: Array(Towns.country(.googlePlaces).prefix(19)))
        XCTAssertEqual(chart.states[.root], .complete)
        XCTAssertTrue(chart.isCharted(TileKey(level: 5, ix: 3, iy: 9)), "a complete tile charts everything under it")

        var full = Chart(origin: Towns.edinburgh, surveyedAt: now, traits: .googlePlaces)
        let source = FakeSource(pubs: Towns.city(.googlePlaces), traits: .googlePlaces)
        full.record(.root, found: source.answer(full.area(for: .root), frame: full.frame))
        XCTAssertEqual(full.states[.root], .saturated(results: 20))
        XCTAssertFalse(full.isCharted(.root))
    }

    func testANearestFirstSoundingVouchesForTheDiscToItsLastResult() {
        var chart = Chart(origin: Towns.edinburgh, surveyedAt: now, traits: .googlePlaces)
        let source = FakeSource(pubs: Towns.city(.googlePlaces), traits: .googlePlaces)
        chart.record(.root, found: source.answer(chart.area(for: .root), frame: chart.frame))
        let disc = try! XCTUnwrap(chart.vouched.first)
        XCTAssertGreaterThan(disc.radius, 50)
        XCTAssertLessThan(disc.radius, 1_000, "twenty of the centre's pubs lie close in")
        // Every pub inside the vouched disc was returned.
        let inside = source.pubs.filter { chart.frame.point($0.coordinate).distance(to: disc.centre) <= disc.radius }
        XCTAssertTrue(inside.allSatisfy { chart.pubs[$0.id] != nil })
    }

    func testAnUnorderedSaturatedSoundingVouchesForNothing() {
        var chart = Chart(origin: Towns.edinburgh, surveyedAt: now, traits: .appleMaps)
        let source = FakeSource(pubs: Towns.city(.appleMaps), traits: .appleMaps)
        chart.record(.root, found: source.answer(chart.area(for: .root), frame: chart.frame))
        XCTAssertTrue(chart.vouched.isEmpty)
        XCTAssertFalse(chart.isCharted(TileKey(level: 7, ix: 64, iy: 64)))
    }

    func testPubsOutsideTheChartAreDropped() {
        var chart = Chart(origin: Towns.kirkwall, surveyedAt: now, traits: .googlePlaces)
        let far = Pub(id: "far", name: "Far", coordinate: offset(Towns.kirkwall, north: 9_000, east: 9_000), source: .googlePlaces)
        chart.record(.root, found: [far])
        XCTAssertNil(chart.pubs["far"], "12.7 km out: outside the 10 km chart")
    }

    // MARK: The confidence rule

    func testTheNeedIsTheNearestPlusTheDetourAllowance() {
        var chart = Chart(origin: Towns.kirkwall, surveyedAt: now, traits: .googlePlaces)
        let pub = Pub(id: "p", name: "P", coordinate: offset(Towns.kirkwall, north: 400, east: 0), isOpen: true, source: .googlePlaces)
        chart.record(.root, found: [pub])
        XCTAssertEqual(try XCTUnwrap(chart.needRadius(from: Towns.kirkwall, now: now)), 400 + 150, accuracy: 2)
        let far = Pub(id: "q", name: "Q", coordinate: offset(Towns.kirkwall, north: 4_000, east: 0), source: .googlePlaces)
        var chart2 = Chart(origin: Towns.kirkwall, surveyedAt: now, traits: .googlePlaces)
        chart2.record(.root, found: [far])
        XCTAssertEqual(try XCTUnwrap(chart2.needRadius(from: Towns.kirkwall, now: now)), 4_000 * 1.25, accuracy: 10)
    }

    func testAShutPubDoesNotSetTheNeed() {
        var chart = Chart(origin: Towns.kirkwall, surveyedAt: now, traits: .googlePlaces)
        let shut = Pub(id: "s", name: "S", coordinate: offset(Towns.kirkwall, north: 100, east: 0), isOpen: false, source: .googlePlaces)
        chart.record(.root, found: [shut])
        XCTAssertNil(chart.needRadius(from: Towns.kirkwall, now: now))
    }

    func testTheGroundUnderfootIsAlwaysCharted() {
        let source = FakeSource(pubs: Towns.city(.googlePlaces), traits: .googlePlaces)
        var chart = Chart(origin: Towns.edinburgh, surveyedAt: now, traits: .googlePlaces)
        var budget = SurveyBudget(perSurvey: 1_000, perMinute: 1_000)
        sound(&chart, from: Towns.edinburgh, now: now, source: source, budget: &budget)
        // Walk 1.5 km sounding only underfoot: every pub within 60 m of each step is charted.
        for step in 1...15 {
            let here = offset(Towns.edinburgh, north: Double(step) * 100, east: 0)
            sound(&chart, from: here, now: now, source: source, budget: &budget, ring: false, pick: false)
            XCTAssertTrue(chart.need(from: here, now: now).underfoot.isEmpty)
            let door = source.pubs.filter { Geo.distance(from: here, to: $0.coordinate) <= ServiceRules.arrivalRadius }
            XCTAssertTrue(door.allSatisfy { chart.pubs[$0.id] != nil }, "step \(step)")
        }
    }

    func testThePickStandsOnlyWhenEveryTileThatCouldHoldABetterPubIsCharted() {
        var chart = Chart(origin: Towns.edinburgh, surveyedAt: now, traits: .appleMaps)
        let source = FakeSource(pubs: Towns.city(.appleMaps), traits: .appleMaps)
        chart.record(.root, found: source.answer(chart.area(for: .root), frame: chart.frame))
        XCTAssertFalse(chart.need(from: Towns.edinburgh, now: now).standsFirm)
        var budget = SurveyBudget(perSurvey: 1_000, perMinute: 1_000)
        sound(&chart, from: Towns.edinburgh, now: now, source: source, budget: &budget, ring: false)
        let need = chart.need(from: Towns.edinburgh, now: now)
        XCTAssertTrue(need.standsFirm)
        // And the chart's pick is the true nearest.
        let truth = PubSelector.rank(source.pubs, from: Towns.edinburgh, now: now, maxDistance: Survey.reach).first?.pub.id
        let charted = PubSelector.rank(chart.candidates(from: Towns.edinburgh, now: now), from: Towns.edinburgh, now: now, maxDistance: Survey.reach).first?.pub.id
        XCTAssertEqual(charted, truth)
    }

    func testTheChartsPickMatchesTheTruthEverywhereAlongAWalk() {
        for traits in [SourceTraits.googlePlaces, .appleMaps] {
            let source = FakeSource(pubs: Towns.city(traits.nearestFirst ? .googlePlaces : .appleMaps), traits: traits)
            var chart = Chart(origin: Towns.edinburgh, surveyedAt: now, traits: traits)
            var budget = SurveyBudget(perSurvey: 10_000, perMinute: 10_000)
            for step in 0...20 {
                let here = offset(Towns.edinburgh, north: Double(step) * 130, east: Double(step) * 60)
                sound(&chart, from: here, now: now, source: source, budget: &budget)
                let truth = PubSelector.rank(source.pubs, from: here, now: now, maxDistance: Survey.reach).first?.pub.id
                let charted = PubSelector.rank(chart.candidates(from: here, now: now), from: here, now: now, maxDistance: Survey.reach).first?.pub.id
                XCTAssertEqual(charted, truth, "step \(step), \(traits.nearestFirst ? "Google" : "Apple")")
            }
        }
    }

    func testTheWantedTilesComeNearestFirst() {
        var chart = Chart(origin: Towns.edinburgh, surveyedAt: now, traits: .appleMaps)
        let source = FakeSource(pubs: Towns.city(.appleMaps), traits: .appleMaps)
        chart.record(.root, found: source.answer(chart.area(for: .root), frame: chart.frame))
        let here = offset(Towns.edinburgh, north: 300, east: 200)
        let wanted = chart.wanted(around: here, radius: 3_000)
        let p = chart.frame.point(here)
        XCTAssertEqual(wanted.map { $0.distance(to: p) }, wanted.map { $0.distance(to: p) }.sorted())
    }

    func testTheCountrysideIsChartedInOneSounding() {
        let source = FakeSource(pubs: Towns.country(.googlePlaces), traits: .googlePlaces)
        var chart = Chart(origin: Towns.kirkwall, surveyedAt: now, traits: .googlePlaces)
        var budget = SurveyBudget.googlePlaces
        XCTAssertEqual(sound(&chart, from: Towns.kirkwall, now: now, source: source, budget: &budget), 1)
        XCTAssertEqual(chart.soundRadius(from: Towns.kirkwall), Survey.radius, accuracy: 1)
        XCTAssertEqual(chart.count(within: Survey.radius, of: Towns.kirkwall), 16)
    }

    func testTheSoundRadiusIsTheDistanceToTheNearestUnchartedTile() {
        let source = FakeSource(pubs: Towns.city(.googlePlaces), traits: .googlePlaces)
        var chart = Chart(origin: Towns.edinburgh, surveyedAt: now, traits: .googlePlaces)
        var budget = SurveyBudget(perSurvey: 1_000, perMinute: 1_000)
        sound(&chart, from: Towns.edinburgh, now: now, source: source, budget: &budget)
        let r = chart.soundRadius(from: Towns.edinburgh)
        XCTAssertGreaterThanOrEqual(r, try XCTUnwrap(chart.needRadius(from: Towns.edinburgh, now: now)))
        // Every pub within it is charted.
        let within = source.pubs.filter { Geo.distance(from: Towns.edinburgh, to: $0.coordinate) < r - 20 }
        XCTAssertTrue(within.allSatisfy { chart.pubs[$0.id] != nil })
    }

    // MARK: Hours

    func testHoursChartedEarlierAreReadForNow() {
        let open = Pub(id: "o", name: "O", coordinate: Towns.kirkwall, isOpen: true, closesAt: now.addingTimeInterval(3600), source: .googlePlaces)
        XCTAssertEqual(open.asOf(now).isOpen, true)
        XCTAssertEqual(open.asOf(now.addingTimeInterval(3601)).isOpen, false)
        let shut = Pub(id: "s", name: "S", coordinate: Towns.kirkwall, isOpen: false, opensAt: now.addingTimeInterval(1800), source: .googlePlaces)
        XCTAssertEqual(shut.asOf(now).isOpen, false)
        let later = shut.asOf(now.addingTimeInterval(1800))
        XCTAssertEqual(later.isOpen, true)
        XCTAssertNil(later.closesAt, "its closing time isn't known")
        let apple = Pub(id: "a", name: "A", coordinate: Towns.kirkwall, source: .appleMaps)
        XCTAssertNil(apple.asOf(now).isOpen)
    }

    func testNextOpenTimeIsDecoded() throws {
        let json = #"{"places":[{"id":"x","displayName":{"text":"The Bothy"},"location":{"latitude":58.98,"longitude":-2.96},"currentOpeningHours":{"openNow":false,"nextOpenTime":"2026-12-23T17:00:00Z"}}]}"#
        let pubs = try GooglePlaces.decodePubs(from: Data(json.utf8))
        XCTAssertEqual(pubs.first?.isOpen, false)
        XCTAssertEqual(pubs.first?.opensAt, GooglePlaces.parseDate("2026-12-23T17:00:00Z"))
        XCTAssertTrue(GooglePlaces.fieldMask.contains("places.currentOpeningHours.nextOpenTime"))
    }

    // MARK: When to survey again

    func testNoChartMeansAFirstSurvey() {
        XCTAssertEqual(ChartPolicy.resurvey(nil, from: Towns.kirkwall, now: now, in: london), .first)
    }

    func testASoundChartIsKept() {
        var chart = Chart(origin: Towns.kirkwall, surveyedAt: now, traits: .googlePlaces)
        chart.record(.root, found: Towns.country(.googlePlaces))
        XCTAssertNil(ChartPolicy.resurvey(chart, from: offset(Towns.kirkwall, north: 600, east: 0), now: now.addingTimeInterval(600), in: london))
    }

    func testSixInTheMorningStartsANewChart() {
        let evening = Date(timeIntervalSince1970: 1_798_052_400) // 2026-12-23 19:00 UTC
        var chart = Chart(origin: Towns.kirkwall, surveyedAt: evening, traits: .googlePlaces)
        chart.record(.root, found: Towns.country(.googlePlaces))
        XCTAssertNil(ChartPolicy.resurvey(chart, from: Towns.kirkwall, now: evening.addingTimeInterval(3 * 3600), in: london))
        let sixAM = Date(timeIntervalSince1970: 1_798_092_000) // 2026-12-24 06:00 UTC
        XCTAssertEqual(ChartPolicy.resurvey(chart, from: Towns.kirkwall, now: sixAM, in: london), .newNight)
    }

    func testAChartAgesOutAfterFourHours() {
        let evening = Date(timeIntervalSince1970: 1_798_045_200) // 17:00 UTC
        var chart = Chart(origin: Towns.kirkwall, surveyedAt: evening, traits: .googlePlaces)
        chart.record(.root, found: Towns.country(.googlePlaces))
        XCTAssertNil(ChartPolicy.resurvey(chart, from: Towns.kirkwall, now: evening.addingTimeInterval(4 * 3600 - 1), in: london))
        XCTAssertEqual(ChartPolicy.resurvey(chart, from: Towns.kirkwall, now: evening.addingTimeInterval(4 * 3600 + 1), in: london), .aged)
    }

    func testLeavingTheChartedWatersStartsANewChart() {
        var chart = Chart(origin: Towns.kirkwall, surveyedAt: now, traits: .googlePlaces)
        chart.record(.root, found: Towns.country(.googlePlaces))
        // Short of Finstown, 9 km out: its pub, 1 km on, and the ring all fit in the chart.
        let short = offset(Towns.kirkwall, north: 1_000, east: -8_000)
        XCTAssertNil(ChartPolicy.resurvey(chart, from: short, now: now, in: london))
        // Past it, 9.4 km out: the pub is 400 m back, but the ring reaches past the edge.
        let past = offset(Towns.kirkwall, north: 1_000, east: -9_400)
        XCTAssertEqual(ChartPolicy.resurvey(chart, from: past, now: now, in: london), .leftChart)
    }

    func testWithNothingOpenTheChartHoldsForTwoKilometres() {
        var chart = Chart(origin: Towns.kirkwall, surveyedAt: now, traits: .googlePlaces)
        chart.record(.root, found: [])
        XCTAssertNil(ChartPolicy.resurvey(chart, from: offset(Towns.kirkwall, north: 1_900, east: 0), now: now, in: london))
        XCTAssertEqual(ChartPolicy.resurvey(chart, from: offset(Towns.kirkwall, north: 2_100, east: 0), now: now, in: london), .leftChart)
    }

    // MARK: Reach and passage (defaults, CLAUDE.md)

    func testTheSurveyNeverReachesPastTodaysWidestSearch() {
        XCTAssertLessThanOrEqual(Survey.radius, Survey.reach)
        XCTAssertEqual(Survey.reach, 12_000, "the widest search, AppModel.searchRadii.last")
        // A pub 11 km from you but inside the chart can be offered; one 13 km away can't.
        var chart = Chart(origin: Towns.kirkwall, surveyedAt: now, traits: .googlePlaces)
        let a = Pub(id: "a", name: "A", coordinate: offset(Towns.kirkwall, north: 9_500, east: 0), source: .googlePlaces)
        chart.record(.root, found: [a])
        XCTAssertEqual(chart.candidates(from: offset(Towns.kirkwall, north: -1_500, east: 0), now: now).count, 1)
        XCTAssertEqual(chart.candidates(from: offset(Towns.kirkwall, north: -3_600, east: 0), now: now).count, 0)
    }

    func testThePassageNeverChangesTheChart() {
        // Nothing in the survey takes a passage: the same tiles are wanted on foot and by road.
        let source = FakeSource(pubs: Towns.city(.googlePlaces), traits: .googlePlaces)
        var chart = Chart(origin: Towns.edinburgh, surveyedAt: now, traits: .googlePlaces)
        chart.record(.root, found: source.answer(chart.area(for: .root), frame: chart.frame))
        let a = chart.need(from: Towns.edinburgh, now: now)
        let b = chart.need(from: Towns.edinburgh, now: now)
        XCTAssertEqual(a, b)
        XCTAssertEqual(Survey.ring, 500, "one ring for both passages")
        XCTAssertEqual(SourceTraits.appleMaps.ring, Survey.ring)
        XCTAssertEqual(SourceTraits.googlePlaces.ring, 0, "Google bills each request")
    }

    // MARK: Budget

    func testGooglesBudgetAlsoCapsANight() {
        var budget = SurveyBudget(perSurvey: 100, perMinute: 100, perNight: 4)
        XCTAssertEqual((0..<3).filter { _ in budget.take(at: now) }.count, 3)
        budget.startSurvey()
        XCTAssertEqual((0..<3).filter { _ in budget.take(at: now.addingTimeInterval(60)) }.count, 1, "four a night")
        budget.startNight()
        XCTAssertTrue(budget.take(at: now.addingTimeInterval(120)))
        XCTAssertNil(SurveyBudget.appleMaps.perNight)
        XCTAssertEqual(SurveyBudget.googlePlaces.perNight, 120)
    }

    func testSoundingsGoUnderfootFirstThenFirmOnlyForAPickThenAhead() {
        let a = TileKey(level: 7, ix: 64, iy: 64), b = TileKey(level: 6, ix: 30, iy: 30), c = TileKey(level: 5, ix: 1, iy: 1)
        let need = Need(radius: 300, underfoot: [a], firm: [b], ahead: [c])
        XCTAssertEqual(need.next(pickPending: true), a)
        let firmOnly = Need(radius: 300, underfoot: [], firm: [b], ahead: [c])
        XCTAssertEqual(firmOnly.next(pickPending: true), b)
        XCTAssertEqual(firmOnly.next(pickPending: false), c, "no pick waiting: the firm disc can wait, the ring can't")
        XCTAssertNil(Need(radius: 300, underfoot: [], firm: [b], ahead: []).next(pickPending: false))
        XCTAssertFalse(firmOnly.standsFirm)
    }

    func testTheBudgetCapsASurveyAndAMinute() {
        var budget = SurveyBudget(perSurvey: 5, perMinute: 3)
        XCTAssertEqual((0..<5).filter { _ in budget.take(at: now) }.count, 3)
        XCTAssertEqual((0..<5).filter { _ in budget.take(at: now.addingTimeInterval(61)) }.count, 2, "five a survey")
        budget.startSurvey()
        XCTAssertTrue(budget.take(at: now.addingTimeInterval(130)))
        budget.throttled(at: now.addingTimeInterval(130))
        XCTAssertFalse(budget.take(at: now.addingTimeInterval(150)))
        XCTAssertTrue(budget.take(at: now.addingTimeInterval(191)))
    }

    // MARK: Words

    func testSurveyCopyIsReadoutsWithNoDrivingDrinkOrStreaks() {
        for line in SurveyText.all {
            let l = line.lowercased()
            for word in ["drive", "drink", "streak"] {
                XCTAssertFalse(l.contains(word), "\"\(line)\" says \(word)")
            }
        }
        XCTAssertEqual(SurveyText.sounding(done: 3, of: 7), "Taking soundings\u{00A0}· 3 of 7")
        XCTAssertEqual(SurveyText.sounding(done: 8, of: 7), "Taking soundings\u{00A0}· 8 of 8", "never more done than in all")
        XCTAssertEqual(SurveyText.readout(time: "21:12", radius: "5.4 sea miles", pubs: 5), "Surveyed 21:12\u{00A0}· 5.4 sea miles round you\u{00A0}· 5 pubs.")
        XCTAssertEqual(SurveyText.readout(time: "18:42", radius: "300 m", pubs: 1), "Surveyed 18:42\u{00A0}· 300 m round you\u{00A0}· 1 pub.")
    }

    // MARK: As built

    func testAFullSoundingIsSaturatedWhateverItsCount() {
        // Apple's text search: "pub" came back full though the two queries
        // together returned fewer than a cap's worth once merged.
        var chart = Chart(origin: Towns.edinburgh, surveyedAt: now, traits: .appleMaps)
        let few = Array(Towns.city(.appleMaps).prefix(4))
        chart.record(.root, found: few, full: true, requests: 1)
        XCTAssertEqual(chart.states[.root], .saturated(results: 4))
        XCTAssertEqual(chart.requests, 1, "what the sounding really cost")
        var other = Chart(origin: Towns.edinburgh, surveyedAt: now, traits: .appleMaps)
        other.record(.root, found: Array(Towns.city(.appleMaps).prefix(30)), full: false, requests: 2)
        XCTAssertEqual(other.states[.root], .complete, "the source says it wasn't full: two queries' worth merged")
    }

    func testACarriedPubIsDroppedOnceItsGroundIsChartedWithoutIt() {
        let gone = Pub(id: "gone", name: "Gone", coordinate: offset(Towns.kirkwall, north: 300, east: 0), source: .googlePlaces)
        let stays = Pub(id: "stays", name: "Stays", coordinate: offset(Towns.kirkwall, north: -300, east: 0), source: .googlePlaces)
        var chart = Chart(origin: Towns.kirkwall, surveyedAt: now, traits: .googlePlaces, carrying: [gone, stays])
        XCTAssertEqual(chart.candidates(from: Towns.kirkwall, now: now).count, 2, "carried pubs keep the needle steady meanwhile")
        XCTAssertEqual(chart.carried, ["gone", "stays"])
        chart.record(.root, found: [stays])
        XCTAssertNil(chart.pubs["gone"], "its ground is charted and it wasn't there")
        XCTAssertNotNil(chart.pubs["stays"])
        XCTAssertTrue(chart.carried.isEmpty)
    }

    func testACarriedPubOnGroundNotYetChartedStays() {
        let pubs = Towns.city(.googlePlaces)
        let far = Pub(id: "far", name: "Far", coordinate: offset(Towns.edinburgh, north: 6_000, east: 0), source: .googlePlaces)
        var chart = Chart(origin: Towns.edinburgh, surveyedAt: now, traits: .googlePlaces, carrying: [far])
        let source = FakeSource(pubs: pubs, traits: .googlePlaces)
        chart.record(.root, found: source.answer(chart.area(for: .root), frame: chart.frame))
        XCTAssertNotNil(chart.pubs["far"], "a full sounding near the middle says nothing about 6 km out")
        let outside = Pub(id: "outside", name: "Outside", coordinate: offset(Towns.edinburgh, north: 10_500, east: 0), source: .googlePlaces)
        XCTAssertTrue(Chart(origin: Towns.edinburgh, surveyedAt: now, traits: .googlePlaces, carrying: [outside]).pubs.isEmpty, "nothing is carried past the new chart's edge")
    }

    func testTheQueueRunsUnderfootThenFirmThenAhead() {
        let a = TileKey(level: 7, ix: 64, iy: 64), b = TileKey(level: 6, ix: 30, iy: 30), c = TileKey(level: 5, ix: 1, iy: 1)
        let need = Need(radius: 300, underfoot: [a], firm: [b], ahead: [c])
        XCTAssertEqual(need.queue(pickPending: true), [a, b, c])
        XCTAssertEqual(need.queue(pickPending: false), [a, c])
        XCTAssertEqual(need.toCount(pickPending: true), 2, "the ring is sounded without a word")
        XCTAssertEqual(need.toCount(pickPending: false), 1)
    }

    func testGooglesCapIsWhatTheRequestAsksFor() throws {
        let body = try GooglePlaces.requestBody(center: Towns.kirkwall, radius: 500, types: GooglePlaces.preferredTypes)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(json["maxResultCount"] as? Int, SourceTraits.googlePlaces.cap)
        XCTAssertEqual(json["rankPreference"] as? String, "DISTANCE", "the vouched disc leans on nearest-first")
    }

    func testWithNothingOpenAPickWaitsForTwoKilometresOnly() {
        let shut = Towns.city(.googlePlaces).map { p -> Pub in var q = p; q.isOpen = false; return q }
        var chart = Chart(origin: Towns.edinburgh, surveyedAt: now, traits: .googlePlaces)
        chart.record(.root, found: FakeSource(pubs: shut, traits: .googlePlaces).answer(chart.area(for: .root), frame: chart.frame))
        let need = chart.need(from: Towns.edinburgh, now: now)
        XCTAssertNil(need.radius)
        let p = chart.frame.point(Towns.edinburgh)
        XCTAssertFalse(need.firm.isEmpty)
        XCTAssertTrue(need.firm.allSatisfy { $0.distance(to: p) <= Survey.emptyFirm })
        XCTAssertEqual(Survey.emptyFirm, Survey.emptyDrift, "charted as far as the chart is trusted with nothing open")
    }

    func testTheObservedCapPicksRightWhateverApplesRealCap() {
        for realCap in [10, 25] {
            let source = FakeSource(pubs: Towns.city(.appleMaps), traits: .appleMaps, realCap: realCap)
            var chart = Chart(origin: Towns.edinburgh, surveyedAt: now, traits: .appleMaps)
            var budget = SurveyBudget(perSurvey: 10_000, perMinute: 10_000)
            let observed = CapBox()
            for step in 0...20 {
                let here = offset(Towns.edinburgh, north: Double(step) * 130, east: Double(step) * 60)
                sound(&chart, from: here, now: now, source: source, budget: &budget, observed: observed)
                let truth = PubSelector.rank(source.pubs, from: here, now: now, maxDistance: Survey.reach).first?.pub.id
                let charted = PubSelector.rank(chart.candidates(from: here, now: now), from: here, now: now, maxDistance: Survey.reach).first?.pub.id
                XCTAssertEqual(charted, truth, "real cap \(realCap), step \(step)")
            }
            XCTAssertEqual(observed.cap.fullAt, realCap, "it settles on the real cap")
        }
    }

    func testAnAssumedCapAboveTheRealOneLosesPubs() {
        // Why fullness isn't judged at a guessed 25: if Apple really gives 10,
        // a full answer of 10 reads as complete and pubs are left out.
        let source = FakeSource(pubs: Towns.city(.appleMaps), traits: .appleMaps, realCap: 10)
        var chart = Chart(origin: Towns.edinburgh, surveyedAt: now, traits: .appleMaps)
        var budget = SurveyBudget(perSurvey: 10_000, perMinute: 10_000)
        var wrong = 0
        for step in 0...20 {
            let here = offset(Towns.edinburgh, north: Double(step) * 130, east: Double(step) * 60)
            sound(&chart, from: here, now: now, source: source, budget: &budget)
            let truth = PubSelector.rank(source.pubs, from: here, now: now, maxDistance: Survey.reach).first?.pub.id
            let charted = PubSelector.rank(chart.candidates(from: here, now: now), from: here, now: now, maxDistance: Survey.reach).first?.pub.id
            if charted != truth { wrong += 1 }
        }
        XCTAssertGreaterThan(wrong, 0)
    }

    func testTheObservedCapNeverCallsACappedAnswerComplete() {
        var cap = ObservedCap()
        XCTAssertEqual(cap.fullAt, 10, "the lowest figure reported, until more is seen")
        XCTAssertFalse(cap.isFull([7]))
        XCTAssertTrue(cap.isFull([17]), "longer than anything seen: maybe capped")
        XCTAssertFalse(cap.isFull([16, 3]), "shorter than one already seen: not capped")
        XCTAssertTrue(cap.isFull([25]))
        XCTAssertTrue(cap.isFull([25, 4]), "either query full makes the sounding full")
        XCTAssertFalse(cap.isFull([24]))
    }

    func testABudgetTakesAWholeSoundingOrNothing() {
        var budget = SurveyBudget(perSurvey: 3, perMinute: 100)
        XCTAssertTrue(budget.take(2, at: now))
        XCTAssertFalse(budget.take(2, at: now), "one left: a two-request sounding waits")
        XCTAssertTrue(budget.take(1, at: now))
        XCTAssertEqual(budget.spentThisSurvey, 3)
        budget.spend(1, at: now)
        XCTAssertEqual(budget.spentThisSurvey, 4, "a second query that went is counted, even over")
    }

    func testAThrottledBudgetSaysWhenToTryAgain() {
        var budget = SurveyBudget.googlePlaces
        XCTAssertNil(budget.resumesAt(after: now))
        budget.throttled(at: now)
        XCTAssertEqual(budget.resumesAt(after: now), now.addingTimeInterval(60))
        budget.throttled(at: now.addingTimeInterval(60))
        XCTAssertEqual(budget.resumesAt(after: now.addingTimeInterval(60)), now.addingTimeInterval(180), "doubling, to ten minutes")
        XCTAssertNil(budget.resumesAt(after: now.addingTimeInterval(181)))
    }

    func testABudgetSaysWhenItCanNextGo() {
        var budget = SurveyBudget(perSurvey: 5, perMinute: 2)
        XCTAssertEqual(budget.nextChance(after: now), now, "free to go")
        XCTAssertTrue(budget.take(at: now))
        XCTAssertTrue(budget.take(at: now.addingTimeInterval(10)))
        XCTAssertFalse(budget.take(at: now.addingTimeInterval(20)))
        XCTAssertEqual(budget.nextChance(after: now.addingTimeInterval(20)), now.addingTimeInterval(60), "when the minute's first ages out")
        XCTAssertTrue(budget.take(at: now.addingTimeInterval(60)), "and it does go then")
        budget.throttled(at: now.addingTimeInterval(61))
        XCTAssertEqual(budget.nextChance(after: now.addingTimeInterval(62)), now.addingTimeInterval(121), "a throttle holds it longer")
        XCTAssertTrue(budget.take(at: now.addingTimeInterval(121)))
        XCTAssertTrue(budget.take(at: now.addingTimeInterval(122)))
        XCTAssertNil(budget.nextChance(after: now.addingTimeInterval(300)), "the survey's five are spent: nothing to wait for")
        var night = SurveyBudget(perSurvey: 10, perMinute: 10, perNight: 1)
        XCTAssertTrue(night.take(at: now))
        night.startSurvey()
        XCTAssertNil(night.nextChance(after: now.addingTimeInterval(3600)), "nor when the night's are")
    }

    func testTheSoundRadiusLooksPastSquaresNeverSoundedWhole() {
        // Apple: no vouched discs, and the big squares round you are never
        // sounded whole (their children are), so the readout must look inside
        // them rather than call them uncharted.
        let source = FakeSource(pubs: Towns.city(.appleMaps), traits: .appleMaps)
        var chart = Chart(origin: Towns.edinburgh, surveyedAt: now, traits: .appleMaps)
        var budget = SurveyBudget(perSurvey: 1_000, perMinute: 1_000)
        sound(&chart, from: Towns.edinburgh, now: now, source: source, budget: &budget)
        let r = chart.soundRadius(from: Towns.edinburgh)
        XCTAssertGreaterThanOrEqual(r, try XCTUnwrap(chart.needRadius(from: Towns.edinburgh, now: now)), "the firm disc and the ring are charted")
        let within = source.pubs.filter { Geo.distance(from: Towns.edinburgh, to: $0.coordinate) < r - 20 }
        XCTAssertFalse(within.isEmpty)
        XCTAssertTrue(within.allSatisfy { chart.pubs[$0.id] != nil }, "every pub within it is charted")
    }

    func testAFarPubDoesNotSurveyAgainOnTheSpot() {
        // The nearest open pub 9 km off: its need (11.25 km) fits no chart, so
        // a new chart from where you stand would be the same chart. It's
        // surveyed again only once you've drifted, as with nothing open.
        let far = Pub(id: "far", name: "Far", coordinate: offset(Towns.kirkwall, north: 9_000, east: 0), isOpen: true, source: .googlePlaces)
        for traits in [SourceTraits.appleMaps, .googlePlaces] {
            var chart = Chart(origin: Towns.kirkwall, surveyedAt: now, traits: traits)
            chart.record(.root, found: [far], full: false, requests: 1)
            XCTAssertNil(ChartPolicy.resurvey(chart, from: Towns.kirkwall, now: now, in: london), "not where it was surveyed")
            XCTAssertNil(ChartPolicy.resurvey(chart, from: offset(Towns.kirkwall, north: 0, east: 1_500), now: now, in: london))
            XCTAssertEqual(ChartPolicy.resurvey(chart, from: offset(Towns.kirkwall, north: 0, east: -2_500), now: now, in: london), .leftChart)
        }
    }

    func testAGoogleAnswerIsFullByWhatCameBackNotWhatWasKept() throws {
        // Twenty places, one of them shut for good: Google gave its most, so
        // there may be more, though only nineteen pubs are kept.
        let places = (0..<20).map { i in
            #"{"id":"p\#(i)","displayName":{"text":"Pub \#(i)"},"location":{"latitude":58.98,"longitude":-2.96},"businessStatus":"\#(i == 7 ? "CLOSED_PERMANENTLY" : "OPERATIONAL")"}"#
        }
        let json = #"{"places":["# + places.joined(separator: ",") + "]}"
        let answer = try GooglePlaces.decodeAnswer(from: Data(json.utf8))
        XCTAssertEqual(answer.pubs.count, 19)
        XCTAssertEqual(answer.returned, 20)
        XCTAssertTrue(answer.returned >= SourceTraits.googlePlaces.cap, "full, so its tile is split rather than called complete")
        XCTAssertEqual(try GooglePlaces.decodeAnswer(from: Data("{}".utf8)).returned, 0)
    }

    // MARK: Failures, carried pubs and a pick cut short (review fixes)

    func testAFailedSoundingWaitsLongerEachTimeAndGivesBackWhatItCostNothing() {
        var budget = SurveyBudget.googlePlaces
        var t = now
        var waits: [TimeInterval] = []
        // An evening without signal: each try takes a request, fails, and gives it back.
        for _ in 0..<12 {
            XCTAssertTrue(budget.take(at: t))
            budget.refund(1)
            let next = budget.failed(at: t)
            waits.append(next.timeIntervalSince(t))
            t = next
        }
        XCTAssertEqual(Array(waits.prefix(6)), [30, 60, 120, 240, 300, 300], "30 s, doubling, to five minutes")
        XCTAssertEqual(waits.last, 300)
        XCTAssertEqual(budget.spentThisSurvey, 0, "nothing reached the source, so nothing is spent")
        XCTAssertEqual(budget.spentThisNight, 0)
        XCTAssertEqual(budget.nextChance(after: t), t, "so the survey can still go when the signal comes back")
        budget.succeeded()
        XCTAssertEqual(budget.failed(at: t), t.addingTimeInterval(30), "a sounding that comes back starts the wait again")
        budget.refund(5)
        XCTAssertEqual(budget.spentThisSurvey, 0, "never below nothing")
    }

    func testTheNightsAllowanceSaysWhenItsSpent() {
        var budget = SurveyBudget(perSurvey: 10, perMinute: 10, perNight: 2)
        XCTAssertFalse(budget.nightSpent)
        XCTAssertTrue(budget.take(at: now))
        XCTAssertTrue(budget.take(at: now))
        XCTAssertTrue(budget.nightSpent)
        budget.startSurvey()
        XCTAssertTrue(budget.nightSpent, "a new chart doesn't bring the night's back")
        budget.startNight()
        XCTAssertFalse(budget.nightSpent)
        XCTAssertFalse(SurveyBudget.appleMaps.nightSpent, "Apple has no night's allowance")
    }

    func testCarriedPubsAreLetGoOnceTheNewChartStandsFirm() {
        // Google charted a pub 6 km out at 18:00. Four hours on, the new chart
        // carries it; Google sounds no ring, so its ground is never charted
        // again. Once the new chart stands firm round you it goes, all but the
        // needle's own pub.
        let pubs = Towns.city(.googlePlaces)
        let far = Pub(id: "far", name: "Far", coordinate: offset(Towns.edinburgh, north: 6_000, east: 0), source: .googlePlaces)
        let kept = Pub(id: "kept", name: "Kept", coordinate: offset(Towns.edinburgh, north: -6_000, east: 0), source: .googlePlaces)
        var chart = Chart(origin: Towns.edinburgh, surveyedAt: now, traits: .googlePlaces, carrying: [far, kept])
        XCTAssertFalse(chart.letGoOfCarried(from: Towns.edinburgh, now: now), "not before the new chart has a sounding")
        let source = FakeSource(pubs: pubs, traits: .googlePlaces)
        chart.record(.root, found: source.answer(chart.area(for: .root), frame: chart.frame))
        XCTAssertFalse(chart.need(from: Towns.edinburgh, now: now).standsFirm)
        XCTAssertFalse(chart.letGoOfCarried(from: Towns.edinburgh, now: now), "nor before it stands firm")
        XCTAssertNotNil(chart.pubs["far"])
        var budget = SurveyBudget(perSurvey: 1_000, perMinute: 1_000)
        sound(&chart, from: Towns.edinburgh, now: now, source: source, budget: &budget, ring: false)
        XCTAssertTrue(chart.need(from: Towns.edinburgh, now: now).standsFirm)
        XCTAssertNotNil(chart.pubs["far"], "its ground still isn't charted")
        XCTAssertTrue(chart.letGoOfCarried(from: Towns.edinburgh, now: now, keeping: "kept"))
        XCTAssertNil(chart.pubs["far"], "let go once the chart stands")
        XCTAssertNotNil(chart.pubs["kept"], "the needle's own pub stays until its ground is charted")
        XCTAssertEqual(chart.carried, ["kept"])
        XCTAssertFalse(chart.letGoOfCarried(from: Towns.edinburgh, now: now, keeping: "kept"), "nothing else to let go")
    }

    func testAPickCutShortFindsTheBestPubOnceTheFirmDiscIsSounded() {
        // Google late at night, 1 pub in 50 open: the first bearing needs about
        // 20 soundings, and Google's minute allows 10. The pick is taken from
        // what's charted after those; sounding the firm disc on after it, as
        // the minute allows, finds the nearest open pub within the survey's 40.
        let here = Towns.edinburgh
        let pubs = Towns.city(.googlePlaces).enumerated().map { i, p -> Pub in var q = p; q.isOpen = i % 50 == 0; return q }
        let source = FakeSource(pubs: pubs, traits: .googlePlaces)
        var chart = Chart(origin: here, surveyedAt: now, traits: .googlePlaces)
        var budget = SurveyBudget.googlePlaces
        var t = now
        while let tile = chart.need(from: here, now: now).next(pickPending: true), budget.take(at: t) {
            chart.record(tile, found: source.answer(chart.area(for: tile), frame: chart.frame))
            t = t.addingTimeInterval(0.4)
        }
        XCTAssertEqual(chart.soundings, 10, "the minute's allowance")
        XCTAssertFalse(chart.need(from: here, now: now).standsFirm, "the pick is taken before the chart stands")
        let truth = PubSelector.rank(pubs, from: here, now: now, maxDistance: Survey.reach).first
        let cutShort = PubSelector.rank(chart.candidates(from: here, now: now), from: here, now: now, maxDistance: Survey.reach).first
        XCTAssertNotEqual(cutShort?.pub.id, truth?.pub.id, "the partial chart offers a farther pub")
        // The minute comes round: the firm disc is sounded on.
        let resumed = budget.nextChance(after: t)
        XCTAssertNotNil(resumed)
        t = resumed ?? t
        while let tile = chart.need(from: here, now: now).next(pickPending: true), budget.take(at: t) {
            chart.record(tile, found: source.answer(chart.area(for: tile), frame: chart.frame))
            t = t.addingTimeInterval(0.4)
            if let at = budget.nextChance(after: t), at > t { t = at }
        }
        XCTAssertTrue(chart.need(from: here, now: now).standsFirm, "the firm disc stands within the survey's allowance")
        XCTAssertLessThanOrEqual(budget.spentThisSurvey, SurveyBudget.googlePlaces.perSurvey)
        let settled = PubSelector.rank(chart.candidates(from: here, now: now), from: here, now: now, maxDistance: Survey.reach).first
        XCTAssertEqual(settled?.pub.id, truth?.pub.id, "and the best pub is found, for the needle to move to once")
    }

    // MARK: Bursts, spent allowances, skipped queries and fresh fixes (third review)

    func testABurstOfFailedSoundingsCountsAsOneAttempt() {
        // Apple has three soundings out; offline, all three fail together.
        // Each burst is one attempt: the waits are the README's, whether one
        // or three were out.
        for out in [1, 3] {
            var budget = SurveyBudget.appleMaps
            var t = now
            var waits: [TimeInterval] = []
            for _ in 0..<7 {
                for _ in 0..<out { XCTAssertTrue(budget.take(at: t)) }
                var retry = t
                for i in 0..<out {
                    budget.refund(1)
                    retry = budget.failed(at: t.addingTimeInterval(Double(i) * 0.5))
                }
                waits.append(retry.timeIntervalSince(t))
                t = retry
            }
            XCTAssertEqual(waits, [30, 60, 120, 240, 300, 300, 300], "\(out) out: 30 s, then 1, 2, 4 and 5 minutes")
        }
        var budget = SurveyBudget.appleMaps
        let first = budget.failed(at: now)
        XCTAssertEqual(budget.failed(at: now.addingTimeInterval(29)), first, "a failure before the retry is part of the same attempt")
        XCTAssertEqual(budget.failed(at: first), first.addingTimeInterval(60), "the retry's own failure is the next attempt")
        budget.succeeded()
        XCTAssertEqual(budget.failed(at: now.addingTimeInterval(100)), now.addingTimeInterval(130), "a success starts the waits again")
        budget.waiveRetry()
        XCTAssertEqual(budget.failed(at: now.addingTimeInterval(101)), now.addingTimeInterval(131), "so does a survey by hand or a new key")
    }

    func testASoundingThatSkippedBarsDoesNotDropACarriedPub() {
        // Apple asks "bar" only when "pub" found fewer than 10. A square whose
        // "pub" answer was long enough is charted, but can't say a bar carried
        // from the last chart (the needle's own, say) has gone.
        let bar = Pub(id: "bar", name: "The Needle's Bar", coordinate: offset(Towns.kirkwall, north: 300, east: 0), source: .appleMaps)
        let shut = Pub(id: "shut", name: "Shut", coordinate: offset(Towns.kirkwall, north: -300, east: 0), source: .appleMaps)
        var chart = Chart(origin: Towns.kirkwall, surveyedAt: now, traits: .appleMaps, carrying: [bar, shut])
        chart.record(.root, found: [], full: true, requests: 1, askedEverything: false)
        func square(_ pub: Pub) -> TileKey {
            chart.finestTile(at: chart.frame.point(pub.coordinate)).parent!.parent!
        }
        let barSquare = square(bar), shutSquare = square(shut)
        XCTAssertNotEqual(barSquare, shutSquare)
        let fifteen = (0..<15).map { i in
            Pub(id: "pub-\(i)", name: "Pub \(i)", coordinate: offset(bar.coordinate, north: Double(i) * 5, east: 40), source: .appleMaps)
        }
        // "pub" came back with 15, short of the 25 already seen: complete, no "bar" asked.
        chart.record(barSquare, found: fifteen, full: false, requests: 1, askedEverything: false)
        XCTAssertEqual(chart.states[barSquare], .complete, "charted, at no extra request")
        XCTAssertTrue(chart.wanted(around: bar.coordinate, radius: 100).allSatisfy { $0 != barSquare && !barSquare.children.contains($0) })
        XCTAssertNotNil(chart.pubs["bar"], "the skipped query might have found it")
        XCTAssertTrue(chart.carried.contains("bar"))
        // Both queries asked over the other square: its carried pub has gone.
        chart.record(shutSquare, found: [], full: false, requests: 2)
        XCTAssertNil(chart.pubs["shut"])
        XCTAssertNotNil(chart.pubs["bar"], "and a later sounding elsewhere doesn't drop it either")
        XCTAssertEqual(chart.requests, 4)
    }

    func testTheRingNeverReachesIntoTheSurveysLastTenRequests() {
        let a = TileKey(level: 7, ix: 64, iy: 64), b = TileKey(level: 6, ix: 30, iy: 30), c = TileKey(level: 5, ix: 1, iy: 1)
        let need = Need(radius: 300, underfoot: [a], firm: [b], ahead: [c])
        XCTAssertEqual(need.queue(pickPending: true), [a, b, c], "the ring last, so its sounding can stop at the reserve")
        // Apple: a sounding takes one request before it goes and may ask
        // "bar" once answered. With 12 left, one ring sounding may go: even
        // asking "bar" it leaves 10. With it out, no other may.
        var apple = SurveyBudget.appleMaps
        var t = now
        for _ in 0..<68 {
            XCTAssertTrue(apple.take(at: t))
            t = t.addingTimeInterval(10)
        }
        XCTAssertEqual(apple.requestsLeft, 12)
        XCTAssertTrue(apple.mayRingSound(soundingsOut: 0, requestsPerSounding: 2))
        XCTAssertTrue(apple.take(at: t, requestsPerSounding: 2))
        XCTAssertFalse(apple.mayRingSound(soundingsOut: 1, requestsPerSounding: 2), "the one out may still ask \"bar\"")
        apple.spend(1, at: t)
        XCTAssertEqual(apple.requestsLeft, 10, "kept for underfoot and the pick's disc")
        XCTAssertFalse(apple.mayRingSound(soundingsOut: 0, requestsPerSounding: 2))
        // Three ring squares wanted at once, from anywhere in the survey's
        // last 20: however many go, all asking "bar", 10 are left.
        // (Checked once a batch, from 70 spent three went and left 4.)
        for spent in 60...70 {
            var budget = SurveyBudget.appleMaps
            var at = now
            for _ in 0..<spent {
                XCTAssertTrue(budget.take(at: at))
                at = at.addingTimeInterval(10)
            }
            var out = 0
            while out < 3, budget.mayRingSound(soundingsOut: out, requestsPerSounding: 2),
                  budget.take(at: at, soundingsOut: out, requestsPerSounding: 2) {
                out += 1
            }
            budget.spend(out, at: at)
            XCTAssertGreaterThanOrEqual(budget.requestsLeft, Survey.ringReserve, "from \(spent) spent, \(out) went")
        }
        var google = SurveyBudget.googlePlaces
        for i in 0..<115 {
            if i % 40 == 0 { google.startSurvey() }
            XCTAssertTrue(google.take(at: now.addingTimeInterval(Double(i) * 7)))
        }
        google.startSurvey()
        XCTAssertEqual(google.requestsLeft, 5, "the night's allowance counts too")
    }

    func testASpentSurveyBeginsANewChartWhenTheGroundUnderfootIsUncharted() {
        let source = FakeSource(pubs: Towns.city(.appleMaps), traits: .appleMaps)
        var chart = Chart(origin: Towns.edinburgh, surveyedAt: now, traits: .appleMaps)
        var unlimited = SurveyBudget(perSurvey: 1_000, perMinute: 1_000)
        sound(&chart, from: Towns.edinburgh, now: now, source: source, budget: &unlimited)
        var spent = SurveyBudget.appleMaps
        var t = now
        while spent.take(at: t) { t = t.addingTimeInterval(3) }
        XCTAssertTrue(spent.surveySpent)
        let ahead = offset(Towns.edinburgh, north: 3_000, east: 0)
        XCTAssertFalse(chart.need(from: ahead, now: now).underfoot.isEmpty)
        XCTAssertNil(ChartPolicy.resurvey(chart, from: ahead, now: now, in: london), "without the budget, as before")
        XCTAssertEqual(ChartPolicy.resurvey(chart, from: ahead, now: now, in: london, budget: spent), .spent)
        XCTAssertNil(ChartPolicy.resurvey(chart, from: Towns.edinburgh, now: now, in: london, budget: spent), "underfoot is charted")
        XCTAssertNil(ChartPolicy.resurvey(chart, from: ahead, now: now, in: london, budget: .appleMaps), "the survey can still sound it")
        var night = SurveyBudget(perSurvey: 40, perMinute: 1_000, perNight: 40)
        while night.take(at: now) {}
        XCTAssertNil(ChartPolicy.resurvey(chart, from: ahead, now: now, in: london, budget: night), "nothing could sound it before 06:00")
    }

    func testALongWalkKeepsTheGroundUnderfootCharted() {
        // An evening's walk with Apple through the invented city: to Leith,
        // back, then east to Portobello. Each survey's 80 run out; a new chart
        // carrying the old pubs is begun when the ground underfoot isn't
        // charted, within the minute's 24. (Before: underfoot went uncharted
        // for 39 of the 111 steps once the first 80 were spent.)
        let source = FakeSource(pubs: Towns.city(.appleMaps), traits: .appleMaps)
        let start = Towns.edinburgh
        var chart = Chart(origin: start, surveyedAt: now, traits: .appleMaps)
        var budget = SurveyBudget.appleMaps
        var cap = ObservedCap()
        var t = now
        var charts = 1
        var uncharted: [Double] = []
        var sent: [Date] = []
        for step in 0...110 {
            let metres = Double(step) * 100
            let here = step <= 30 ? offset(start, north: metres, east: metres / 2)
                : step <= 60 ? offset(start, north: 3_000 - (metres - 3_000), east: 1_500 - (metres - 3_000) / 2)
                : offset(start, north: 0, east: metres - 6_000)
            if let reason = ChartPolicy.resurvey(chart, from: here, now: t, in: london, budget: budget) {
                XCTAssertNotEqual(reason, .newNight)
                chart = Chart(origin: here, surveyedAt: t, traits: .appleMaps, carrying: chart.candidates(from: here, now: t))
                budget.startSurvey()
                charts += 1
            }
            // One sounding at a time, as the app's loop would for each; the
            // ring only while it leaves the survey's reserve.
            func nextTile() -> TileKey? {
                let need = chart.need(from: here, now: t)
                guard let tile = need.next(pickPending: false) else { return nil }
                return !need.ahead.contains(tile) || budget.mayRingSound(soundingsOut: 0, requestsPerSounding: 2) ? tile : nil
            }
            while let tile = nextTile() {
                guard budget.take(1, at: t, requestsPerSounding: 2) else {
                    if let next = budget.nextChance(after: t, requestsPerSounding: 2) { t = next; continue }
                    // Spent: the policy begins a new chart if underfoot needs one.
                    guard ChartPolicy.resurvey(chart, from: here, now: t, in: london, budget: budget) == .spent else { break }
                    chart = Chart(origin: here, surveyedAt: t, traits: .appleMaps, carrying: chart.candidates(from: here, now: t))
                    budget.startSurvey()
                    charts += 1
                    continue
                }
                sent.append(t)
                let found = source.answer(chart.area(for: tile), frame: chart.frame)
                let full = cap.isFull([found.count])
                let made = full ? 1 : 2
                chart.record(tile, found: found, full: full, requests: made)
                budget.spend(made - 1, at: t)
                if made == 2 { sent.append(t) }
                t = t.addingTimeInterval(1)
            }
            if !chart.need(from: here, now: t).underfoot.isEmpty { uncharted.append(metres) }
            t = t.addingTimeInterval(72) // 100 m at a walk
        }
        XCTAssertEqual(uncharted, [], "the ground underfoot is charted at every step")
        XCTAssertGreaterThan(charts, 1, "a survey's 80 don't last the walk")
        for (i, at) in sent.enumerated() {
            XCTAssertLessThanOrEqual(sent[i...].prefix { $0.timeIntervalSince(at) < 60 }.count, 24, "the minute's allowance, \"bar\" included")
        }
    }

    func testArrivalNeedsAFreshFix() {
        XCTAssertTrue(ServiceRules.isFresh(fixTakenAt: now.addingTimeInterval(-2), now: now))
        XCTAssertTrue(ServiceRules.isFresh(fixTakenAt: now.addingTimeInterval(-10), now: now))
        XCTAssertFalse(ServiceRules.isFresh(fixTakenAt: now.addingTimeInterval(-11), now: now), "a cached fix from where the phone was")
        let pub = Pub(id: "door", name: "Door", coordinate: offset(Towns.kirkwall, north: 20, east: 0), source: .appleMaps)
        let bearings = PubSelector.rank([pub], from: Towns.kirkwall, now: now, maxDistance: Survey.reach)
        XCTAssertEqual(ServiceRules.arrival(in: bearings, accuracy: 10, fresh: true)?.pub.id, "door")
        XCTAssertNil(ServiceRules.arrival(in: bearings, accuracy: 10, fresh: false), "no fresh fix since the compass was opened: nothing to log")
    }

    func testArrivalRoomIsHeldTo120Metres() {
        XCTAssertEqual(ServiceRules.arrivalRoomRadius, 120)
        let door = Pub(id: "door", name: "Door", coordinate: Towns.kirkwall, source: .appleMaps)
        let other = Pub(id: "other", name: "Other", coordinate: Towns.kirkwall, source: .appleMaps)
        func at(_ metres: Double) -> [Bearing] { [Bearing(pub: door, distance: metres, bearing: 0)] }
        // A fresh, certain fix: held to 120 m, let go past it.
        for metres in [0.0, 60, 120] {
            XCTAssertTrue(ServiceRules.keepsArrivalRoom(for: "door", in: at(metres), accuracy: 10, fresh: true), "\(metres) m")
        }
        XCTAssertFalse(ServiceRules.keepsArrivalRoom(for: "door", in: at(121), accuracy: 10, fresh: true), "past 120 m the dial has it back")
        // A fix that can't say where you are never lets it go, however far.
        XCTAssertTrue(ServiceRules.keepsArrivalRoom(for: "door", in: at(500), accuracy: 10, fresh: false), "a stale fix")
        XCTAssertTrue(ServiceRules.keepsArrivalRoom(for: "door", in: at(500), accuracy: nil, fresh: true), "no accuracy")
        // An uncertain fix (indoors, say) lets it go only once its whole circle is past 120 m.
        XCTAssertTrue(ServiceRules.keepsArrivalRoom(for: "door", in: at(150), accuracy: 100, fresh: true), "150 m give or take 100 may still be the door")
        XCTAssertTrue(ServiceRules.keepsArrivalRoom(for: "door", in: at(220), accuracy: 100, fresh: true))
        XCTAssertFalse(ServiceRules.keepsArrivalRoom(for: "door", in: at(221), accuracy: 100, fresh: true))
        XCTAssertFalse(ServiceRules.keepsArrivalRoom(for: "door", in: at(500), accuracy: 100, fresh: true), "500 m give or take 100 is clear of it")
        // Gone from the bearings (closed, or off the chart): let go, by any fresh fix.
        XCTAssertFalse(ServiceRules.keepsArrivalRoom(for: "door", in: [], accuracy: 10, fresh: true))
        XCTAssertFalse(ServiceRules.keepsArrivalRoom(for: "door", in: [], accuracy: 100, fresh: true), "an uncertain fix 5 km off, say")
        // Only the pub you arrived at holds it.
        let elsewhere = [Bearing(pub: door, distance: 500, bearing: 0), Bearing(pub: other, distance: 50, bearing: 90)]
        XCTAssertFalse(ServiceRules.keepsArrivalRoom(for: "door", in: elsewhere, accuracy: 10, fresh: true), "another pub at 50 m doesn't keep it")
    }

    func testApproximateLocationTakesAnyFixButLogsNothing() {
        // Precise Location on: only a fresh fix is surveyed or picked from.
        XCTAssertTrue(ServiceRules.acceptsFix(age: 2, reducedAccuracy: false))
        XCTAssertTrue(ServiceRules.acceptsFix(age: ServiceRules.freshFixAge, reducedAccuracy: false))
        XCTAssertFalse(ServiceRules.acceptsFix(age: 11, reducedAccuracy: false), "a cached fix, with a fresh one seconds behind")
        // Off: fixes come a few times an hour, so any is taken, however old.
        XCTAssertTrue(ServiceRules.acceptsFix(age: 2, reducedAccuracy: true))
        XCTAssertTrue(ServiceRules.acceptsFix(age: 11, reducedAccuracy: true), "the next may be twenty minutes away")
        XCTAssertTrue(ServiceRules.acceptsFix(age: 3_600, reducedAccuracy: true))
        // An approximate fix still logs nothing: kilometres wide, and not
        // fresh either, it fails both gates.
        let pub = Pub(id: "door", name: "Door", coordinate: offset(Towns.kirkwall, north: 20, east: 0), source: .appleMaps)
        let bearings = PubSelector.rank([pub], from: Towns.kirkwall, now: now, maxDistance: Survey.reach)
        XCTAssertNil(ServiceRules.arrival(in: bearings, accuracy: 3_000, fresh: true), "approximate: not certain to the door")
        XCTAssertNil(ServiceRules.arrival(in: bearings, accuracy: 10, fresh: false), "taken, but not fresh: nothing to log")
    }

    func testReopeningSomewhereElseOrAfterALongWhileTakesAFreshPick() {
        let last = Towns.edinburgh
        XCTAssertFalse(Reopening.retakes(lastFix: last, firstFix: offset(last, north: 600, east: 0), awayFor: 20 * 60), "near, and soon: the needle keeps its pub")
        XCTAssertTrue(Reopening.retakes(lastFix: last, firstFix: offset(last, north: 3_000, east: 0), awayFor: 5 * 60), "3 km off, still inside the chart")
        XCTAssertTrue(Reopening.retakes(lastFix: last, firstFix: last, awayFor: 31 * 60), "after more than half an hour")
        XCTAssertFalse(Reopening.retakes(lastFix: nil, firstFix: last, awayFor: nil), "the first opening has no pub to keep")
    }

    // MARK: Throttle bursts, answers still out, glances and the minute (fourth review)

    func testAThrottleBurstIsOneThrottle() {
        // Apple's three soundings out at once come back throttled together:
        // one throttle, a wait of 60 s, and the next waits 2 minutes, not 8.
        var budget = SurveyBudget.appleMaps
        for i in 0..<3 { budget.throttled(at: now.addingTimeInterval(Double(i) * 0.05)) }
        XCTAssertEqual(budget.resumesAt(after: now.addingTimeInterval(0.1)), now.addingTimeInterval(60))
        XCTAssertFalse(budget.take(at: now.addingTimeInterval(59)))
        XCTAssertTrue(budget.take(at: now.addingTimeInterval(60)))
        budget.throttled(at: now.addingTimeInterval(61))
        XCTAssertEqual(budget.resumesAt(after: now.addingTimeInterval(61)), now.addingTimeInterval(181))
        // The waits are the same whether one or three were out.
        for out in [1, 3] {
            var b = SurveyBudget.appleMaps
            var t = now
            var waits: [TimeInterval] = []
            for _ in 0..<6 {
                for i in 0..<out { b.throttled(at: t.addingTimeInterval(Double(i) * 0.05)) }
                guard let lifts = b.resumesAt(after: t) else { return XCTFail("throttled") }
                waits.append(lifts.timeIntervalSince(t))
                t = lifts
            }
            XCTAssertEqual(waits, [60, 120, 240, 480, 600, 600], "\(out) out: 60 s, doubling to ten minutes")
        }
    }

    func testASpentSurveyWaitsForTheSoundingsOut() {
        // The survey's last request has gone for the last uncharted square
        // underfoot. While it's out, no new chart: one would throw its
        // answer away. Answered, none is needed.
        let source = FakeSource(pubs: Towns.city(.appleMaps), traits: .appleMaps)
        var chart = Chart(origin: Towns.edinburgh, surveyedAt: now, traits: .appleMaps)
        var unlimited = SurveyBudget(perSurvey: 1_000, perMinute: 1_000)
        sound(&chart, from: Towns.edinburgh, now: now, source: source, budget: &unlimited)
        let here = offset(Towns.edinburgh, north: 3_000, east: 0)
        while chart.need(from: here, now: now).underfoot.count > 1, let tile = chart.need(from: here, now: now).underfoot.first {
            chart.record(tile, found: source.answer(chart.area(for: tile), frame: chart.frame), full: false, requests: 2)
        }
        guard let last = chart.need(from: here, now: now).underfoot.first else { return XCTFail("one square left underfoot") }
        var spent = SurveyBudget.appleMaps
        var t = now
        while spent.take(at: t) { t = t.addingTimeInterval(3) }
        XCTAssertNil(ChartPolicy.resurvey(chart, from: here, now: now, in: london, budget: spent, soundingsOut: 1), "its answer may chart it")
        XCTAssertEqual(ChartPolicy.resurvey(chart, from: here, now: now, in: london, budget: spent), .spent, "failed, it's a new chart")
        chart.record(last, found: source.answer(chart.area(for: last), frame: chart.frame), full: false, requests: 2)
        XCTAssertNil(ChartPolicy.resurvey(chart, from: here, now: now, in: london, budget: spent), "answered: the ground underfoot is charted")
        XCTAssertEqual(ChartPolicy.resurvey(chart, from: offset(Towns.edinburgh, north: 9_800, east: 0), now: now, in: london, budget: spent, soundingsOut: 2),
                       .leftChart, "the other reasons don't wait")
    }

    func testTimeAwayRunsOnThroughAGlanceWithNoFix() {
        // Put away with a fix; opened two hours later and locked again before
        // a fresh fix came; opened a minute after that, near where it was.
        let last = Towns.edinburgh
        let left = Reopening.awaySince(nil, puttingAwayAt: now, hadFreshFix: true)
        XCTAssertEqual(left, now)
        let glance = now.addingTimeInterval(2 * 3600 + 5)
        let since = Reopening.awaySince(left, puttingAwayAt: glance, hadFreshFix: false)
        XCTAssertEqual(since, now, "a glance with no fix doesn't start the time away again")
        let back = glance.addingTimeInterval(60)
        XCTAssertTrue(Reopening.retakes(lastFix: last, firstFix: last, awayFor: back.timeIntervalSince(since)), "two hours away: a fresh pick")
        XCTAssertFalse(Reopening.retakes(lastFix: last, firstFix: last, awayFor: back.timeIntervalSince(glance)), "counted from the glance, it was a minute")
        XCTAssertEqual(Reopening.awaySince(since, puttingAwayAt: back, hadFreshFix: true), back, "a visit with a fix starts it again")
        XCTAssertEqual(Reopening.awaySince(nil, puttingAwayAt: glance, hadFreshFix: false), glance, "with nothing before, from now")
    }

    func testTheMinuteHoldsItsLimitWithSoundingsOut() {
        // 21 requests in the last minute, and Apple's three squares wanted at
        // once, each of which may ask "bar" once answered. Room is kept for
        // each one's "bar". (Before, all three went and the minute held 27.)
        var budget = SurveyBudget.appleMaps
        for i in 0..<21 { XCTAssertTrue(budget.take(at: now.addingTimeInterval(Double(i)))) }
        let t = now.addingTimeInterval(30)
        var out = 0
        while out < 3, budget.take(at: t, soundingsOut: out, requestsPerSounding: 2) { out += 1 }
        XCTAssertEqual(out, 1)
        // The next chance agrees with what may be taken: not before, and then.
        var held = budget
        held.spend(1, at: t)
        guard let next = held.nextChance(after: t, requestsPerSounding: 2) else { return XCTFail("the survey isn't spent") }
        XCTAssertGreaterThan(next, t)
        var early = held
        XCTAssertFalse(early.take(at: next.addingTimeInterval(-0.5), requestsPerSounding: 2))
        XCTAssertTrue(held.take(at: next, requestsPerSounding: 2))
        // Over a run of minutes, three out whenever the budget allows and
        // every one asking "bar", no minute holds more than 24.
        var run = SurveyBudget(perSurvey: 1_000, perMinute: 24)
        var sent: [Date] = []
        var at = now
        while at < now.addingTimeInterval(600) {
            var going = 0
            while going < 3, run.take(at: at, soundingsOut: going, requestsPerSounding: 2) {
                going += 1
                sent.append(at)
            }
            let answered = at.addingTimeInterval(0.8)
            run.spend(going, at: answered)
            sent += Array(repeating: answered, count: going)
            at = going > 0 ? answered : (run.nextChance(after: answered, requestsPerSounding: 2) ?? answered.addingTimeInterval(1))
        }
        XCTAssertGreaterThan(sent.count, 200, "the survey kept going")
        for (i, from) in sent.enumerated() {
            XCTAssertLessThanOrEqual(sent[i...].prefix { $0.timeIntervalSince(from) < 60 }.count, 24)
        }
    }
}

/// Request counts for the design doc. Prints only with SURVEY_SIM=1.
final class SurveySimulation: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_798_060_320)

    struct Row { var name: String; var firm: Int; var ring: Int; var walk: Int; var walkFirm: Int; var walkLean: Int; var sweep: Int; var soundings: Int }

    func run(_ traits: SourceTraits, realCap: Int? = nil, town: [Pub], origin: Coordinate, walkTo: Coordinate) -> Row {
        let source = FakeSource(pubs: town, traits: traits, realCap: realCap)
        // As built, Apple's fullness is judged by what's been seen, one box per run of the app.
        func box() -> CapBox? { realCap == nil ? nil : CapBox() }
        let b1 = box(), b2 = box(), b3 = box()
        var unlimited = SurveyBudget(perSurvey: 100_000, perMinute: 100_000)
        var chart = Chart(origin: origin, surveyedAt: now, traits: traits)
        sound(&chart, from: origin, now: now, source: source, budget: &unlimited, ring: false, observed: b1)
        let firm = chart.requests
        sound(&chart, from: origin, now: now, source: source, budget: &unlimited, observed: b1)
        let ring = chart.requests
        // Walk 2 km in 100 m steps, sounding as you go.
        let steps = 20
        for i in 1...steps {
            let f = Double(i) / Double(steps)
            let here = Coordinate(latitude: origin.latitude + (walkTo.latitude - origin.latitude) * f,
                                  longitude: origin.longitude + (walkTo.longitude - origin.longitude) * f)
            sound(&chart, from: here, now: now, source: source, budget: &unlimited, observed: b1)
        }
        let walk = chart.requests - ring
        // The same walk sounding only what the pick needs, no ring.
        var bare = Chart(origin: origin, surveyedAt: now, traits: traits)
        for i in 0...steps {
            let f = Double(i) / Double(steps)
            let here = Coordinate(latitude: origin.latitude + (walkTo.latitude - origin.latitude) * f,
                                  longitude: origin.longitude + (walkTo.longitude - origin.longitude) * f)
            sound(&bare, from: here, now: now, source: source, budget: &unlimited, ring: false, observed: b2)
        }
        let walkFirm = bare.requests - firm
        // The same walk keeping only the ground underfoot charted (and the
        // ring, where the source has one), with one fresh pick at the end.
        var lean = Chart(origin: origin, surveyedAt: now, traits: traits)
        sound(&lean, from: origin, now: now, source: source, budget: &unlimited, observed: b3)
        let leanStart = lean.requests
        for i in 1...steps {
            let f = Double(i) / Double(steps)
            let here = Coordinate(latitude: origin.latitude + (walkTo.latitude - origin.latitude) * f,
                                  longitude: origin.longitude + (walkTo.longitude - origin.longitude) * f)
            sound(&lean, from: here, now: now, source: source, budget: &unlimited, pick: i == steps, observed: b3)
        }
        let walkLean = lean.requests - leanStart
        // The owner's literal idea: sound the whole disc until every tile is charted.
        var sweep = Chart(origin: origin, surveyedAt: now, traits: traits)
        var queue: [TileKey] = [.root]
        while let tile = queue.first {
            queue.removeFirst()
            guard tile.touchesChart, !sweep.isCharted(tile) else { continue }
            sweep.record(tile, found: source.answer(sweep.area(for: tile), frame: sweep.frame))
            if case .saturated? = sweep.states[tile] { queue += tile.children }
        }
        return Row(name: "", firm: firm, ring: ring, walk: walk, walkFirm: walkFirm, walkLean: walkLean, sweep: sweep.requests, soundings: chart.soundings)
    }

    func testRequestCounts() {
        guard ProcessInfo.processInfo.environment["SURVEY_SIM"] == "1" else { return }
        let category25 = SourceTraits(cap: 25, nearestFirst: false, requestsPerSounding: 1)
        let text25 = SourceTraits(cap: 25, nearestFirst: false, requestsPerSounding: 2)
        let category10 = SourceTraits(cap: 10, nearestFirst: false, requestsPerSounding: 1)
        let cases: [(String, SourceTraits, Int?)] = [
            ("Google Places (20, nearest-first)", .googlePlaces, nil),
            ("Apple category search (25 assumed)", category25, nil),
            ("Apple text search, pub + bar (25 assumed)", text25, nil),
            ("Apple category search (10, pessimistic)", category10, nil),
            ("Apple text search as built (observed cap; Apple's real cap 25)", .appleMaps, 25),
            ("Apple text search as built (observed cap; Apple's real cap 10)", .appleMaps, 10),
        ]
        let towns: [(String, [Pub], Coordinate, Coordinate)] = [
            ("city centre", Towns.city(.googlePlaces), Towns.edinburgh, offset(Towns.edinburgh, north: 1_800, east: 900)),
            ("Leith", Towns.city(.googlePlaces), offset(Towns.edinburgh, north: 2_600, east: 1_400), offset(Towns.edinburgh, north: 1_000, east: 600)),
            ("suburb", Towns.city(.googlePlaces), offset(Towns.edinburgh, north: -5_000, east: -4_000), offset(Towns.edinburgh, north: -4_000, east: -2_300)),
            ("countryside", Towns.country(.googlePlaces), Towns.kirkwall, offset(Towns.kirkwall, north: 0, east: 2_000)),
        ]
        print("SIM | place | source | first bearing (firm) | first survey with ring | 2 km walk, firm all the way + ring | 2 km walk, firm all the way, no ring | 2 km walk, underfoot + ring, one pick at the end | full sweep of the disc")
        for (place, pubs, origin, walk) in towns {
            for (name, traits, realCap) in cases {
                let r = run(traits, realCap: realCap, town: pubs, origin: origin, walkTo: walk)
                print("SIM | \(place) | \(name) | \(r.firm) | \(r.ring) | \(r.walk) | \(r.walkFirm) | \(r.walkLean) | \(r.sweep)")
            }
        }
    }
}
