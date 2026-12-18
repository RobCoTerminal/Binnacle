import XCTest
@testable import BinnacleCore

final class KeepsakeTests: XCTestCase {
    let london = TimeZone(identifier: "Europe/London")!
    let leith = Coordinate(latitude: 55.9757, longitude: -3.1702)

    /// 20:15 London time, `day` days into November 2026.
    func evening(_ day: Int, hour: Int = 20) -> Date {
        var c = DateComponents()
        c.year = 2026; c.month = 11; c.day = day; c.hour = hour; c.minute = 15
        return ServiceRules.calendar(in: london).date(from: c)!
    }

    func entry(_ pub: String, _ date: Date, locality: String? = "Leith", pubID: String? = nil) -> LogEntry {
        LogEntry(pubID: pubID ?? pub, pubName: "The \(pub)", coordinate: leith, date: date, timeZoneIdentifier: "Europe/London",
                 countryCode: "GB", region: "Scotland", locality: locality)
    }

    // MARK: Promotions

    func testAPromotionAtEachThresholdAtTheEntryThatReachedIt() {
        let entries = (1...10).map { entry("Pub\($0)", evening($0)) }
        let promotions = RankLadder.promotions(in: Logbook(entries: entries))
        XCTAssertEqual(promotions.map(\.rank.title), ["Ordinary Seaman", "Able Seaman", "Leading Hand", "Petty Officer"])
        XCTAssertEqual(promotions.map(\.pubName), ["The Pub1", "The Pub3", "The Pub6", "The Pub10"])
        XCTAssertEqual(promotions.last?.date, evening(10))
    }

    func testRevisitsDaytimeAndAThirdPubOfANightPromoteNoOne() {
        let entries = [
            entry("A", evening(1)),
            entry("A", evening(2)),                 // a revisit
            entry("B", evening(3, hour: 13)),       // daytime
            entry("C", evening(4)), entry("D", evening(4, hour: 21)),
            entry("E", evening(4, hour: 22)),       // the third pub of a night
        ]
        let promotions = RankLadder.promotions(in: Logbook(entries: entries))
        XCTAssertEqual(promotions.map(\.rank.title), ["Ordinary Seaman", "Able Seaman"])
        XCTAssertEqual(promotions.last?.pubName, "The D", "A, C and D: three different counted pubs")
    }

    func testANewPromotionOnlyWhenAThresholdIsCrossed() {
        let two = Logbook(entries: [entry("A", evening(1)), entry("B", evening(2))])
        var three = two
        three.append(entry("C", evening(3)))
        XCTAssertEqual(RankLadder.newPromotion(before: two, after: three)?.rank.title, "Able Seaman")
        var four = three
        four.append(entry("D", evening(4)))
        XCTAssertNil(RankLadder.newPromotion(before: three, after: four))
        XCTAssertEqual(RankLadder.newPromotion(before: Logbook(), after: Logbook(entries: [entry("A", evening(1))]))?.rank.title, "Ordinary Seaman")
        XCTAssertNil(RankLadder.currentPromotion(in: Logbook()), "Landsman has no paper")
    }

    // MARK: Papers

    func testEveryRankAboveLandsmanHasAPaper() {
        XCTAssertNil(RankLadder.ranks[0].paper)
        for rank in RankLadder.ranks.dropFirst() {
            let kind = try! XCTUnwrap(rank.paper)
            XCTAssertFalse(KeepsakeCopy.paperTitle(kind).isEmpty)
            XCTAssertTrue(KeepsakeCopy.paperBody(rank).hasSuffix(" " + KeepsakeCopy.verb(rank)))
        }
        XCTAssertEqual(RankLadder.ranks.map { $0.paper?.rawValue ?? "-" },
                       ["-", "rating", "rating", "rating", "rating", "rating", "warrant", "commission", "commission", "commission", "commission", "commission"])
    }

    func testThePapersCountNoPubs() {
        XCTAssertEqual(KeepsakeCopy.paperTitle(.rating), "Certificate of Service")
        XCTAssertEqual(KeepsakeCopy.paperTitle(.warrant), "Warrant")
        XCTAssertEqual(KeepsakeCopy.paperTitle(.commission), "Commission")
        let trueLog = "This is to certify that the keeper of this compass, having kept a true log, is "
        XCTAssertEqual(KeepsakeCopy.paperBody(RankLadder.ranks[4]), trueLog + "rated")
        XCTAssertEqual(KeepsakeCopy.paperBody(RankLadder.ranks[6]), trueLog + "appointed", "the Warrant")
        XCTAssertEqual(KeepsakeCopy.paperBody(RankLadder.ranks[7]), trueLog + "commissioned", "the Commission")
        XCTAssertEqual(KeepsakeCopy.paperBody(RankLadder.ranks[11]), trueLog + "promoted")
        for rank in RankLadder.ranks.dropFirst() {
            for words in [KeepsakeCopy.paperBody(rank), KeepsakeCopy.spokenPromotion(rank)] {
                XCTAssertFalse(words.contains(where: \.isNumber), "\(rank.title): no count")
                XCTAssertFalse(words.lowercased().contains("pub"), "\(rank.title): no pubs")
            }
        }
    }

    // MARK: Words

    func testNoKeepsakeWordCountsDrinksOrSpeaksOfRoundsRacesOrStreaks() {
        let lines = KeepsakeCopy.all + RendezvousCopy.all + BadgeCatalog.all.flatMap { [$0.title, $0.citation, $0.emblem] } + [BadgeCatalog.sealEmblem]
        for line in lines {
            let words = Set(line.lowercased().split { !$0.isLetter }.map(String.init))
            for word in ["pint", "pints", "drink", "drinks", "drank", "cheers", "round", "rounds", "race", "streak"] {
                XCTAssertFalse(words.contains(word), "\"\(line)\" says \(word)")
            }
        }
    }

    func testEveryPinHasAnEmblemToSay() {
        XCTAssertTrue(BadgeCatalog.all.allSatisfy { !$0.emblem.isEmpty })
        XCTAssertEqual(Set(BadgeCatalog.all.map(\.emblem)).count, BadgeCatalog.all.count, "no two pins struck alike")
    }

    func testWhatVoiceOverSays() {
        XCTAssertEqual(KeepsakeCopy.spokenPin(BadgeCatalog.definition(.scapaFlow), pub: "The Ferry Inn"),
                       "Sealed orders opened. Scapa Flow. A pub in Orkney, where the fleet once lay. Struck in brass: the Old Man of Hoy, a sea stack. Awarded at The Ferry Inn.")
        XCTAssertEqual(KeepsakeCopy.spokenPin(BadgeCatalog.definition(.firstWatch), pub: "The Ship's Lantern"),
                       "Pin awarded. First Watch. Entered a first pub in the log. Struck in brass: a ship's bell under a crescent moon. Awarded at The Ship's Lantern.")
        XCTAssertEqual(KeepsakeCopy.spokenPromotion(RankLadder.ranks[4]),
                       "Promoted. Certificate of Service. Petty Officer. The keeper of this compass has kept a true log.")
        XCTAssertEqual(KeepsakeCopy.spokenPromotion(RankLadder.ranks[7]),
                       "Promoted. Commission. Lieutenant. The keeper of this compass has kept a true log.")
        XCTAssertEqual(KeepsakeCopy.spokenPaper(RankLadder.ranks[4], date: "24 November 2026", pub: "Café de Kade", serial: 417),
                       "Promoted. Certificate of Service. Petty Officer. The keeper of this compass has kept a true log. Entered 24 November 2026 at Café de Kade. Binnacle number 0417.",
                       "the paper in the app says its foot, as it shows it")
        let badge = EarnedBadge(id: .scapaFlow, date: evening(24), pubName: "The Ferry Inn")
        XCTAssertEqual(CardLines.pin(badge, namePub: false, serial: 417).spoken(as: .story),
                       "Story card. Sealed orders opened. Scapa Flow. A pub in Orkney, where the fleet once lay. Binnacle number 0417.")
        XCTAssertEqual(CardLines.pin(badge, namePub: true, serial: 417).spoken(as: .post),
                       "Post card. Sealed orders opened. Scapa Flow. A pub in Orkney, where the fleet once lay. At The Ferry Inn. Binnacle number 0417.")
        let google = EarnedBadge(id: .scapaFlow, date: evening(24), pubName: "The Ferry Inn", pubSource: .googlePlaces)
        XCTAssertEqual(CardLines.pin(google, namePub: true, serial: 417).spoken(as: .story),
                       "Story card. Sealed orders opened. Scapa Flow. A pub in Orkney, where the fleet once lay. At The Ferry Inn. Google Maps. Binnacle number 0417.",
                       "Google's credit is read where it's printed, under the pub it credits")
    }

    func testThePromotionCardPrintsNoPromoted() {
        let promo = Promotion(rank: RankLadder.ranks[4], date: evening(10), pubName: "Café de Kade", timeZoneIdentifier: "Europe/London")
        let card = CardLines.promotion(promo, serial: 417)
        XCTAssertNil(card.label, "the paper's kind already says it")
        XCTAssertEqual(card.all, ["Certificate of Service",
                                  "This is to certify that the keeper of this compass, having kept a true log, is rated",
                                  "Petty Officer", "Binnacle · No. 0417"], "the order it's printed in: kind, body, rank, sign-off")
        XCTAssertEqual(card.spoken(as: .story),
                       "Story card. Certificate of Service. This is to certify that the keeper of this compass, having kept a true log, is rated. Petty Officer. Binnacle number 0417.")
        XCTAssertTrue(KeepsakeCopy.spokenPromotion(promo.rank).hasPrefix("Promoted."), "the award sheet's paper still says it")
    }

    func testPubNamesPrintWithATypographicApostrophe() {
        XCTAssertEqual(KeepsakeCopy.display("The Ship's Lantern"), "The Ship\u{2019}s Lantern")
        XCTAssertEqual(KeepsakeCopy.display("The Ferry Inn"), "The Ferry Inn")
        let badge = EarnedBadge(id: .firstWatch, date: evening(1), pubName: "The Ship's Lantern")
        XCTAssertEqual(CardLines.pin(badge, namePub: true, serial: 1).pubLine, "At The Ship\u{2019}s Lantern")
        XCTAssertFalse(CardLines.pin(badge, namePub: true, serial: 1).all.joined().contains("'"), "no straight apostrophe is printed")
    }

    // MARK: Google's credit

    func testGooglesCreditOnlyOnACardThatNamesAGooglePub() {
        let google = EarnedBadge(id: .firstWatch, date: evening(1), pubName: "The Ferry Inn", pubSource: .googlePlaces)
        let apple = EarnedBadge(id: .firstWatch, date: evening(1), pubName: "The Ferry Inn", pubSource: .appleMaps)
        XCTAssertEqual(CardLines.pin(google, namePub: true, serial: 417).credit, "Google Maps")
        XCTAssertEqual(CardLines.pin(google, namePub: true, serial: 417).all.suffix(3), ["At The Ferry Inn", "Google Maps", "Binnacle · No. 0417"],
                       "the credit under the pub line, above the sign-off, as printed")
        XCTAssertNil(CardLines.pin(google, namePub: false, serial: 417).credit, "no pub named, no Google content")
        XCTAssertNil(CardLines.pin(apple, namePub: true, serial: 417).credit, "Apple's pubs carry no Google credit")
        XCTAssertFalse(CardLines.pin(apple, namePub: true, serial: 417).all.contains("Google Maps"))
    }

    func testAPinKnowsWhereItsPubCameFrom() throws {
        let entries = [entry("Ferry Inn", evening(1), pubID: "google:ChIJferry"), entry("Pier Bar", evening(2), locality: "Stromness")]
        let earned = BadgeEvaluator.evaluate(Logbook(entries: entries))
        XCTAssertEqual(earned[.firstWatch]?.pubSource, .googlePlaces, "from the log entry's pub ID")
        XCTAssertEqual(Pub.Source(pubID: "google:ChIJferry"), .googlePlaces)
        XCTAssertEqual(Pub.Source(pubID: "55.97654,-3.17123"), .appleMaps)
        XCTAssertEqual(Pub.Source(pubID: "demo-log:The Ferry Inn"), .appleMaps)
        // A pin saved before the source was kept reads as Apple's; a saved source is kept.
        let old = #"{"id":"scapaFlow","date":0,"pubName":"The Ferry Inn"}"#
        XCTAssertEqual(try JSONDecoder().decode(EarnedBadge.self, from: Data(old.utf8)).pubSource, .appleMaps)
        let kept = EarnedBadge(id: .scapaFlow, date: Date(timeIntervalSinceReferenceDate: 0), pubName: "The Ferry Inn", pubSource: .googlePlaces)
        XCTAssertEqual(try JSONDecoder().decode(EarnedBadge.self, from: JSONEncoder().encode(kept)), kept)
    }

    // MARK: Privacy

    func testACardShowsNoDateTimeOrPlace() {
        let night = evening(24, hour: 18)
        let badge = EarnedBadge(id: .scapaFlow, date: night, pubName: "The Ferry Inn")
        var promo = RankLadder.promotions(in: Logbook(entries: (1...10).map { entry("Pub\($0)", evening($0), locality: "Kirkwall") })).last!
        promo = Promotion(rank: promo.rank, date: night, pubName: "Café de Kade", timeZoneIdentifier: "Europe/London")
        let cards = [CardLines.pin(badge, namePub: false, serial: 417), CardLines.pin(badge, namePub: true, serial: 417),
                     CardLines.promotion(promo, serial: 417)]
        for card in cards {
            let text = card.all.joined(separator: "\n")
            for leak in ["Kirkwall", "Leith", "55.97", "-3.17", "2026", "November", "Nov", "24", "18:15", "6:15", "2026-11-24"] {
                XCTAssertFalse(text.contains(leak), "\(card.title) shows \(leak)")
            }
        }
        XCTAssertFalse(CardLines.promotion(promo, serial: 417).all.joined().contains("Café de Kade"), "a shared paper never names its pub")
        // The note under Name the pub promises only what every pin's card keeps:
        // a citation may name a region, so it never says "no place".
        XCTAssertTrue(CardLines.pin(badge, namePub: false, serial: 417).all.contains { $0.contains("Orkney") })
        XCTAssertFalse(KeepsakeCopy.shareNote.lowercased().contains("no place"))
        XCTAssertEqual(KeepsakeCopy.shareNote, "The card shows no date or time, and names the pub only if you ask. Your home port is never on it.")
    }

    func testThePubIsNamedOnlyWhenAsked() {
        let badge = EarnedBadge(id: .firstWatch, date: evening(1), pubName: "The Ferry Inn")
        XCTAssertNil(CardLines.pin(badge, namePub: false, serial: 1).pubLine)
        XCTAssertEqual(CardLines.pin(badge, namePub: true, serial: 1).pubLine, "At The Ferry Inn")
    }

    func testTheServiceRecordShowsTheCommissionYearOnly() {
        let card = CardLines.serviceRecord(rank: RankLadder.ranks[4], countries: 2, pins: 7,
                                           commissionedOn: evening(5), in: london, serial: 417)
        XCTAssertEqual(card.footnote, "Commissioned 2026")
        let text = card.all.joined(separator: "\n")
        XCTAssertFalse(text.contains("November"))
        // The order it's printed in: the commission year sits under the sign-off,
        // with the compass's serial, so it can't read as the rank's commission.
        XCTAssertEqual(card.all, ["Service record", "Petty Officer", "2 countries", "7 pins", "Binnacle · No. 0417", "Commissioned 2026"])
    }

    func testTheServiceRecordKeepsNoPubTally() {
        let card = CardLines.serviceRecord(rank: RankLadder.ranks[4], countries: 1, pins: 1,
                                           commissionedOn: evening(5), in: london, serial: 417)
        XCTAssertEqual(card.figures.map(\.unit), ["country", "pin"])
        XCTAssertFalse(card.all.contains { $0.lowercased().contains("pub") }, "a shared card counts no pubs")
        XCTAssertEqual(card.spoken(as: .post), "Post card. Service record. Petty Officer. 1 country. 1 pin. Binnacle number 0417. Commissioned 2026.")
    }

    // MARK: Formats

    func testStoryAndPostAtThreeTimes() {
        XCTAssertEqual([KeepsakeFormat.story.pixelWidth, KeepsakeFormat.story.pixelHeight], [1080, 1920])
        XCTAssertEqual([KeepsakeFormat.post.pixelWidth, KeepsakeFormat.post.pixelHeight], [1080, 1350])
        // A post's words stay inside the centred 3:4 a profile grid shows.
        let post = KeepsakeFormat.post
        XCTAssertLessThanOrEqual(post.width - 2 * post.safe.side, post.height * 3 / 4)
        // A story's header and sign-off sit inside its safe lines.
        let story = CardMetrics(.story)
        XCTAssertGreaterThanOrEqual(story.head - 9, KeepsakeFormat.story.safe.top, "the header's caps top")
        XCTAssertLessThanOrEqual(story.foot, KeepsakeFormat.story.height - KeepsakeFormat.story.safe.bottom, "the sign-off's baseline")
    }

    func testFileNamesCarryNoDate() {
        XCTAssertEqual(KeepsakeCopy.fileName("Scapa Flow"), "Binnacle Scapa Flow.png")
        XCTAssertFalse(KeepsakeCopy.fileName("Scapa Flow").contains(where: \.isNumber))
    }
}
