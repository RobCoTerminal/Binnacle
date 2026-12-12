import XCTest
@testable import BinnacleCore

final class HarbourPairingTests: XCTestCase {
    func testTheWordListIsFixed() {
        let list = PairingWords.list
        XCTAssertEqual(list.count, 256)
        XCTAssertEqual(Set(list).count, 256)
        XCTAssertEqual(list, list.sorted(), "kept in order, so a person can read it")
        for w in list {
            XCTAssertTrue((3...10).contains(w.count), w)
            XCTAssertTrue(w.unicodeScalars.allSatisfy { ("a"..."z").contains($0) }, w)
        }
        for w in ["gale", "oar", "tide"] { XCTAssertTrue(list.contains(w), w) }
        // Pairs that sound alike on a call were left out.
        for pair in [("dale", "gale"), ("spar", "star"), ("elm", "helm"), ("hull", "gull"), ("knoll", "knot"),
                     ("moth", "moss"), ("wheat", "wheel"), ("garnet", "gannet"), ("reed", "reef"), ("crag", "crab")] {
            XCTAssertFalse(list.contains(pair.0) && list.contains(pair.1), "\(pair)")
        }
        // So were rhymes: at most one word from each group, in British,
        // Scottish or American speech.
        let rhymes: [[String]] = [
            ["gale", "sail", "whale", "hail"], ["bell", "shell", "swell"], ["seal", "eel", "wheel", "creel", "keel", "reel"],
            ["oar", "shore", "boar", "moor"], ["ridge", "bridge"], ["hedge", "ledge", "sedge"], ["cliff", "skiff"],
            ["sand", "strand"], ["glen", "wren", "fen"], ["pine", "brine", "line"], ["rain", "chain", "grain", "lane"],
            ["clover", "plover"], ["hawk", "auk", "loch", "rock", "dock"], ["bay", "spray", "clay", "brae"], ["west", "crest"],
            ["moon", "dune", "lagoon", "loon"], ["finch", "winch"], ["fern", "stern", "tern"], ["granite", "gannet", "planet"],
            ["raven", "haven"], ["ferry", "berry", "skerry", "cherry"], ["coral", "sorrel", "laurel"], ["dawn", "thorn", "corn", "swan"],
            ["valley", "galley"], ["nettle", "kettle"], ["mill", "quill"], ["star", "haar"], ["surf", "turf"],
            ["cove", "grove"], ["drift", "thrift", "swift"], ["pier", "weir", "deer"], ["jetty", "eddy"], ["yarrow", "mallow"],
            ["rudder", "cutter"], ["badger", "ladder"], ["ember", "amber"], ["vole", "shoal", "mole"], ["snow", "crow", "voe"],
        ]
        for group in rhymes {
            XCTAssertLessThanOrEqual(group.filter(list.contains).count, 1, "\(group)")
        }
        let drink: Set<String> = ["ale", "beer", "pint", "rum", "gin", "dram", "port", "stout", "cask", "keg", "jar", "tot", "barley"]
        XCTAssertTrue(drink.isDisjoint(with: list))
    }

    func testWordsComeFromThreeBytes() {
        XCTAssertNil(PairingWords.words(from: [1, 2]))
        XCTAssertEqual(PairingWords.words(from: [0, 1, 255, 9]), [PairingWords.list[0], PairingWords.list[1], PairingWords.list[255]])
        let gale = UInt8(PairingWords.list.firstIndex(of: "gale")!)
        let oar = UInt8(PairingWords.list.firstIndex(of: "oar")!)
        let tide = UInt8(PairingWords.list.firstIndex(of: "tide")!)
        let words = PairingWords.words(from: [gale, oar, tide])!
        XCTAssertEqual(PairingWords.line(words), "GALE · OAR · TIDE")
        XCTAssertEqual(PairingWords.spoken(words), "Gale, oar, tide.")
    }

    func testAKeySomeoneSteppedInWithShowsOtherWords() {
        // The app derives three bytes from the pair key with HKDF (labelled
        // `wordsInfo`); a key someone else put in the middle gives other bytes.
        // Each byte names its own word, so any byte that differs shows a
        // different word in that place, and all three match only when all
        // three bytes do: once in 2^24.
        var rng = SeededRandom(seed: 5)
        for _ in 0..<500 {
            let mine = (0..<3).map { _ in UInt8.random(in: 0...255, using: &rng) }
            var theirs = mine
            let place = Int.random(in: 0..<3, using: &rng)
            theirs[place] ^= UInt8.random(in: 1...255, using: &rng)
            let a = PairingWords.words(from: mine)!, b = PairingWords.words(from: theirs)!
            XCTAssertNotEqual(a[place], b[place])
            for other in 0..<3 where other != place { XCTAssertEqual(a[other], b[other]) }
        }
        XCTAssertEqual(Set((0...255).map { PairingWords.words(from: [UInt8($0), 0, 0])![0] }).count, 256)
        XCTAssertEqual(HarbourCrypto.wordsInfo, Array("binnacle words v2".utf8), "a new list, a new label")
    }

    func testBringingAboardNeedsBothPeople() {
        typealias B = BringAboard
        XCTAssertEqual(B.outcome(mine: nil, theirs: nil, slotLapsed: false), .waiting)
        XCTAssertEqual(B.outcome(mine: .bringAboard, theirs: nil, slotLapsed: false), .waiting)
        XCTAssertEqual(B.outcome(mine: nil, theirs: .bringAboard, slotLapsed: false), .waiting)
        XCTAssertEqual(B.outcome(mine: .bringAboard, theirs: .bringAboard, slotLapsed: false), .crew)
        XCTAssertEqual(B.outcome(mine: .bringAboard, theirs: .bringAboard, slotLapsed: true), .crew, "both answered in time")
        XCTAssertEqual(B.outcome(mine: .bringAboard, theirs: .notThem, slotLapsed: false), .ended)
        XCTAssertEqual(B.outcome(mine: .notThem, theirs: .bringAboard, slotLapsed: false), .ended)
        XCTAssertEqual(B.outcome(mine: .bringAboard, theirs: nil, slotLapsed: true), .ended)
        XCTAssertTrue(B.hasRoom(crew: 23))
        XCTAssertFalse(B.hasRoom(crew: 24))
        XCTAssertEqual(B.ttl(link: false), 300)
        XCTAssertEqual(B.ttl(link: true), 900)
    }

    func testTheInviteCarriesAKeyAndASlotOnly() {
        let key = [UInt8](repeating: 7, count: 32), slot = [UInt8](0..<16)
        let invite = HarbourInvite(publicKey: key, slot: slot)!
        XCTAssertEqual(invite.fragment, "v1.BwcHBwcHBwcHBwcHBwcHBwcHBwcHBwcHBwcHBwcHBwc.AAECAwQFBgcICQoLDA0ODw")
        XCTAssertEqual(HarbourInvite(fragment: invite.fragment), invite)
        XCTAssertEqual(HarbourInvite(fragment: "#" + invite.fragment), invite)
        XCTAssertEqual(invite.slotID, "AAECAwQFBgcICQoLDA0ODw")
        XCTAssertTrue(HarbourAPI.isSlot(invite.slotID))
        XCTAssertNil(HarbourInvite(publicKey: [1], slot: slot))
        XCTAssertNil(HarbourInvite(publicKey: key, slot: [1]))
        for bad in ["", "v2." + invite.fragment.dropFirst(3), "v1.abc.def", invite.fragment + ".x",
                    invite.fragment.replacingOccurrences(of: "-", with: "+") + "==", "v1..AAECAwQFBgcICQoLDA0ODw"] {
            XCTAssertNil(HarbourInvite(fragment: bad), bad)
        }
    }

    func testTagsAreForOneSenderAndOneNight() {
        let m = HarbourCrypto.tagMessage(senderKey: [1, 2, 3], night: "2026-12-11")
        XCTAssertEqual(m, Array("binnacle tag v1".utf8) + [0, 1, 2, 3, 0] + Array("2026-12-11".utf8))
        XCTAssertNotEqual(m, HarbourCrypto.tagMessage(senderKey: [1, 2, 3], night: "2026-12-12"))
        XCTAssertNotEqual(HarbourCrypto.pairKeyInfo, HarbourCrypto.wordsInfo)
    }

    func testThePairKeysInfoPutsTheOpenerFirst() {
        let a = [UInt8](repeating: 1, count: 32), b = [UInt8](repeating: 2, count: 32)
        XCTAssertEqual(HarbourCrypto.pairInfo(opener: a, asker: b), Array("binnacle crew v1".utf8) + a + b)
        XCTAssertNotEqual(HarbourCrypto.pairInfo(opener: a, asker: b), HarbourCrypto.pairInfo(opener: b, asker: a))
    }

    func testSealedBoxesAuthenticateWhereTheyBelong() {
        let tag = [UInt8](0..<16), slot = [UInt8](repeating: 9, count: 16)
        XCTAssertEqual(HarbourCrypto.noteContext(tag: tag), Array("binnacle note v1".utf8) + [0] + tag)
        XCTAssertEqual(HarbourCrypto.aboardContext(slot: slot, part: .ask), Array("binnacle aboard v1".utf8) + [0] + slot + [0] + Array("ask".utf8))
        let parts = HarbourCrypto.AboardPart.allCases.map { HarbourCrypto.aboardContext(slot: slot, part: $0) }
        XCTAssertEqual(Set(parts).count, 3, "a box can't pass as another part")
        XCTAssertNotEqual(HarbourCrypto.aboardContext(slot: slot, part: .reply), HarbourCrypto.aboardContext(slot: tag, part: .reply))
        XCTAssertNotEqual(HarbourCrypto.noteContext(tag: tag), HarbourCrypto.noteContext(tag: slot))
    }
}

final class HarbourNoteTests: XCTestCase {
    typealias F = HarbourFixtures
    let now = HarbourFixtures.local(2026, 12, 11, 21)

    func anchoredWithLight() -> HarbourSelf {
        var me = HarbourSelf()
        me.dropAnchor(at: F.lantern, fix: F.fix(5), now: now, in: F.london)
        me.raiseRidingLight(now: now, in: F.london)
        return me
    }

    func testANoteIsPaddedTo256AndReadsBack() throws {
        let grey = Callsign(qualifier: 0, name: 0)
        let note = CrewNote(anchoredWithLight(), callsign: grey, now: now, in: F.london)!
        let bytes = try XCTUnwrap(note.plaintext())
        XCTAssertEqual(bytes.count, 256)
        XCTAssertEqual(CrewNote(plaintext: bytes), note)
        XCTAssertEqual(note.callsign, grey)
        XCTAssertEqual(note.ridingUntil, HarbourClock.seconds(now) + 3 * 3600)
        XCTAssertNil(CrewNote(HarbourSelf(), callsign: grey, now: now, in: F.london), "dark crew have no note")
        XCTAssertEqual(note.expiresAt, HarbourClock.seconds(F.local(2026, 12, 12, 6)), "the writer's 06:00")
    }

    func testANoteHoldsNoNameAndNothingTyped() throws {
        let bytes = try XCTUnwrap(CrewNote(anchoredWithLight(), callsign: Callsign(qualifier: 1, name: 2), now: now, in: F.london)?.plaintext())
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(bytes)) as? [String: Any])
        XCTAssertEqual(Set(json.keys), ["v", "s", "p", "n", "la", "lo", "e", "r", "c"])
        XCTAssertEqual(json["n"] as? String, F.lantern.name, "n is the pub's name, from the map")
        XCTAssertEqual(json["la"] as? Int, 5_597_610)
        XCTAssertEqual(json["lo"] as? Int, -317_020)
    }

    func testCrewReadTheStateAtTheirOwnTime() {
        var me = anchoredWithLight()
        me.setMovingOn(true, now: now, in: F.london)
        let note = CrewNote(me, callsign: nil, now: now, in: F.london)!
        XCTAssertEqual(note.reading(at: now, heardAt: now), .showing(way: .anchored, pub: note.pub, riding: true, movingOn: true))
        let later = now.addingTimeInterval(1800)
        XCTAssertEqual(note.reading(at: later, heardAt: later.addingTimeInterval(-100)),
                       .showing(way: .anchored, pub: note.pub, riding: true, movingOn: false))
        XCTAssertEqual(note.reading(at: now.addingTimeInterval(601), heardAt: now), .noWord, "no look for ten minutes")
        let six = F.local(2026, 12, 12, 6)
        XCTAssertEqual(note.reading(at: six, heardAt: six.addingTimeInterval(-60)), .dark, "never past the writer's 06:00")
        XCTAssertEqual(note.pub.coordinate.latitude, F.lantern.coordinate.latitude, accuracy: 1e-5)
        XCTAssertEqual(note.pub.coordinate.longitude, F.lantern.coordinate.longitude, accuracy: 1e-5)
        XCTAssertEqual(note.pub.place, F.lantern.place)
    }

    func testARenewalLeavesTheNoteUnchanged() {
        // So the phone needn't seal it again, and the server needn't rewrite it.
        var me = anchoredWithLight()
        let before = CrewNote(me, callsign: nil, now: now, in: F.london)
        let later = now.addingTimeInterval(3660)
        XCTAssertEqual(me.check(F.fix(20), now: later, in: F.london), .renewed)
        XCTAssertEqual(CrewNote(me, callsign: nil, now: later, in: F.london), before)
        me.setMovingOn(true, now: later, in: F.london)
        XCTAssertNotEqual(CrewNote(me, callsign: nil, now: later, in: F.london), before, "Moving on is news")
    }

    func testLongNamesStillFit() throws {
        let cases: [(String, String)] = [
            (String(repeating: "Q", count: 200), String(repeating: "Q", count: 60)),
            (String(repeating: "酒", count: 80), String(repeating: "酒", count: 60)),
            (String(repeating: "\"", count: 80), ""), (String(repeating: "🍺", count: 80), ""), (String(repeating: "\u{1}", count: 80), ""),
        ]
        for (name, cleaned) in cases {
            let pub = HarbourPub(place: String(repeating: "A", count: 64), name: name, coordinate: Coordinate(latitude: -85.05, longitude: -179.99))
            var me = HarbourSelf()
            me.dropAnchor(at: pub, fix: HarbourFix(coordinate: pub.coordinate, accuracy: 5, fresh: true), now: now, in: F.london)
            me.raiseRidingLight(now: now, in: F.london)
            me.setMovingOn(true, now: now, in: F.london)
            let note = CrewNote(me, callsign: Callsign(qualifier: 63, name: 63), now: now, in: F.london)!
            XCTAssertEqual(note.pubName, cleaned)
            let bytes = try XCTUnwrap(note.plaintext(), name)
            XCTAssertEqual(bytes.count, 256)
            let back = try XCTUnwrap(CrewNote(plaintext: bytes))
            XCTAssertTrue(cleaned.hasPrefix(back.pubName))
            XCTAssertEqual(back.pubName.isEmpty, cleaned.isEmpty, name)
        }
        var bad = CrewNote(anchoredWithLight(), callsign: nil, now: now, in: F.london)!
        bad.place = "not a place id"
        XCTAssertNil(bad.plaintext())
    }

    func testANoteCarriesNoFreeText() {
        // A changed app can write anything into a box; the reader takes only
        // what this build would write.
        func note(_ fields: String) -> CrewNote? {
            CrewNote(plaintext: Array(("{" + fields + #","v":1,"s":"anchored","e":1765491600}"#).utf8))
        }
        let ok = #""p":"Iabc","n":"The Ferry Inn","la":5597610,"lo":-317020"#
        XCTAssertNotNil(note(ok))
        XCTAssertNil(note(#""p":"not a place id!","n":"The Ferry Inn","la":5597610,"lo":-317020"#))
        XCTAssertNil(note(#""p":"Iabc","n":"Text me on 07700 900123, back door","la":5597610,"lo":-317020"#), "a phone number")
        XCTAssertNil(note(#""p":"Iabc","n":"see https://example.com/x","la":5597610,"lo":-317020"#), "a link")
        XCTAssertNil(note(#""p":"Iabc","n":"a@b.c","la":5597610,"lo":-317020"#), "an address")
        XCTAssertNil(note(#""p":"Iabc","n":"The Ferry Inn","la":9100000,"lo":-317020"#), "off the map")
        XCTAssertNil(note(#""p":"Iabc","n":"The Ferry Inn","la":5597610,"lo":-18000001"#), "off the map")
        XCTAssertNil(note(#""p":"Iabc","n":"\#(String(repeating: "a", count: 61))","la":5597610,"lo":-317020"#), "too long")
        // Real names pass: digits up to four, the punctuation pubs use, any script.
        for name in ["The 1780", "No. 10", "Bell & Anchor", "Ma's (Leith)", "Café Royal", "Tafarn y Rhos", "Bar Ciao!", "The Shore Bar, Leith"] {
            XCTAssertEqual(HarbourPubName.clean(name), name, name)
            XCTAssertTrue(HarbourPubName.isClean(name), name)
        }
        XCTAssertEqual(HarbourPubName.clean("  The   Ship  🍺 "), "The Ship")
        XCTAssertEqual(HarbourPubName.clean("Call 0131 555 1027"), "Call 0131")
        XCTAssertEqual(HarbourPubName.clean("a\u{301}\u{302}\u{303}\u{304}\u{305}\u{306}"), "a\u{301}\u{302}\u{303}\u{304}")
    }

    func testCrewSteerForThePlaceTheIDNames() {
        let note = CrewNote(anchoredWithLight(), callsign: nil, now: now, in: F.london)!
        XCTAssertEqual(note.pub(lookedUp: nil), note.pub, "until the lookup answers")
        let found = HarbourPub(place: note.place, name: "The Ship's Lantern, Leith", coordinate: Coordinate(latitude: 55.9762, longitude: -3.1703))
        XCTAssertEqual(note.pub(lookedUp: found), found)
        XCTAssertEqual(note.pub(lookedUp: F.customs), note.pub, "another place's lookup is no use")
    }

    func testNotesFromNewerListsOrVersions() {
        let unknownCallsign = #"{"v":1,"s":"anchored","p":"Iabc","n":"The Ferry Inn","la":5597610,"lo":-317020,"e":1765491600,"c":[9,1,1]}"#
        let note = CrewNote(plaintext: Array(unknownCallsign.utf8))
        XCTAssertNotNil(note)
        XCTAssertNil(note?.callsign)
        let v2 = #"{"v":2,"s":"anchored","p":"Iabc","n":"The Ferry Inn","la":5597610,"lo":-317020,"e":1765491600}"#
        XCTAssertNil(CrewNote(plaintext: Array(v2.utf8)))
        XCTAssertNil(CrewNote(plaintext: Array("garbage".utf8)))
    }

    func testAboardBoxes() throws {
        let ask = AboardNote(name: "Rona")
        let bytes = try XCTUnwrap(ask.plaintext())
        XCTAssertEqual(bytes.count, 128)
        XCTAssertEqual(AboardNote(plaintext: bytes), ask)
        let reply = AboardNote(name: "Islay Mac", answer: .bringAboard)
        XCTAssertEqual(AboardNote(plaintext: reply.plaintext()!), reply)
        XCTAssertEqual(AboardNote(plaintext: AboardNote(answer: .notThem).plaintext()!)?.answer, .notThem)
        XCTAssertNil(AboardNote(plaintext: Array(#"{"v":1,"n":"call 07700 900123"}"#.utf8)), "names are checked on arrival too")
        // The longest name allowed still fits its box.
        let widest = String(repeating: "\u{10437}", count: 20) // Deseret letters, 4 bytes each
        XCTAssertEqual(widest.utf8.count, 80)
        XCTAssertNotNil(HarbourName.clean(widest))
        XCTAssertNotNil(AboardNote(name: widest, answer: .bringAboard).plaintext())
    }
}

final class HarbourNameTests: XCTestCase {
    func testNames() {
        XCTAssertEqual(HarbourName.clean("Rona"), "Rona")
        XCTAssertEqual(HarbourName.clean("  Rona   Mac  "), "Rona Mac")
        for ok in ["Ailsa-Jane", "O'Neil", "O\u{2019}Neil", "Zoë", "St. Kilda", "李雷", "Seán", "Ma\u{0301}iri"] {
            XCTAssertEqual(HarbourName.clean(ok), ok, ok)
        }
        XCTAssertEqual(HarbourName.clean(String(repeating: "a", count: 20))?.count, 20)
        for bad in ["", "   ", String(repeating: "a", count: 21), "R2D2", "a@b", "http://x", "...", "--", "🍺", "Rona!", "#tag", "a_b"] {
            XCTAssertNil(HarbourName.clean(bad), bad)
        }
    }

    func testNamesAreCappedInBytesAndMarks() {
        // One character, sixty accents: a tower in a friend's list, and too
        // big for the box it travels in.
        XCTAssertNil(HarbourName.clean("a" + String(repeating: "\u{301}", count: 60)))
        XCTAssertNil(HarbourName.clean("Ro" + String(repeating: "\u{301}", count: 5) + "na"), "five marks on a letter")
        XCTAssertEqual(HarbourName.clean("Vie\u{302}\u{323}t"), "Vie\u{302}\u{323}t", "two marks, as Vietnamese writes")
        let heavy = String(repeating: "e\u{301}\u{302}\u{303}", count: 15) // 15 characters, 105 bytes
        XCTAssertEqual(heavy.count, 15)
        XCTAssertNil(HarbourName.clean(heavy), "over 90 bytes")
        for name in ["Rona", "Seán", "李雷", "Ma\u{0301}iri"] {
            XCTAssertNotNil(AboardNote(name: HarbourName.clean(name), answer: .bringAboard).plaintext(), name)
        }
    }
}
