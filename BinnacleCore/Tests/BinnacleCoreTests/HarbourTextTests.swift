import XCTest
@testable import BinnacleCore

final class HarbourTextTests: XCTestCase {
    typealias T = HarbourText

    /// Lowercased, with curly apostrophes made straight and every run of
    /// non-letters made one space, padded, so phrases match as whole words
    /// ("rounded" isn't "round").
    func words(_ line: String) -> String {
        let lower = line.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
        var out = " "
        var gap = false
        for ch in lower {
            if ch.isLetter || ch == "'" {
                out.append(ch)
                gap = false
            } else if !gap {
                out.append(" ")
                gap = true
            }
        }
        return out + " "
    }

    func says(_ line: String, _ phrase: String) -> Bool { words(line).contains(" " + phrase + " ") }

    // These follow the owner's direction: nothing that pushes drinking, no
    // racing, no buying rounds, and a harbour that describes rather than invites.

    func testNoLineMentionsDrinkingAmounts() {
        let amounts = ["pint", "pints", "drink", "drinks", "dram", "drams", "shot", "shots", "units", "bottle", "bottles",
                       "jug", "pitcher", "another one", "one more", "last orders", "a half", "double"]
        for line in T.all { for a in amounts { XCTAssertFalse(says(line, a), "\"\(line)\" says \(a)") } }
        // "Legal drinking age" is the age line, not an amount.
        XCTAssertTrue(says(T.ageLine, "legal drinking age"))
    }

    func testNoLineRacesOrBuysRounds() {
        let banned = ["race", "races", "racing", "first to", "fastest", "beat", "winner", "round", "rounds", "buy", "buys",
                      "buying", "bought", "my shout", "your shout", "on me", "the bar"]
        for line in T.all { for b in banned { XCTAssertFalse(says(line, b), "\"\(line)\" says \(b)") } }
        XCTAssertTrue(T.countsFooter.contains("Rounded"), "rounded counts pass: whole words only")
    }

    func testNoLineInvitesPeopleOut() {
        let inviting = ["join them", "join us", "join in", "head over", "head down", "come along", "come over", "come down",
                        "come join", "see you there", "don't miss", "get down", "pop in", "pop over", "swing by", "drop by",
                        "drop in", "they're waiting", "go now"]
        for line in T.all { for i in inviting { XCTAssertFalse(says(line, i), "\"\(line)\" says \(i)") } }
    }

    func testStrangerCountsAreWordsWithoutDigits() {
        var lines = AnchoredCount.allCases.compactMap(T.anchored) + HeadingCount.allCases.compactMap(T.heading)
        lines += AnchoredCount.allCases.compactMap(T.anchoredShort) + T.plateLines
        lines += [T.nothingToReport, T.aRidingLight, T.ridingLightThere, T.crewAtAnchor]
        for line in lines {
            XCTAssertFalse(line.unicodeScalars.contains { CharacterSet.decimalDigits.contains($0) }, line)
        }
        XCTAssertEqual(T.anchored(.few), "A few at anchor")
        XCTAssertEqual(T.anchored(.several), "Several at anchor")
        XCTAssertEqual(T.heading(.some), "Some heading in")
        XCTAssertEqual(T.heading(.several), "Several heading in")
        XCTAssertNil(T.anchored(.nothing))
        XCTAssertNil(T.heading(.nothing))
        XCTAssertEqual(T.nothingToReport, "Nothing to report")
    }

    func testThePlateNeverCarriesANameOrCallsign() {
        let callsignWords = Set((Callsign.qualifiers + Callsign.names).map { $0.lowercased() })
        for line in T.plateLines {
            for w in words(line).split(separator: " ") { XCTAssertFalse(callsignWords.contains(String(w)), "\(line) has \(w)") }
        }
    }

    func testThePlateRow() {
        let few = PlaceTally(anchored: .few, heading: .some, riding: true)
        let row = T.plateRow(.tally(few), crewAtAnchor: false)
        XCTAssertEqual(row.left, "A few at anchor")
        XCTAssertEqual(row.right, "Some heading in")
        XCTAssertTrue(row.ridingLight)
        XCTAssertEqual(row.spoken, "Harbour: a few at anchor, some heading in, a riding light.")
        let crew = T.plateRow(.tally(few), crewAtAnchor: true)
        XCTAssertEqual(crew.left, "Crew at anchor")
        XCTAssertEqual(crew.right, "A few · Some heading in")
        // On a narrow plate, the anchor beside it says at anchor; the spoken line keeps it all.
        XCTAssertEqual(crew.leftCompact, "Crew")
        XCTAssertEqual(crew.spoken, "Harbour: crew at anchor, a few at anchor, some heading in, a riding light.")
        XCTAssertNil(row.leftCompact, "nothing shorter to say")
        XCTAssertNil(T.plateRow(.nothingToReport, crewAtAnchor: true).leftCompact, "alone on its row, it has the room")
        let headingOnly = T.plateRow(.tally(PlaceTally(anchored: .nothing, heading: .several, riding: true)), crewAtAnchor: false)
        XCTAssertEqual(headingOnly.left, "Several heading in")
        XCTAssertNil(headingOnly.right)
        XCTAssertFalse(headingOnly.ridingLight)
        XCTAssertEqual(T.plateRow(.nothingToReport, crewAtAnchor: false).left, "Nothing to report")
        XCTAssertEqual(T.plateRow(.noWord, crewAtAnchor: false).left, "No word from the harbour")
        XCTAssertEqual(T.plateRow(.waiting, crewAtAnchor: false).left, "", "keeps its height, empty")
        let notOpen = T.plateRow(.notOpen, crewAtAnchor: true)
        XCTAssertEqual(notOpen.left, "The harbour isn't open yet")
        XCTAssertNil(notOpen.right)
        XCTAssertFalse(notOpen.ridingLight)
        XCTAssertEqual(notOpen.spoken, "Harbour: not open yet.")
        XCTAssertEqual(T.notOpenYet, "The harbour isn't open yet.")
    }

    func testThePlateRowsMarksReadWhatTheWordsCount() {
        // The anchor only beside a count at anchor (or crew at anchor).
        let few = T.plateRow(.tally(PlaceTally(anchored: .few, heading: .some, riding: true)), crewAtAnchor: false)
        XCTAssertEqual(few.leftMark, .anchor)
        XCTAssertNil(few.rightMark)
        let crew = T.plateRow(.tally(PlaceTally(anchored: .few, heading: .some, riding: false)), crewAtAnchor: true)
        XCTAssertEqual(crew.leftMark, .anchor)
        XCTAssertEqual(crew.rightMark, .anchor, "the count at anchor moved right, with its anchor")
        let crewOnlyThere = T.plateRow(.tally(PlaceTally(anchored: .nothing, heading: .some, riding: false)), crewAtAnchor: true)
        XCTAssertEqual(crewOnlyThere.leftMark, .anchor)
        XCTAssertNil(crewOnlyThere.rightMark, "no count at anchor on the right, so no anchor there")
        XCTAssertEqual(T.plateRow(.waiting, crewAtAnchor: true).leftMark, .anchor)
        // Heading in on the left gets its own mark.
        let heading = T.plateRow(.tally(PlaceTally(anchored: .nothing, heading: .several, riding: false)), crewAtAnchor: false)
        XCTAssertEqual(heading.left, "Several heading in")
        XCTAssertEqual(heading.leftMark, .headingIn)
        // Lines about the harbour itself carry none.
        for reading in [TallyReading.nothingToReport, .noWord, .uncharted, .notOpen, .tally(.nothing)] {
            let row = T.plateRow(reading, crewAtAnchor: false)
            XCTAssertNil(row.leftMark, row.left)
            XCTAssertNil(row.rightMark, row.left)
        }
        // A lit pub with nobody heading in: no right words, and the riding light still ends the row.
        let lit = T.plateRow(.tally(PlaceTally(anchored: .few, heading: .nothing, riding: true)), crewAtAnchor: false)
        XCTAssertNil(lit.right)
        XCTAssertTrue(lit.ridingLight)
        XCTAssertEqual(lit.spoken, "Harbour: a few at anchor, a riding light.")
    }

    func testEveryStateHasAVoiceOverSentence() {
        let hp = HarbourFixtures.lantern
        for reading in T.plateReadings {
            for crew in [false, true] {
                let s = T.plateRow(reading, crewAtAnchor: crew).spoken
                XCTAssertTrue(s.hasPrefix("Harbour") && s.hasSuffix("."), s)
            }
        }
        for phase in [HarbourPhase.dark, .underWay(hp), .anchored(hp)] {
            for seen in SeenBy.allCases {
                let s = T.spokenLantern(phase, seenBy: seen)
                XCTAssertTrue(s.hasPrefix("Harbour. ") && s.hasSuffix("."), s)
            }
            XCTAssertFalse(T.standing(phase, end: "23:11").isEmpty)
        }
        XCTAssertEqual(T.spokenLantern(.anchored(hp), seenBy: .crew), "Harbour. At anchor at The Ship's Lantern, seen by your crew.")
        for reading in T.crewReadings(hp) {
            XCTAssertTrue(T.spokenCrew(label: "Ailsa", callsign: "Grey Fulmar", reading: reading).hasSuffix("."))
        }
        XCTAssertEqual(T.crewLine(.showing(way: .anchored, pub: hp, riding: true, movingOn: false), here: true), "At anchor here\u{00A0}· riding light")
        XCTAssertEqual(T.crewLine(.showing(way: .underWay, pub: HarbourFixtures.customs, riding: false, movingOn: false), here: false),
                       "Bound for The Old Customs House")
        XCTAssertEqual(T.crewLine(.dark, here: true), "Dark")
        XCTAssertEqual(T.crewLine(.noWord, here: true), "No word from the harbour")
        XCTAssertEqual(T.spokenCrew(label: "Ailsa", callsign: nil, reading: .noWord), "Ailsa. No word from the harbour.")
    }

    func testTheJoinCardPromisesStrangersNoNames() {
        // Strangers see counts, never who: the card's first line says so too.
        for line in [T.joinLede, T.joinFooter] + T.joinFacts.prefix(2) {
            XCTAssertFalse(says(line, "who's") || says(line, "who"), line)
        }
        XCTAssertTrue(T.joinLede.contains("crew"))
        XCTAssertTrue(T.joinLede.contains("rounded count"))
    }

    func testTheWordsMatchTheRules() {
        XCTAssertTrue(T.ridingLightNote.contains("3 hours"))
        XCTAssertEqual(HarbourRules.ridingLight, 3 * 3600)
        XCTAssertTrue(T.movingOnNote.contains("30 minutes"))
        XCTAssertEqual(HarbourRules.movingOn, 30 * 60)
        XCTAssertEqual(T.goodFor(minutes: HarbourRules.codeLifetime / 60), "Good for 5 minutes")
        XCTAssertEqual(T.tonight(Callsign(qualifier: 0, name: 0)!), "Tonight: Grey Fulmar")
        XCTAssertEqual(T.linkInvitation, "Binnacle Compass · True bearing to the pub")
        XCTAssertEqual([T.harbour, T.underWay, T.atAnchor, T.dark, T.crew, T.ridingLight],
                       ["Harbour", "Under way", "At anchor", "Dark", "Crew", "Riding light"])
        XCTAssertEqual(T.position(nil), "Dark")
        XCTAssertEqual(T.joinFacts.count, 4)
        XCTAssertEqual(HarbourAPI.ReportCategory.allCases.map(T.reportCategory),
                       ["Someone in my crew", "Someone I think is under 18", "A safety worry", "Something else"])
    }

    func testTheScreensWords() {
        // The join card opens the terms from these words in the consent line.
        XCTAssertTrue(T.consentLine.contains(T.harbourTerms))
        XCTAssertEqual(T.codeCaption(name: "Islay", minutes: 5), "Islay\u{00A0}· good for 5 minutes")
        XCTAssertEqual(T.codeCaption(name: "Islay", minutes: 1), "Islay\u{00A0}· good for 1 minute")
        XCTAssertEqual(T.spokenDemo(T.spokenLantern(.dark, seenBy: .crew)), "Demo. Harbour. You're dark.")
        XCTAssertTrue(T.spokenDemo("Harbour: nothing to report.").hasSuffix("."))
    }

    func testEveryLineIsTidy() {
        for line in T.all {
            XCTAssertFalse(line.isEmpty)
            XCTAssertEqual(line, line.trimmingCharacters(in: .whitespacesAndNewlines), line)
            XCTAssertFalse(line.contains("  "), line)
            XCTAssertFalse(line.contains("Optional("), line)
        }
    }
}
