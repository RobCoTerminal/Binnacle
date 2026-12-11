import XCTest
@testable import BinnacleCore

final class HarbourCountsTests: XCTestCase {
    func testNothingBelowThreeAndWordsAbove() {
        for n in [0, 1, 2] {
            XCTAssertEqual(AnchoredCount(people: n), .nothing)
            XCTAssertEqual(HeadingCount(people: n), .nothing)
        }
        for n in [3, 4, 5] {
            XCTAssertEqual(AnchoredCount(people: n), .few)
            XCTAssertEqual(HeadingCount(people: n), .some)
        }
        for n in [6, 7, 40, 10_000] {
            XCTAssertEqual(AnchoredCount(people: n), .several)
            XCTAssertEqual(HeadingCount(people: n), .several)
        }
        XCTAssertEqual(AnchoredCount(people: -1), .nothing)
        XCTAssertEqual(AnchoredCount.allCases.map(\.rawValue), ["nothing", "few", "several"])
        XCTAssertEqual(HeadingCount.allCases.map(\.rawValue), ["nothing", "some", "several"])
        XCTAssertLessThan(AnchoredCount.few, AnchoredCount.several)
    }

    func testTalliesDecodeWordsAndRejectIntegers() throws {
        let ok = #"{"anchored": "few", "heading": "some", "riding": true}"#
        let t = try JSONDecoder().decode(PlaceTally.self, from: Data(ok.utf8))
        XCTAssertEqual(t, PlaceTally(anchored: .few, heading: .some, riding: true))
        for bad in [#"{"anchored": 3, "heading": "some", "riding": false}"#,
                    #"{"anchored": "few", "heading": 4, "riding": false}"#,
                    #"{"anchored": "busy", "heading": "some", "riding": false}"#,
                    #"{"anchored": "few", "heading": "some", "riding": 1}"#,
                    #"{"anchored": "few", "heading": "some"}"#] {
            XCTAssertThrowsError(try JSONDecoder().decode(PlaceTally.self, from: Data(bad.utf8)), bad)
        }
    }

    func testARidingLightShowsOnlyWhereTheAnchoredCountDoes() throws {
        XCTAssertFalse(PlaceTally(anchored: .nothing, heading: .several, riding: true).riding)
        let wire = #"{"anchored": "nothing", "heading": "some", "riding": true}"#
        XCTAssertFalse(try JSONDecoder().decode(PlaceTally.self, from: Data(wire.utf8)).riding)
        XCTAssertTrue(PlaceTally.nothing.isNothing)
        XCTAssertFalse(PlaceTally(anchored: .nothing, heading: .some, riding: false).isNothing)
    }

    func testNoTallyTypeHoldsANumber() {
        let samples: [Any] = [PlaceTally(anchored: .few, heading: .some, riding: true), AnchoredCount.few, HeadingCount.several]
        for sample in samples {
            for child in Mirror(reflecting: sample).children {
                XCTAssertFalse(child.value is Int || child.value is Double, "\(type(of: sample)).\(child.label ?? "?")")
            }
        }
    }
}

final class HarbourTalliesTests: XCTestCase {
    let lantern = HarbourFixtures.lantern
    let step = 1_765_484_400
    var square: HarbourSquare { lantern.square }

    func answer(_ places: [String: PlaceTally], at step: Int) -> HarbourAPI.LookResponse {
        HarbourAPI.LookResponse(step: step, nextStep: step + 600, squares: [square.key: places])
    }

    func at(_ s: Int) -> Date { HarbourClock.date(s) }

    func testALookAsksOnlyForSquaresWithoutThisStepsAnswer() {
        var tallies = HarbourTallies()
        let other = HarbourSquare(x: 2012, y: 1275)!
        XCTAssertEqual(tallies.squaresToAsk([square, other, square], now: at(step + 10)), [square, other])
        tallies.record(answer([:], at: step))
        XCTAssertEqual(tallies.squaresToAsk([square, other], now: at(step + 599)), [other])
        XCTAssertEqual(tallies.squaresToAsk([square, other], now: at(step + 600)), [square, other], "a new step")
        let many = (0..<6).map { HarbourSquare(x: $0, y: 0)! }
        XCTAssertEqual(tallies.squaresToAsk(many, now: at(step)).count, 4)
    }

    func testReadings() {
        var tallies = HarbourTallies()
        XCTAssertEqual(tallies.reading(place: lantern.place, in: square, now: at(step)), .waiting)
        XCTAssertEqual(tallies.reading(place: nil, in: square, now: at(step)), .uncharted)
        let few = PlaceTally(anchored: .few, heading: .nothing, riding: true)
        tallies.record(answer([lantern.place: few, "Iempty": .nothing], at: step))
        XCTAssertEqual(tallies.reading(place: lantern.place, in: square, now: at(step + 30)), .tally(few))
        XCTAssertEqual(tallies.reading(place: "Iempty", in: square, now: at(step + 30)), .nothingToReport)
        XCTAssertEqual(tallies.reading(place: "Iunlisted", in: square, now: at(step + 30)), .nothingToReport,
                       "a place that isn't listed has nothing to report")
    }

    func testATallyIsShownAtMostFiveMinutesPastItsStepAfterAFailure() {
        var tallies = HarbourTallies()
        let few = PlaceTally(anchored: .few, heading: .some, riding: false)
        tallies.record(answer([lantern.place: few], at: step))
        tallies.recordFailure(at: at(step + 610))
        XCTAssertEqual(tallies.reading(place: lantern.place, in: square, now: at(step + 600 + 299)), .tally(few))
        XCTAssertEqual(tallies.reading(place: lantern.place, in: square, now: at(step + 600 + 300)), .noWord)
        tallies.record(answer([lantern.place: few], at: step + 1200))
        XCTAssertEqual(tallies.reading(place: lantern.place, in: square, now: at(step + 1210)), .tally(few))
    }

    func testOfflineFromTheStartIsNoWord() {
        var tallies = HarbourTallies()
        tallies.recordFailure(at: at(step))
        XCTAssertEqual(tallies.reading(place: lantern.place, in: square, now: at(step)), .noWord)
        tallies.clear()
        XCTAssertEqual(tallies.reading(place: lantern.place, in: square, now: at(step)), .waiting)
    }

    func testPruneKeepsThePlatesSquares() {
        var tallies = HarbourTallies()
        let other = HarbourSquare(x: 1, y: 1)!
        tallies.record(HarbourAPI.LookResponse(step: step, nextStep: step + 600, squares: [square.key: [:], other.key: [:], "junk": [:]]))
        XCTAssertEqual(tallies.answers.count, 2, "a key that isn't a square is dropped")
        tallies.prune(keeping: [square], now: at(step + 3600))
        XCTAssertEqual(Array(tallies.answers.keys), [square])
    }
}

final class HarbourCallsignTests: XCTestCase {
    let zone = HarbourFixtures.london

    func testTheListsAreCurated() {
        XCTAssertEqual(Callsign.qualifiers.count, 64)
        XCTAssertEqual(Callsign.names.count, 64)
        XCTAssertEqual(Callsign.count, 4096)
        XCTAssertEqual(Set(Callsign.qualifiers).count, 64)
        XCTAssertEqual(Set(Callsign.names).count, 64)
        XCTAssertTrue(Set(Callsign.qualifiers).isDisjoint(with: Callsign.names))
        for word in Callsign.qualifiers + Callsign.names {
            XCTAssertTrue(word.unicodeScalars.allSatisfy { ("a"..."z").contains($0) || ("A"..."Z").contains($0) }, word)
            XCTAssertEqual(word.first.map(String.init), word.first?.uppercased(), word)
        }
        // The spec's examples are real callsigns.
        let texts = Set((0..<Callsign.count).map { Callsign(index: $0).text })
        for example in ["Grey Fulmar", "Steady Solan", "Northern Tystie"] { XCTAssertTrue(texts.contains(example), example) }
        XCTAssertLessThanOrEqual(texts.map(\.count).max() ?? 0, 20, "fits the stand view in capitals")
        XCTAssertEqual(texts.count, 4096)
    }

    func testNoCallsignIsAboutDrinkOrASeabirdWithASlangName() {
        let drink: Set<String> = ["ale", "beer", "pint", "stout", "porter", "lager", "bitter", "mild", "rum", "gin", "whisky",
                                  "whiskey", "dram", "wine", "claret", "port", "sherry", "tipsy", "merry", "tight", "booze",
                                  "grog", "toddy", "jura", "islay", "amber", "golden", "tawny", "hazy", "spirit", "still"]
        // Real seabirds left out for their slang senses.
        let slang: Set<String> = ["shag", "booby", "tit", "cock", "redshank", "greenshank", "wheatear", "dotterel", "gull", "gannet"]
        for word in (Callsign.qualifiers + Callsign.names).map({ $0.lowercased() }) {
            XCTAssertFalse(drink.contains(word), word)
            XCTAssertFalse(slang.contains(word), word)
        }
    }

    func testDrawingIsDeterministicFromASeedAndSpread() {
        XCTAssertEqual(Callsign.draw(seed: 42), Callsign.draw(seed: 42))
        let drawn = Set((0..<1000).map { Callsign.draw(seed: UInt64($0)) })
        XCTAssertGreaterThan(drawn.count, 850, "1,000 draws from 4,096 rarely repeat")
        var rng = SeededRandom(seed: 7)
        var qualifiers = Set<Int>(), names = Set<Int>()
        for _ in 0..<2000 {
            let c = Callsign.draw(using: &rng)
            qualifiers.insert(c.qualifier)
            names.insert(c.name)
        }
        XCTAssertEqual(qualifiers.count, 64)
        XCTAssertEqual(names.count, 64)
    }

    func testANewCallsignIsNeverTheSameOne() {
        var rng = SeededRandom(seed: 1)
        var c = Callsign.draw(using: &rng)
        for _ in 0..<5000 {
            let next = c.redrawn(using: &rng)
            XCTAssertNotEqual(next, c)
            c = next
        }
        let edges = [Callsign(index: 0), Callsign(index: 4095)]
        for e in edges { XCTAssertNotEqual(e.redrawn(using: &rng), e) }
    }

    func testCallsignsTravelAsVersionAndIndices() throws {
        let c = Callsign(qualifier: 0, name: 0)!
        XCTAssertEqual(c.text, "Grey Fulmar")
        XCTAssertEqual(String(decoding: try JSONEncoder().encode(c), as: UTF8.self), "[2,0,0]")
        XCTAssertEqual(try JSONDecoder().decode(Callsign.self, from: Data("[2,63,63]".utf8)).text, "Tiree Cleat")
        XCTAssertEqual(Callsign(qualifier: 32, name: 2)?.text, "Steady Grebe")
        for bad in ["[1,0,0]", "[3,0,0]", "[2,64,0]", "[2,0,-1]", "[2,0]", "[2,0,0,0]", "\"Grey Fulmar\""] {
            XCTAssertThrowsError(try JSONDecoder().decode(Callsign.self, from: Data(bad.utf8)), bad)
        }
        XCTAssertNil(Callsign(version: 1, qualifier: 0, name: 0), "the list before Gannet went")
        XCTAssertNil(Callsign(qualifier: 64, name: 0))
    }

    func testOffUntilTurnedOn() {
        var log = CallsignLog()
        var rng = SeededRandom(seed: 3)
        let evening = HarbourFixtures.local(2026, 12, 11, 21)
        XCTAssertNil(log.tonight(now: evening, in: zone, using: &rng))
        XCTAssertNil(log.redraw(now: evening, in: zone, using: &rng))
        XCTAssertNil(log.callsign)
    }

    func testNewEachNightDrawsAfterSix() {
        var log = CallsignLog()
        var rng = SeededRandom(seed: 3)
        let evening = HarbourFixtures.local(2026, 12, 11, 21)
        log.set(.newEachNight, now: evening, in: zone)
        let first = log.tonight(now: evening, in: zone, using: &rng)
        XCTAssertNotNil(first)
        XCTAssertEqual(log.tonight(now: HarbourFixtures.local(2026, 12, 12, 2), in: zone, using: &rng), first, "the same night")
        XCTAssertNil(log.current(at: HarbourFixtures.local(2026, 12, 12, 6)), "gone at 06:00")
        let next = log.tonight(now: HarbourFixtures.local(2026, 12, 12, 20), in: zone, using: &rng)
        XCTAssertNotNil(next)
        XCTAssertEqual(log.until, HarbourFixtures.local(2026, 12, 13, 6), "drawn for the night that ends at 06:00")
    }

    func testKeptCarriesPastSixUntilRedrawnOrOff() {
        var log = CallsignLog()
        var rng = SeededRandom(seed: 9)
        let evening = HarbourFixtures.local(2026, 12, 11, 21)
        log.set(.kept, now: evening, in: zone)
        let kept = log.tonight(now: evening, in: zone, using: &rng)
        for day in 12...20 {
            XCTAssertEqual(log.tonight(now: HarbourFixtures.local(2026, 12, day, 22), in: zone, using: &rng), kept)
        }
        let redrawn = log.redraw(now: HarbourFixtures.local(2026, 12, 20, 22), in: zone, using: &rng)
        XCTAssertNotEqual(redrawn, kept)
        XCTAssertEqual(log.current(at: HarbourFixtures.local(2026, 12, 25, 22)), redrawn)
        log.set(.off, now: evening, in: zone)
        XCTAssertNil(log.callsign)
        XCTAssertNil(log.current(at: evening))
    }

    func testKeepingTonightsCallsign() {
        var log = CallsignLog()
        var rng = SeededRandom(seed: 11)
        let evening = HarbourFixtures.local(2026, 12, 11, 21)
        log.set(.newEachNight, now: evening, in: zone)
        let tonight = log.tonight(now: evening, in: zone, using: &rng)
        log.set(.kept, now: evening, in: zone)
        XCTAssertEqual(log.current(at: HarbourFixtures.local(2026, 12, 13, 21)), tonight)
    }

    func testSwitchingSettingsKeepsOnlyWhatTonightShows() {
        var rng = SeededRandom(seed: 21)
        let evening = HarbourFixtures.local(2026, 12, 11, 21)
        let tomorrow = HarbourFixtures.local(2026, 12, 12, 21)
        var log = CallsignLog()
        log.set(.newEachNight, now: evening, in: zone)
        let last = log.tonight(now: evening, in: zone, using: &rng)
        log.set(.kept, now: tomorrow, in: zone)
        XCTAssertNil(log.callsign, "last night's callsign isn't brought back")
        XCTAssertNotEqual(log.tonight(now: tomorrow, in: zone, using: &rng), last)
        let kept = log.current(at: tomorrow)
        log.set(.newEachNight, now: tomorrow, in: zone)
        XCTAssertEqual(log.current(at: HarbourFixtures.local(2026, 12, 13, 1)), kept, "it stays for tonight")
        XCTAssertNil(log.current(at: HarbourFixtures.local(2026, 12, 13, 7)), "and is new after 06:00")
        log.set(.off, now: tomorrow, in: zone)
        log.set(.kept, now: tomorrow, in: zone)
        XCTAssertNil(log.callsign, "off forgot it")
    }

    func testALogWithAnUnknownCallsignDropsIt() throws {
        let json = #"{"setting": "kept", "callsign": [9, 1, 1]}"#
        let log = try JSONDecoder().decode(CallsignLog.self, from: Data(json.utf8))
        XCTAssertEqual(log.setting, .kept)
        XCTAssertNil(log.callsign)
        var rng = SeededRandom(seed: 1)
        var drawn = log
        XCTAssertNotNil(drawn.tonight(now: Date(), in: zone, using: &rng), "redrawn on need")
    }
}
