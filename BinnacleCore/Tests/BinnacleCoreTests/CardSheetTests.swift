import XCTest
@testable import BinnacleCore

/// The cards' layout with a stand-in for the app's measuring: rough widths of
/// Suffix's letters (narrow i, f, t; wide m, w; caps about 0.68 em), which put
/// "Chief Petty Officer" at 0.97 of the measure and "Boxing the Compass" at
/// 0.90, as real Suffix Semibold does (0.967 and 0.904).
struct StandInMeasure: CardMeasure {
    /// How far a caps line with a round letter or figure (C, G, O, S, U, 0,
    /// 3, 5, 6, 8, 9) reaches below its baseline, in em. Real faces' round
    /// letters overshoot it a little; 0 keeps such a line's ink on its
    /// baseline, as every test but the rounding one has it.
    var roundCapsDescent = 0.0

    static func em(_ c: Character, face: CardStyle.Face) -> Double {
        if face == .figures { return 0.556 }
        if c == " " { return 0.25 }
        if "’'.,·:".contains(c) { return 0.25 }
        if c.isNumber { return 0.52 }
        if "Ii".contains(c) && c.isUppercase { return 0.36 }
        if c.isUppercase { return 0.68 }
        if "iljftr".contains(c) { return 0.3 }
        if "mw".contains(c) { return 0.72 }
        return 0.48
    }

    func width(_ text: String, _ style: CardStyle) -> Double {
        let set = style.face == .caps ? text.uppercased() : text
        let k = style.face == .italic ? 0.88 : 1
        return set.reduce(0) { $0 + Self.em($1, face: style.face) } * style.size * k
            + style.tracking * Double(max(0, set.count - 1))
    }

    func ink(_ text: String, _ style: CardStyle) -> CardInk {
        let set = style.face == .caps ? text.uppercased() : text
        let tall = set.contains { $0.isUppercase || $0.isNumber || "bdfhklt".contains($0) }
        let deep = set.contains { "gjpqy,Q".contains($0) }
        let round = style.face == .caps && set.contains { "CGOSU035689".contains($0) }
        let ascent = style.face == .caps ? 0.683 : (tall ? 0.72 : 0.45)
        let descent = deep ? 0.24 : round ? roundCapsDescent : 0
        return CardInk(ascent: ascent * style.size, descent: descent * style.size, width: width(text, style))
    }
}

final class CardSheetTests: XCTestCase {
    let m = StandInMeasure()
    let story = CardMetrics(.story)
    let post = CardMetrics(.post)

    func titleRuns(_ title: String, story: Bool = true) -> (runs: [CardTitle.Run], scale: Double) {
        CardTitle.runs(title, story: story, measure: 300) { self.m.width($0, self.story.title()) }
    }

    /// On the 3x pixel grid, within rounding.
    func onGrid(_ y: Double, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual((y * 3).rounded(), y * 3, accuracy: 1e-6, file: file, line: line)
    }

    // MARK: Titles

    func testTitlesBreakByRule() {
        XCTAssertEqual(titleRuns("Scapa Flow").runs, [.big("Scapa Flow")])
        XCTAssertEqual(titleRuns("Scapa Flow").scale, 1)
        // Two lines, and the article stays with its noun: "Boxing the /
        // Compass" is better balanced, but ends a line on "the".
        XCTAssertEqual(titleRuns("Boxing the Compass").runs, [.big("Boxing"), .big("the Compass")])
        XCTAssertEqual(titleRuns("Boxing the Compass").scale, 1)
        XCTAssertEqual(titleRuns("Boxing the Compass", story: false).runs, [.big("Boxing"), .big("the Compass")])
        // Within 8%: one line, a little smaller.
        let cpo = titleRuns("Chief Petty Officer")
        XCTAssertEqual(cpo.runs, [.big("Chief Petty Officer")])
        XCTAssertGreaterThanOrEqual(cpo.scale, 0.92)
        XCTAssertLessThan(cpo.scale, 1)
        // "The" on a small line, when the whole doesn't fit.
        XCTAssertEqual(titleRuns("The Ship\u{2019}s Lantern").runs, [.small("The"), .big("Ship\u{2019}s Lantern")])
        XCTAssertEqual(titleRuns("The Ferry Inn").runs, [.big("The Ferry Inn")], "a name that fits keeps its The")
    }

    func testOnlyAndGetsAJoiningLineAndOnlyOnStories() {
        let name = "The Royal Hotel and Station Bar, Brora"
        XCTAssertEqual(titleRuns(name).runs, [.small("The"), .big("Royal Hotel"), .small("and"), .big("Station Bar, Brora")])
        let posted = titleRuns(name, story: false)
        XCTAssertEqual(posted.runs.first, .small("The"))
        XCTAssertEqual(posted.runs.dropFirst().count, 2)
        XCTAssertTrue(posted.runs.dropFirst().allSatisfy(\.isBig), "a post has no room for a joining line")
        XCTAssertEqual(titleRuns("Fishermans Rest & Harbour Tavern").runs, [.big("Fishermans Rest"), .small("&"), .big("Harbour Tavern")])
        // "of" and "the" are not joining words any more: two balanced lines.
        let ye = titleRuns("Olde Inn of the Shooting Star Beyond")
        XCTAssertEqual(ye.runs.count, 2)
        XCTAssertTrue(ye.runs.allSatisfy(\.isBig))
        // A joining word is never the first or last line. Each title misses
        // the measure by more than 8% (about 0.80 and 0.82), so the join is
        // tried, and the half left by an edge "and" ("Kirkwall Arms Inn",
        // which fits the measure on its own) would pass the 0.94 bar: a join
        // at the edge would show here as a small line with an empty big line
        // beside it.
        for title in ["And Kirkwall Arms Inn", "Kirkwall Arms Inn and"] {
            let fit = 300 / m.width(title, story.title())
            XCTAssertLessThan(fit, 0.92, "\(title): the join is tried")
            XCTAssertGreaterThanOrEqual(300 / m.width("Kirkwall Arms Inn", story.title()), 0.94, "an edge join would pass")
            let runs = titleRuns(title).runs
            XCTAssertTrue(runs.allSatisfy { $0.isBig && !$0.text.isEmpty }, "\(title): \(runs)")
            XCTAssertEqual(runs.map(\.text).joined(separator: " "), title)
        }
    }

    func testNoLineEndsOnAWeakWordWhenThatCostsLittle() {
        // Both breaks fit at full size, so the sound one is free.
        let width: (String) -> Double = { ["Aaaa of": 100, "Bbbb": 60, "Aaaa": 60, "of Bbbb": 105][$0] ?? 400 }
        XCTAssertEqual(CardTitle.runs("Aaaa of Bbbb", story: false, measure: 110, width: width).runs,
                       [.big("Aaaa"), .big("of Bbbb")])
        // On three lines too: neither of the first two ends on a weak word.
        let three: (String) -> Double = {
            ["Aaaa of": 100, "Bbbb the": 100, "Cccc": 60, "Aaaa": 60, "of Bbbb": 102, "the Cccc": 101][$0] ?? 400
        }
        XCTAssertEqual(CardTitle.runs("Aaaa of Bbbb the Cccc", story: false, measure: 60, width: three).runs,
                       [.big("Aaaa"), .big("of Bbbb"), .big("the Cccc")])
        // Where a sound break would cost more than 3% of the scale, balance
        // wins: here every break but the weak one leaves a line too long.
        let costly: (String) -> Double = { ["Aaaa of": 100, "Bbbb": 60, "Aaaa": 60, "of Bbbb": 130][$0] ?? 400 }
        XCTAssertEqual(CardTitle.runs("Aaaa of Bbbb", story: false, measure: 110, width: costly).runs,
                       [.big("Aaaa of"), .big("Bbbb")], "0.85 against 1: the balanced break")
    }

    func testBothOfThreeLinesMustEndSoundly() {
        // The narrowest three lines end on "of" and "the". Of the rest, a sound
        // first line with a weak second ("Aaaa / of Bbbb the / Cccc") and a weak
        // first with a sound second ("Aaaa of / Bbbb / the Cccc") are narrower
        // than the one that's sound throughout, which is taken (98 / 100).
        let width: (String) -> Double = {
            ["Aaaa of": 98, "Bbbb the": 98, "Cccc": 60, "Aaaa": 60, "of Bbbb the": 99,
             "Bbbb": 60, "the Cccc": 99.5, "of Bbbb": 100][$0] ?? 400
        }
        XCTAssertEqual(CardTitle.runs("Aaaa of Bbbb the Cccc", story: false, measure: 60, width: width).runs,
                       [.big("Aaaa"), .big("of Bbbb"), .big("the Cccc")])
    }

    func testASoundBreakMayCostThreePercent() {
        // The balanced break at 110, the sound one a little wider: taken at
        // 0.975 of the balanced scale, not at 0.965.
        func runs(sound: Double) -> [CardTitle.Run] {
            let width: (String) -> Double = { ["Aaaa of": 110, "Bbbb": 60, "Aaaa": 60, "of Bbbb": sound][$0] ?? 400 }
            return CardTitle.runs("Aaaa of Bbbb", story: false, measure: 100, width: width).runs
        }
        XCTAssertEqual(runs(sound: 110 / 0.975), [.big("Aaaa"), .big("of Bbbb")])
        XCTAssertEqual(runs(sound: 110 / 0.965), [.big("Aaaa of"), .big("Bbbb")])
    }

    func testASoundBreakNeverTakesATitleUnderTheFloorOrOntoThreeLines() {
        // Balanced, two lines at 0.61, over the 0.6 floor. The sound break
        // costs under 3% but would come out at 0.595: the balanced two stay,
        // and the title doesn't go to three lines ("Aaaa / of / Bbbb Cccc").
        let width: (String) -> Double = {
            ["Aaaa of": 491.8, "Bbbb Cccc": 480, "Aaaa": 200, "of Bbbb Cccc": 504, "Aaaa of Bbbb": 700,
             "Cccc": 200, "of": 60, "of Bbbb": 520, "Bbbb": 300][$0] ?? 1000
        }
        let (runs, scale) = CardTitle.runs("Aaaa of Bbbb Cccc", story: false, measure: 300, width: width)
        XCTAssertEqual(runs, [.big("Aaaa of"), .big("Bbbb Cccc")])
        XCTAssertEqual(scale, 300 / 491.8, accuracy: 1e-9)
    }

    func testEveryTitleFitsTheMeasure() {
        let titles = ["The Grand Old Duke of York Inn and Restaurant at Kirkby Lonsdale Station",
                      "Gasthausbrauereiundwirtschaftzumgoldenenanker", "Ye Olde Trip to Jerusalem",
                      "The Royal Hotel and Station Bar, Brora", "Boxing the Compass", "Chief Petty Officer"]
        for title in titles {
            for isStory in [true, false] {
                let (runs, scale) = titleRuns(title, story: isStory)
                XCTAssertEqual(runs.map(\.text).joined(separator: " "), title, "every word, in order")
                for run in runs where run.isBig {
                    XCTAssertLessThanOrEqual(m.width(run.text, story.title()) * scale, 300.0001, "\(title): \(run.text)")
                }
            }
        }
        XCTAssertEqual(titleRuns("The Grand Old Duke of York Inn and Restaurant at Kirkby Lonsdale Station", story: false).runs.count, 4,
                       "past 0.6 on two lines, three lines and the small The")
    }

    // MARK: Balanced lines

    func testCitationsBalance() {
        let style = story.italic
        let lines = CardBreak.balanced("Pubs to the north, east, south and west of home port.", measure: 280) { m.width($0, style) }
        XCTAssertEqual(lines.count, 2)
        XCTAssertEqual(lines.joined(separator: " "), "Pubs to the north, east, south and west of home port.")
        let widths = lines.map { m.width($0, style) }
        XCTAssertLessThan(abs(widths[0] - widths[1]), 60, "even lines: \(lines)")
        XCTAssertTrue(widths.allSatisfy { $0 <= 280 })
        XCTAssertEqual(CardBreak.balanced("A pub in Scotland.", measure: 280) { m.width($0, style) }, ["A pub in Scotland."])
        XCTAssertEqual(CardBreak.balanced("", measure: 280) { m.width($0, style) }, [])
    }

    // MARK: The sheet

    func badge(_ id: BadgeID, pub: String = "The Ferry Inn", source: Pub.Source = .appleMaps) -> EarnedBadge {
        EarnedBadge(id: id, date: Date(timeIntervalSinceReferenceDate: 0), pubName: pub, pubSource: source)
    }

    func capTop(_ k: CardMetrics) -> Double { k.foot - m.ink("H", k.caps).ascent }

    /// The lowest ink of the plan's lines above the sign-off.
    func flowBottom(_ plan: CardPlan, roles: Set<CardPlan.Role>) -> Double {
        plan.lines.filter { roles.contains($0.role) }.map { $0.baseline + m.ink($0.text, $0.style).descent }.max() ?? 0
    }

    func testThePinCardsFootNeverMoves() {
        for format in KeepsakeFormat.allCases {
            let k = CardMetrics(format)
            for (id, named) in [(BadgeID.firstWatch, false), (.boxingTheCompass, true), (.northernWaters, true), (.scapaFlow, false)] {
                let words = CardLines.pin(badge(id, pub: "The Royal Hotel and Station Bar, Brora"), namePub: named, serial: 417)
                let plan = CardPlan.pin(words, form: id == .boxingTheCompass ? .star : .shield, format: format, measure: m)
                let signOff = plan.lines.first { $0.role == .signOff }
                XCTAssertEqual(signOff?.baseline, k.foot)
                XCTAssertEqual(signOff?.text, "Binnacle · No. 0417")
                XCTAssertEqual(plan.lines.first { $0.role == .header }?.baseline, k.head)
                // The words' last ink sits flowGap over the sign-off's cap top.
                let bottom = flowBottom(plan, roles: [.title, .smallItalic, .italic, .pubLine])
                XCTAssertEqual(bottom, capTop(k) - k.flowGap, accuracy: 0.34, "\(id) \(format)")
                for line in plan.lines { onGrid(line.baseline) }
                // The hero is centred between the zone's top and the title's ink, never past its size.
                let hero = try! XCTUnwrap(plan.hero)
                let title = plan.lines.first { $0.role == .title || $0.role == .smallItalic }!
                let titleTop = title.baseline - m.ink(title.text, title.style).ascent
                XCTAssertEqual(hero.y, (k.heroTop + titleTop - k.heroGap) / 2, accuracy: 1e-9)
                XCTAssertLessThanOrEqual(hero.size, k.pinFrameMax)
                XCTAssertEqual(plan.lightY, hero.y)
                XCTAssertEqual(plan.lubberTop, k.lubberTop, "the lubber mark on pin cards")
                if id == .boxingTheCompass {
                    XCTAssertNil(plan.ring, "no compass inside a compass")
                    XCTAssertLessThanOrEqual(hero.size * k.starExtent, titleTop - k.heroGap - k.heroTop + 1e-9)
                } else {
                    XCTAssertEqual(plan.ring?.radius ?? 0, k.ringRadius * hero.size, accuracy: 1e-9)
                }
            }
        }
        // At full size on a story the pin's frame is the art's largest class, 684 px.
        let plain = CardPlan.pin(CardLines.pin(badge(.firstWatch), namePub: false, serial: 417), form: .roundel, format: .story, measure: m)
        XCTAssertEqual(plain.hero?.size, 228)
        XCTAssertEqual(228 * 3, 684)
    }

    func testTheRingDropsItsInnerCircleOnRoundels() {
        let words = CardLines.pin(badge(.firstWatch), namePub: false, serial: 417)
        let roundel = CardPlan.pin(words, form: .roundel, format: .story, measure: m).ring!
        XCTAssertNil(roundel.inner)
        XCTAssertFalse(roundel.fiveDegreeTicks)
        let shield = CardPlan.pin(words, form: .shield, format: .story, measure: m).ring!
        XCTAssertEqual(shield.inner, shield.radius - 10)
        XCTAssertTrue(shield.fiveDegreeTicks)
    }

    func testRulesAreBrokenRoundTheirCapsOnOnePixel() {
        let plan = CardPlan.pin(CardLines.pin(badge(.scapaFlow), namePub: false, serial: 417), form: .lozenge, format: .story, measure: m)
        XCTAssertEqual(plan.rules.count, 2, "the title rule and the imprint rule")
        for (rule, text) in zip(plan.rules, ["Sealed orders opened", "Binnacle · No. 0417"]) {
            XCTAssertEqual((rule.y * 3 - 0.5).rounded(), rule.y * 3 - 0.5, accuracy: 1e-6, "a pixel's middle")
            XCTAssertEqual(rule.pieces.first?.from, 24)
            XCTAssertEqual(rule.pieces.last?.to, 336)
            let ink = m.ink(text, story.caps).width
            XCTAssertEqual(rule.pieces[0].to, 180 - ink / 2 - 10, accuracy: 1e-9)
            XCTAssertEqual(rule.pieces[1].from, 180 + ink / 2 + 10, accuracy: 1e-9)
        }
        XCTAssertEqual(plan.rules[0].y, 100 + 1.0 / 6, accuracy: 1e-9, "through the header's caps, as the spec's 300 px")
    }

    /// Google's logo: directly under `last`, the last line of the Google
    /// content it credits, with Google's clear space round it (10 pt above, 5
    /// below), and no other ink within that; above the sign-off and its rule.
    /// The ink is measured as the plan was, with `measure` (the class's own
    /// stand-in when nil), from the baselines the plan draws at.
    func checkCredit(_ plan: CardPlan, under last: String, _ k: CardMetrics, _ name: String, measure: StandInMeasure? = nil,
                     file: StaticString = #filePath, line: UInt = #line) throws {
        let m = measure ?? self.m
        let credit = try XCTUnwrap(plan.credit, name, file: file, line: line)
        XCTAssertEqual(credit.text, "Google Maps", file: file, line: line)
        XCTAssertEqual(credit.height, 16, file: file, line: line)
        onGrid(credit.top, file: file, line: line)
        let top = credit.top, bottom = credit.top + credit.height
        let google = try XCTUnwrap(plan.lines.last { $0.role == .pubLine }, name, file: file, line: line)
        XCTAssertEqual(google.text, last, name, file: file, line: line)
        let googleInk = google.baseline + m.ink(google.text, google.style).descent
        XCTAssertGreaterThanOrEqual(top, googleInk + k.creditGap - 1e-9, "\(name): 10 pt clear under the Google line", file: file, line: line)
        XCTAssertLessThanOrEqual(top, googleInk + k.creditGap + 1.0 / 3 + 1e-9, "\(name): directly under it, within a pixel", file: file, line: line)
        // No other ink in the logo's box and its clear space.
        for other in plan.lines {
            let ink = m.ink(other.text, other.style)
            let above = other.baseline + ink.descent <= top - k.creditGap + 1e-9
            let below = other.baseline - ink.ascent >= bottom + k.creditClearBelow - 1e-9
            XCTAssertTrue(above || below, "\(name): \(other.text) at \(other.baseline) against the logo \(top)–\(bottom)", file: file, line: line)
        }
        // Above the sign-off, its caps and its imprint rule, by more than the flow's gap.
        XCTAssertLessThanOrEqual(bottom + k.creditClearBelow, capTop(k) - k.flowGap + 1.0 / 3, name, file: file, line: line)
        XCTAssertLessThan(bottom, try XCTUnwrap(plan.rules.last).y, name, file: file, line: line)
        XCTAssertEqual(plan.lines.last { $0.role == .signOff }?.baseline, k.foot, file: file, line: line)
    }

    func testGooglesCreditSitsDirectlyUnderTheContentItCredits() throws {
        let longPub = "The Royal Hotel and Station Bar, Brora"
        for format in KeepsakeFormat.allCases {
            let k = CardMetrics(format)
            // A pin card: under the pub line, and the flow's gap to the sign-off under the logo's clear space.
            for (id, pub, form) in [(BadgeID.firstWatch, "The Ferry Inn", CardPinForm.roundel), (.boxingTheCompass, longPub, .star)] {
                let plan = CardPlan.pin(CardLines.pin(badge(id, pub: pub, source: .googlePlaces), namePub: true, serial: 417),
                                        form: form, format: format, measure: m)
                let pubLine = plan.lines.filter { $0.role == .pubLine }
                try checkCredit(plan, under: pubLine.last!.text, k, "\(id) \(format)")
                XCTAssertEqual(pubLine.map(\.text).joined(separator: " "), "At " + pub)
                let credit = try XCTUnwrap(plan.credit)
                XCTAssertEqual(credit.top + 16 + 5, capTop(k) - k.flowGap, accuracy: 0.67, "\(id) \(format): the flow ends at the logo's clear space")
                // The hero keeps its room above the title.
                let hero = try XCTUnwrap(plan.hero)
                let title = plan.lines.first { $0.role == .title || $0.role == .smallItalic }!
                XCTAssertGreaterThan(hero.size, 0)
                XCTAssertLessThanOrEqual(hero.y + hero.size / 2, title.baseline - m.ink(title.text, title.style).ascent, "\(id) \(format)")
                let apple = CardPlan.pin(CardLines.pin(badge(id, pub: pub), namePub: true, serial: 417), form: form, format: format, measure: m)
                XCTAssertNil(apple.credit, "an Apple pub carries no credit")
            }
            // The Rendezvous: under the address, the bearing's fix and the compass under the logo's clear space.
            for (name, address, last) in [("The Ship's Lantern", "12 The Shore, Leith", "12 The Shore · Leith"),
                                          ("The Commercial Hotel and Lounge Bar, Ayr", "Sandgate, Ayr KA7 1BX", "Sandgate · Ayr"),
                                          ("The Old Customs House", "11 Commercial Quay, Leith, Edinburgh EH6 6LX", "11 Commercial Quay · Leith"),
                                          ("Café de Kade", "11 Commercial Quay, Rotterdam-Delfshaven", "Rotterdam-Delfshaven")] {
                let pub = Pub(id: "google:x", name: name, coordinate: Coordinate(latitude: 55.97, longitude: -3.17), address: address, source: .googlePlaces)
                let plan = CardPlan.rendezvous(Rendezvous(pub: pub), format: format, measure: m)
                try checkCredit(plan, under: last, k, "\(name) \(format)")
                let credit = try XCTUnwrap(plan.credit)
                let bearing = try XCTUnwrap(plan.bearing), hero = try XCTUnwrap(plan.hero)
                XCTAssertGreaterThanOrEqual(bearing.fix - bearing.radius, credit.top + 16 + 5, "\(name) \(format): the fix under the logo")
                if hero.size > k.rendezvousCompass.floor {
                    XCTAssertGreaterThanOrEqual(bearing.to - bearing.fix, k.bearingMin + k.bearingInset - 1e-9,
                                                "\(name) \(format): the bearing keeps its length")
                }
                XCTAssertGreaterThanOrEqual(hero.size, k.rendezvousCompass.floor, "\(name) \(format)")
                let apple = Pub(id: "x", name: name, coordinate: pub.coordinate, address: address, source: .appleMaps)
                XCTAssertNil(CardPlan.rendezvous(Rendezvous(pub: apple), format: format, measure: m).credit)
            }
        }
    }

    /// Google's 10 pt clear space is measured from the Google line's ink as
    /// drawn, on its rounded baseline. Measured from the unrounded one, it lost
    /// up to a sixth of a point: on a Post, "12 THE SHORE · LEITH" is laid at
    /// 156.2 pt and drawn at 156.33, so with round capitals 0.01 em under the
    /// baseline the logo sat 9.88 pt under the line's ink. Checked for every
    /// overshoot from 0 to 0.02 em, on both formats, on the Rendezvous and on
    /// pin cards named at the same pub. Only the Rendezvous can show the
    /// fault: a pin card's lines always sit on the 3x grid, so the pin cards
    /// are there as a guard.
    func testGooglesClearSpaceIsMeasuredFromTheLinesAsDrawn() throws {
        let lantern = Pub(id: "google:x", name: "The Ship's Lantern", coordinate: Coordinate(latitude: 55.97, longitude: -3.17),
                          address: "12 The Shore, Leith", source: .googlePlaces)
        for format in KeepsakeFormat.allCases {
            let k = CardMetrics(format)
            for thousandths in 0...20 {
                let measure = StandInMeasure(roundCapsDescent: Double(thousandths) / 1000)
                let name = "\(format), round caps \(thousandths)/1000 em under the baseline"
                let meet = CardPlan.rendezvous(Rendezvous(pub: lantern), format: format, measure: measure)
                try checkCredit(meet, under: "12 The Shore · Leith", k, "rendezvous \(name)", measure: measure)
                for id in [BadgeID.firstWatch, .boxingTheCompass, .northernWaters] {
                    let words = CardLines.pin(badge(id, pub: "The Ship's Lantern", source: .googlePlaces), namePub: true, serial: 417)
                    let pin = CardPlan.pin(words, form: id == .boxingTheCompass ? .star : .roundel, format: format, measure: measure)
                    let last = try XCTUnwrap(pin.lines.last { $0.role == .pubLine }).text
                    try checkCredit(pin, under: last, k, "\(id) \(name)", measure: measure)
                }
            }
        }
    }

    func testALongPubLineBreaksOntoTwoFullSizeLinesOnEitherFormat() {
        for format in KeepsakeFormat.allCases {
            let k = CardMetrics(format)
            for pub in ["The Old Customs House at Leith", "The Royal Hotel and Station Bar, Brora, Sutherland"] {
                let plan = CardPlan.pin(CardLines.pin(badge(.firstWatch, pub: pub), namePub: true, serial: 1),
                                        form: .roundel, format: format, measure: m)
                let lines = plan.lines.filter { $0.role == .pubLine }
                XCTAssertEqual(lines.map(\.style.size), [12, 12], "\(pub) \(format): never shrunk, two caps lines at 12 pt")
                XCTAssertEqual(lines.map(\.text).joined(separator: " "), "At " + pub)
                XCTAssertTrue(lines.allSatisfy { m.width($0.text, $0.style) <= k.measure }, "\(pub) \(format)")
                XCTAssertEqual(lines[1].baseline - lines[0].baseline, k.capsAdvance, accuracy: 0.34)
            }
        }
        // A pub line that fits stays one line at 12 pt.
        let short = CardPlan.pin(CardLines.pin(badge(.firstWatch), namePub: true, serial: 1), form: .roundel, format: .post, measure: m)
        XCTAssertEqual(short.lines.filter { $0.role == .pubLine }.map(\.style.size), [12])
    }

    /// Every caps line on every card is 12 pt but the post's paper's kind,
    /// the story's paper drawn at 0.79 as an object on the card.
    func testNoCapsUnder12PointsButThePostPapersKind() {
        let cpo = Promotion(rank: RankLadder.ranks[5], date: Date(timeIntervalSinceReferenceDate: 0), pubName: "x", timeZoneIdentifier: "Europe/London")
        let record = CardLines.serviceRecord(rank: RankLadder.ranks[5], countries: 104, pins: 12, commissionedOn: Date(timeIntervalSinceReferenceDate: 0),
                                             in: TimeZone(identifier: "Europe/London")!, serial: 417)
        let longPub = "The Royal Hotel and Station Bar, Brora"
        for format in KeepsakeFormat.allCases {
            let plans = [
                CardPlan.pin(CardLines.pin(badge(.boxingTheCompass, pub: longPub, source: .googlePlaces), namePub: true, serial: 417),
                             form: .star, format: format, measure: m),
                CardPlan.serviceRecord(record, pins: 12, format: format, measure: m),
                CardPlan.promotion(CardLines.promotion(cpo, serial: 417), format: format, measure: m),
                CardPlan.rendezvous(Rendezvous(pub: Pub(id: "google:x", name: "The Commercial Hotel and Lounge Bar, Ayr",
                                                        coordinate: Coordinate(latitude: 55.46, longitude: -4.63),
                                                        address: "11 Commercial Quay, Rotterdam-Delfshaven", source: .googlePlaces)),
                                    format: format, measure: m),
            ]
            for line in plans.flatMap(\.lines) where line.style.face == .caps {
                if line.role == .paperKind && format == .post {
                    XCTAssertEqual(line.style.size, 12 * 228 / 288, accuracy: 1e-9, "the post's paper, an object at 0.79")
                } else {
                    XCTAssertEqual(line.style.size, 12, "\(format) \(line.role): \(line.text)")
                }
            }
        }
    }

    func testTheServiceRecord() throws {
        let words = CardLines.serviceRecord(rank: RankLadder.ranks[4], countries: 2, pins: 7, commissionedOn: Date(timeIntervalSinceReferenceDate: 0),
                                            in: TimeZone(identifier: "Europe/London")!, serial: 417)
        let plan = CardPlan.serviceRecord(words, pins: 7, format: .story, measure: m)
        XCTAssertNil(plan.lubberTop, "the bezel's own lubber mark does it")
        let year = try XCTUnwrap(plan.lines.first { $0.role == .commissioned })
        XCTAssertEqual(year.baseline, 540, "under the sign-off, with the compass's serial")
        XCTAssertEqual(year.text, "Commissioned 2001")
        let figures = plan.lines.filter { $0.role == .figure }
        XCTAssertEqual(figures.map(\.x), [115, 245])
        XCTAssertEqual(figures.map(\.text), ["2", "7"])
        let units = plan.lines.filter { $0.role == .unit }
        XCTAssertEqual(units.map(\.text), ["countries", "pins"])
        XCTAssertEqual(units[0].baseline - figures[0].baseline, 17, accuracy: 0.34)
        let rank = try XCTUnwrap(plan.lines.first { $0.role == .title })
        XCTAssertEqual(figures[0].baseline - rank.baseline, 44, accuracy: 0.34)
        // Every earned pin, one row up to 7.
        XCTAssertEqual(plan.pins.count, 7)
        XCTAssertEqual(Set(plan.pins.map(\.y)).count, 1)
        XCTAssertEqual(plan.pins[1].x - plan.pins[0].x, 42)
        XCTAssertEqual(plan.pins.map(\.frame), Array(repeating: 36, count: 7))
        // The compass centred in its zone, at most 200 pt, its parallel 6 pt outside the bezel.
        let hero = try XCTUnwrap(plan.hero)
        XCTAssertLessThanOrEqual(hero.size, 200)
        XCTAssertEqual(plan.parallel?.gap, hero.size / 2 + 6)
        XCTAssertNotNil(plan.divider)
        // The pins' ink sits flowGap over the sign-off's cap top.
        XCTAssertEqual(plan.pins[0].y - 18 + 0.95 * 36, capTop(story) - story.flowGap, accuracy: 0.67)

        let twelve = CardPlan.serviceRecord(words, pins: 12, format: .story, measure: m)
        XCTAssertEqual(Dictionary(grouping: twelve.pins, by: \.y).values.map(\.count).sorted(), [6, 6])
        let nine = CardPlan.serviceRecord(words, pins: 9, format: .story, measure: m)
        let rows = Dictionary(grouping: nine.pins, by: \.y).sorted { $0.key < $1.key }.map(\.value.count)
        XCTAssertEqual(rows, [5, 4], "the longer row on top")
        XCTAssertEqual(nine.pins.map(\.index), Array(0..<9), "in the order earned")
        XCTAssertTrue(CardPlan.serviceRecord(words, pins: 7, format: .post, measure: m).pins.isEmpty, "a post has no row")
        XCTAssertEqual(CardPlan.serviceRecord(words, pins: 7, format: .post, measure: m).lines.first { $0.role == .commissioned }?.baseline, 415)
    }

    func testTheRendezvous() throws {
        func pub(_ name: String, _ address: String?, _ source: Pub.Source = .googlePlaces) -> Pub {
            Pub(id: "google:x", name: name, coordinate: Coordinate(latitude: 55.97, longitude: -3.17), address: address, source: source)
        }
        for format in KeepsakeFormat.allCases {
            let k = CardMetrics(format)
            let r = Rendezvous(pub: pub("The Ship's Lantern", "12 The Shore, Leith"))
            let plan = CardPlan.rendezvous(r, format: format, measure: m)
            XCTAssertNil(plan.lubberTop, "no lubber mark: the bearing meets the bezel's own")
            XCTAssertEqual(plan.lines.first { $0.role == .smallItalic }?.baseline, k.nameFirstAfterThe)
            let name = plan.lines.filter { $0.role == .title }
            let address = try XCTUnwrap(plan.lines.first { $0.role == .pubLine })
            XCTAssertEqual(address.text, "12 The Shore · Leith")
            XCTAssertEqual(address.baseline - name.last!.baseline, k.addressDrop, accuracy: 0.34)
            XCTAssertEqual(plan.lines.first { $0.role == .signOff }?.text, "Binnacle")
            try checkCredit(plan, under: "12 The Shore · Leith", k, "rendezvous \(format)")
            let hero = try XCTUnwrap(plan.hero)
            let limits = k.rendezvousCompass
            XCTAssertTrue((limits.floor...limits.max).contains(hero.size))
            let bearing = try XCTUnwrap(plan.bearing)
            XCTAssertEqual(bearing.to, hero.y - hero.size / 2 + 2, accuracy: 1e-9)
            XCTAssertGreaterThan(bearing.from, bearing.fix)
            XCTAssertGreaterThan(hero.size, limits.floor)
            XCTAssertGreaterThanOrEqual(bearing.to - bearing.fix, k.bearingMin + k.bearingInset - 1e-9)
            XCTAssertEqual(hero.y + hero.size / 2, capTop(k) - k.flowGap - 4, accuracy: 1e-9, "the compass's foot")
            XCTAssertEqual(plan.lightY, hero.y - hero.size / 4)
        }
        // A long address: street over town.
        let long = CardPlan.rendezvous(Rendezvous(pub: pub("Café de Kade", "11 Commercial Quay, Rotterdam-Delfshaven")),
                                       format: .story, measure: m)
        XCTAssertEqual(long.lines.filter { $0.role == .pubLine }.map(\.text), ["11 Commercial Quay", "Rotterdam-Delfshaven"])
        XCTAssertNil(CardPlan.rendezvous(Rendezvous(pub: pub("Café de Kade", nil, .appleMaps)), format: .post, measure: m).credit)
    }

    /// Under Google's credit the Rendezvous's compass gives its room before
    /// the bearing does: down to its floor the bearing keeps `bearingMin`
    /// from the fix to the bezel (32 pt to the line's end, `bearingInset`
    /// inside it); at the floor the compass stays and the bearing gives.
    func testTheRendezvousCompassGivesBeforeItsBearing() throws {
        func card(_ name: String, _ address: String, _ source: Pub.Source, _ format: KeepsakeFormat) -> CardPlan {
            let pub = Pub(id: source == .googlePlaces ? "google:x" : "x", name: name, coordinate: Coordinate(latitude: 58.01, longitude: -3.85),
                          address: address, source: source)
            return CardPlan.rendezvous(Rendezvous(pub: pub), format: format, measure: m)
        }
        let brora = "The Royal Hotel and Station Bar, Brora", ayr = "The Commercial Hotel and Lounge Bar, Ayr"
        let grand = "The Grand Old Duke of York Inn and Restaurant at Kirkby Lonsdale Station"
        let square = "Fountain Square, Brora KW9 6NX", quay = "11 Commercial Quay, Rotterdam-Delfshaven"
        // Ordinary long Google cards. With the compass stopped at 100 pt
        // (Story 120) the credit left them 26.5, 14.5 and 22.1 pt of bearing
        // on a Post, and 24.5 on a Story. The Brora name over the two-line
        // address on a Post is the one that reaches the floor: 84 pt, and
        // 28.5 pt from the fix to the bezel (30.5 to the line's end).
        for (name, address, format) in [(brora, square, KeepsakeFormat.post), (brora, quay, .post), (ayr, quay, .post),
                                        (brora, quay, .story), (ayr, quay, .story)] {
            let k = CardMetrics(format)
            let label = "\(name), \(address), \(format)"
            let plan = card(name, address, .googlePlaces, format)
            let hero = try XCTUnwrap(plan.hero), bearing = try XCTUnwrap(plan.bearing)
            XCTAssertGreaterThanOrEqual(hero.size, k.rendezvousCompass.floor, label)
            if name == brora && address == quay && format == .post {
                XCTAssertEqual(hero.size, k.rendezvousCompass.floor, "\(label): at the floor")
                XCTAssertLessThan(bearing.to - bearing.fix - k.bearingInset, k.bearingMin, "\(label): at the floor the bearing gives")
                XCTAssertGreaterThan(bearing.to - bearing.fix - k.bearingInset, k.bearingMin - 2, "\(label): by under 2 pt")
            } else {
                XCTAssertGreaterThan(hero.size, k.rendezvousCompass.floor, label)
                XCTAssertGreaterThanOrEqual(bearing.to - bearing.fix, k.bearingMin + k.bearingInset - 1e-9,
                                            "\(label): the bearing keeps its length")
            }
            XCTAssertLessThan(hero.size, format == .story ? 120 : 100, "\(label): the compass gave the room")
            try checkCredit(plan, under: try XCTUnwrap(plan.lines.last { $0.role == .pubLine }).text, k, label)
            // The same pub from Apple, with no credit: the full bearing and a bigger compass.
            let apple = card(name, address, .appleMaps, format)
            let appleBearing = try XCTUnwrap(apple.bearing)
            XCTAssertEqual(appleBearing.to - appleBearing.fix, k.bearingMin + k.bearingInset, accuracy: 1e-9, label)
            XCTAssertGreaterThan(try XCTUnwrap(apple.hero).size, hero.size, label)
        }
        // The rule on every card: over its floor the compass leaves the bearing its length.
        for format in KeepsakeFormat.allCases {
            let k = CardMetrics(format)
            for name in [brora, ayr, grand, "The Ship's Lantern", "Café de Kade"] {
                for address in [square, quay, "12 The Shore, Leith"] {
                    for source in [Pub.Source.googlePlaces, .appleMaps] {
                        let plan = card(name, address, source, format)
                        let hero = try XCTUnwrap(plan.hero), bearing = try XCTUnwrap(plan.bearing)
                        let label = "\(name), \(address), \(source), \(format)"
                        XCTAssertGreaterThanOrEqual(hero.size, k.rendezvousCompass.floor, label)
                        XCTAssertLessThanOrEqual(hero.size, k.rendezvousCompass.max, label)
                        if hero.size > k.rendezvousCompass.floor {
                            XCTAssertGreaterThanOrEqual(bearing.to - bearing.fix, k.bearingMin + k.bearingInset - 1e-9, label)
                        }
                    }
                }
            }
        }
        // Past the floor, as before it: the 72-character name on three lines
        // over a two-line address leaves a Post's compass at its floor and
        // the bearing short (19.5 pt with this measure). The fix stays clear
        // of the bezel and the credit keeps its space. A Story fits it whole.
        let post = CardMetrics(.post)
        let extreme = card(grand, quay, .googlePlaces, .post)
        let hero = try XCTUnwrap(extreme.hero), bearing = try XCTUnwrap(extreme.bearing)
        XCTAssertEqual(hero.size, post.rendezvousCompass.floor)
        XCTAssertLessThan(bearing.to - bearing.fix, post.bearingMin, "the bearing gives past the floor")
        XCTAssertGreaterThan(bearing.to - bearing.fix, 0)
        XCTAssertLessThan(bearing.fix + bearing.radius, hero.y - hero.size / 2, "the fix clear of the bezel")
        XCTAssertEqual(hero.y + hero.size / 2, capTop(post) - post.flowGap - post.compassLift, accuracy: 1e-9, "the compass's foot stays put")
        try checkCredit(extreme, under: "Rotterdam-Delfshaven", post, "the extreme on a post")
        let story = CardMetrics(.story)
        let tall = card(grand, quay, .googlePlaces, .story)
        XCTAssertGreaterThan(try XCTUnwrap(tall.hero).size, story.rendezvousCompass.floor)
        XCTAssertEqual(try XCTUnwrap(tall.bearing).to - tall.bearing!.fix, story.bearingMin + story.bearingInset, accuracy: 1e-9)
    }

    func testThePromotion() throws {
        let cpo = Promotion(rank: RankLadder.ranks[5], date: Date(timeIntervalSinceReferenceDate: 0), pubName: "x", timeZoneIdentifier: "Europe/London")
        for format in KeepsakeFormat.allCases {
            let k = CardMetrics(format)
            let plan = CardPlan.promotion(CardLines.promotion(cpo, serial: 417), format: format, measure: m)
            XCTAssertNil(plan.lines.first { $0.role == .header }, "no header: the paper's kind opens the card")
            XCTAssertEqual(plan.rules.count, 1, "the imprint rule only")
            let paper = try XCTUnwrap(plan.paper)
            XCTAssertEqual(paper.width * 4, paper.height * 3)
            XCTAssertEqual(paper.x + paper.width / 2, 180)
            // The paper's foot sits as far above the sign-off on a post as on a story (about 32 pt).
            XCTAssertEqual(capTop(k) - (paper.y + paper.height), capTop(story) - (100 + 384), accuracy: 1e-9)
            let rank = try XCTUnwrap(plan.lines.first { $0.role == .paperRank })
            XCTAssertEqual(rank.text, "Chief Petty Officer")
            XCTAssertLessThanOrEqual(m.width(rank.text, rank.style), 226.7 * paper.scale + 1e-6, "one line, fitted")
            XCTAssertGreaterThanOrEqual(rank.style.size, 36 * paper.scale * 0.7)
            let body = plan.lines.filter { $0.role == .paperBody }
            XCTAssertGreaterThanOrEqual(body.count, 2)
            XCTAssertTrue(body.allSatisfy { m.width($0.text, $0.style) <= 220 * paper.scale }, "balanced within 220 pt")
            XCTAssertEqual(body.map(\.text).joined(separator: " "), KeepsakeCopy.paperBody(cpo.rank))
            XCTAssertEqual(plan.lines.first { $0.role == .paperKind }?.text, "Certificate of Service")
            XCTAssertEqual(plan.lightY, paper.y + 0.4 * paper.height)
            // The insignia as drawn on the paper keeps its studs, on a post too (about 43.6 pt there).
            XCTAssertGreaterThanOrEqual(paper.insignia.size * CardMetrics.pieceFill, CardMetrics.studsFrom, "\(format): the insignia's studs")
        }
        XCTAssertEqual(CardPlan.promotion(CardLines.promotion(cpo, serial: 1), format: .story, measure: m).paper.map { [$0.x, $0.y, $0.width, $0.height] },
                       [36, 100, 288, 384])
        XCTAssertEqual(CardPlan.promotion(CardLines.promotion(cpo, serial: 1), format: .post, measure: m).paper.map { [$0.x, $0.y, $0.width, $0.height] },
                       [66, 55, 228, 304])
    }
}
