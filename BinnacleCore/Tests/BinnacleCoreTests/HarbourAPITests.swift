import XCTest
@testable import BinnacleCore

/// JSON as it is on the wire, to look at keys and numbers without Foundation's
/// number bridging.
indirect enum HarbourJSONValue: Decodable, Equatable {
    case null, bool(Bool), int(Int64), double(Double), string(String), array([HarbourJSONValue]), object([String: HarbourJSONValue])

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let i = try? c.decode(Int64.self) { self = .int(i) }
        else if let d = try? c.decode(Double.self) { self = .double(d) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let a = try? c.decode([HarbourJSONValue].self) { self = .array(a) }
        else { self = .object(try c.decode([String: HarbourJSONValue].self)) }
    }

    var keys: Set<String>? {
        if case .object(let o) = self { return Set(o.keys) }
        return nil
    }
}

final class HarbourAPITests: XCTestCase {
    typealias API = HarbourAPI
    typealias F = HarbourFixtures
    let now = HarbourFixtures.local(2026, 12, 11, 21)
    let tag = "Q2xhc3NpZmllZGJ5dGVzMQ"

    func json<T: Encodable>(_ value: T) throws -> HarbourJSONValue {
        try JSONDecoder().decode(HarbourJSONValue.self, from: JSONEncoder().encode(value))
    }

    func keys<T: Encodable>(_ value: T) throws -> Set<String> { try XCTUnwrap(try json(value).keys) }

    // MARK: Bodies are exactly the documented fields

    func testRequestBodiesCarryOnlyTheirFields() throws {
        XCTAssertEqual(try keys(API.InstallRequest(publicKey: "k")), ["publicKey"])
        XCTAssertEqual(try keys(API.AttestRequest(keyId: "k", attestation: "a", challenge: "c")), ["keyId", "attestation", "challenge"])
        XCTAssertEqual(try keys(API.TokenRequest(installId: "i", time: 1, proof: .signature("s"))), ["installId", "time", "signature"])
        XCTAssertEqual(try keys(API.TokenRequest(installId: "i", time: 1, proof: .assertion("a"))), ["installId", "time", "assertion"])
        XCTAssertEqual(try keys(API.LookRequest(squares: [], tags: [], slots: [])), ["squares", "tags", "slots"])
        XCTAssertEqual(try keys(API.HailOpenRequest(link: false)), ["ttl"])
        XCTAssertEqual(try keys(API.HailAsk(pub: "p", box: "b")), ["pub", "box"])
        XCTAssertEqual(try keys(API.HailBox(box: "b")), ["box"])
        XCTAssertEqual(try keys(API.ReportRequest(category: .safety, text: "t", replyTo: nil)), ["category", "text"])
        XCTAssertEqual(try keys(API.ReportRequest(category: .safety, text: "t", replyTo: "a@example.com")), ["category", "text", "replyTo"])
        XCTAssertEqual(try keys(API.LeaveRequest(installId: "i", time: 1, proof: .signature("s"))), ["installId", "time", "signature"])
    }

    func testAWriteSendsThePubOnlyWhenSeenByTheHarbour() throws {
        var me = HarbourSelf()
        me.dropAnchor(at: F.lantern, fix: F.fix(5), now: now, in: F.london)
        me.raiseRidingLight(now: now, in: F.london)
        let note = API.NoteBox(tag: tag, box: "Ym94")

        guard case .put(let crewOnly) = me.write(now: now, notes: [note], dropTags: []) else { return XCTFail() }
        XCTAssertEqual(try keys(crewOnly), ["state", "harbour", "ridingUntil", "expiresAt", "notes", "dropTags"])
        XCTAssertEqual(crewOnly.harbour, false)

        me.seenBy = .crewAndHarbour
        guard case .put(let seen) = me.write(now: now, notes: [note], dropTags: ["old"]) else { return XCTFail() }
        XCTAssertEqual(try keys(seen), ["state", "harbour", "place", "square", "ridingUntil", "expiresAt", "notes", "dropTags"])
        XCTAssertEqual(seen.place, F.lantern.place)
        XCTAssertEqual(seen.square, "2011.1275")
        XCTAssertEqual(seen.ridingUntil, HarbourClock.seconds(now) + 3 * 3600, "the time it lowers itself, by the phone's clock")
        XCTAssertEqual(seen.state, .anchored)
        XCTAssertEqual(seen.expiresAt, HarbourClock.seconds(now) + 2 * 3600)

        me.lowerRidingLight()
        guard case .put(let lowered) = me.write(now: now, notes: [], dropTags: []) else { return XCTFail() }
        XCTAssertEqual(try json(lowered).keys?.contains("ridingUntil"), false, "lowered: left out")

        me.setUnderWay(to: F.customs, now: now, in: F.london)
        guard case .put(let underWay) = me.write(now: now, notes: [], dropTags: []) else { return XCTFail() }
        XCTAssertNil(underWay.ridingUntil, "the riding light is sent only at anchor")
        XCTAssertEqual(try json(underWay).keys?.contains("ridingUntil"), false)

        me.goDark()
        XCTAssertEqual(me.write(now: now, notes: [], dropTags: []), .dark)
        var lapsed = HarbourSelf()
        lapsed.setUnderWay(to: F.lantern, now: now, in: F.london)
        XCTAssertEqual(lapsed.write(now: now.addingTimeInterval(3600), notes: [], dropTags: []), .dark)
    }

    func testTheServersRidingLightIsTheOneThatCounts() throws {
        var me = HarbourSelf()
        me.dropAnchor(at: F.lantern, fix: F.fix(5), now: now, in: F.london)
        me.raiseRidingLight(now: now, in: F.london)
        guard case .put(let sent) = me.write(now: now, notes: [], dropTags: []) else { return XCTFail() }
        let mine = try XCTUnwrap(sent.ridingUntil)

        // The same time back changes nothing; an earlier one is taken.
        XCTAssertFalse(me.apply(API.MooringResponse(expiresAt: sent.expiresAt, ridingUntil: mine), to: sent, now: now))
        XCTAssertTrue(me.apply(API.MooringResponse(expiresAt: sent.expiresAt, ridingUntil: mine - 300), to: sent, now: now))
        XCTAssertEqual(me.ridingLight(at: now), HarbourClock.date(mine - 300))
        // A later one never is.
        guard case .put(let again) = me.write(now: now, notes: [], dropTags: []) else { return XCTFail() }
        XCTAssertFalse(me.apply(API.MooringResponse(expiresAt: again.expiresAt, ridingUntil: mine + 600), to: again, now: now))
        XCTAssertEqual(me.ridingLight(at: now), HarbourClock.date(mine - 300))
        // Down on the server (the write landed after it lowered): down here too.
        XCTAssertTrue(me.apply(API.MooringResponse(expiresAt: again.expiresAt), to: again, now: now))
        XCTAssertNil(me.ridingLight(at: now))
        XCTAssertEqual(me.phase(at: now), .anchored(F.lantern), "the anchor stays")

        // An answer to an older write is ignored once the light has changed since.
        me.raiseRidingLight(now: now.addingTimeInterval(60), in: F.london)
        XCTAssertFalse(me.apply(API.MooringResponse(expiresAt: again.expiresAt), to: again, now: now.addingTimeInterval(61)))
        XCTAssertNotNil(me.ridingLight(at: now.addingTimeInterval(61)))
    }

    func testARenewalCanLeaveOutUnchangedNotes() {
        var me = HarbourSelf(seenBy: .crewAndHarbour)
        me.dropAnchor(at: F.lantern, fix: F.fix(5), now: now, in: F.london)
        guard case .put(let first) = me.write(now: now, notes: [], dropTags: []) else { return XCTFail() }
        let until = HarbourClock.date(first.expiresAt)
        let later = now.addingTimeInterval(3600 + 60)
        XCTAssertEqual(me.check(F.fix(20), now: later, in: F.london), .renewed)
        guard case .put(let renewal) = me.write(now: later, notes: [], dropTags: []) else { return XCTFail() }
        XCTAssertTrue(renewal.renews(first, acknowledgedUntil: until, now: later))
        XCTAssertFalse(renewal.renews(first, acknowledgedUntil: until, now: until), "the server's copy has lapsed: send every note")
        var crewOnly = me
        crewOnly.seenBy = .crew
        guard case .put(let hidden) = crewOnly.write(now: later, notes: [], dropTags: []) else { return XCTFail() }
        XCTAssertFalse(hidden.renews(first, acknowledgedUntil: until, now: later), "Seen by changed")
        me.setUnderWay(to: F.customs, now: later, in: F.london)
        guard case .put(let moved) = me.write(now: later, notes: [], dropTags: []) else { return XCTFail() }
        XCTAssertFalse(moved.renews(first, acknowledgedUntil: until, now: later))
    }

    func testSizesAreCapped() {
        let many = (0..<30).map { "t\($0)" }
        let w = API.MooringRequest(state: .anchored, harbour: false, place: "x", square: nil, ridingUntil: nil, expiresAt: 1,
                                   notes: many.map { API.NoteBox(tag: $0, box: "b") }, dropTags: many)
        XCTAssertEqual(w.notes.count, 24)
        XCTAssertEqual(w.dropTags.count, 24)
        XCTAssertNil(w.place)
        let look = API.LookRequest(squares: (0..<6).map { HarbourSquare(x: $0, y: 0)! }, tags: many, slots: many)
        XCTAssertEqual(look.squares.count, 4)
        XCTAssertEqual(look.tags.count, 24)
        XCTAssertEqual(look.slots.count, 2)
        let report = API.ReportRequest(category: .other, text: String(repeating: "a", count: 3000), replyTo: "   ")
        XCTAssertEqual(report.text.count, 2000)
        XCTAssertNil(report.replyTo)
    }

    func testReportsAreCutInCodePointsAsTheServerCountsThem() {
        // A Scotland flag is one character but seven code points: 300 of them
        // are 2,100, which the server would refuse.
        let flag = "\u{1F3F4}\u{E0067}\u{E0062}\u{E0073}\u{E0063}\u{E0074}\u{E007F}"
        XCTAssertEqual(flag.count, 1)
        let report = API.ReportRequest(category: .other, text: String(repeating: flag, count: 300), replyTo: String(repeating: "é", count: 300))
        XCTAssertLessThanOrEqual(report.text.unicodeScalars.count, 2000)
        XCTAssertEqual(report.text, String(repeating: flag, count: 285), "whole flags only")
        XCTAssertEqual(report.replyTo?.unicodeScalars.count, 254)
        let decomposed = String(repeating: "e\u{301}", count: 1500) // 3,000 code points, 1,500 characters
        XCTAssertEqual(API.ReportRequest(category: .other, text: decomposed, replyTo: nil).text.unicodeScalars.count, 2000)
    }

    // MARK: Responses decode as the docs show them

    func testTheDocumentedLookAnswerDecodes() throws {
        let wire = """
        {
          "step": 1765484400,
          "nextStep": 1765485000,
          "squares": {
            "2025.1268": {
              "I63802885C8189B2B": {"anchored": "few", "heading": "some", "riding": true},
              "I5F1E0A7C2B9D4411": {"anchored": "nothing", "heading": "several", "riding": false}
            },
            "2026.1268": {}
          },
          "notes": {"Q2xhc3NpZmllZA": "<box>"},
          "slots": {}
        }
        """
        let look = try JSONDecoder().decode(API.LookResponse.self, from: Data(wire.utf8))
        XCTAssertEqual(look.nextStep - look.step, 600)
        XCTAssertEqual(look.squares["2025.1268"]?["I63802885C8189B2B"], PlaceTally(anchored: .few, heading: .some, riding: true))
        XCTAssertEqual(look.squares["2026.1268"], [:])
        XCTAssertEqual(look.notes["Q2xhc3NpZmllZA"], "<box>")
        var tallies = HarbourTallies()
        tallies.record(look)
        XCTAssertEqual(tallies.reading(place: "I5F1E0A7C2B9D4411", in: HarbourSquare(key: "2025.1268")!,
                                       now: HarbourClock.date(look.step + 1)),
                       .tally(PlaceTally(anchored: .nothing, heading: .several, riding: false)))
        let withCount = wire.replacingOccurrences(of: "\"few\"", with: "4")
        XCTAssertThrowsError(try JSONDecoder().decode(API.LookResponse.self, from: Data(withCount.utf8)), "no integers about people")
    }

    func testOtherAnswersDecode() throws {
        let d = JSONDecoder()
        XCTAssertEqual(try d.decode(API.MooringResponse.self, from: Data(#"{"expiresAt": 1765491600, "ridingUntil": 1765495200}"#.utf8)).ridingUntil, 1_765_495_200)
        XCTAssertEqual(try d.decode(API.TokenResponse.self, from: Data(#"{"token": "v1.a.b", "expiresAt": 1765534800}"#.utf8)).token, "v1.a.b")
        XCTAssertEqual(try d.decode(API.ChallengeResponse.self, from: Data(#"{"challenge": "c", "expiresAt": 1765484700}"#.utf8)).expiresAt, 1_765_484_700)
        XCTAssertEqual(try d.decode(API.InstallResponse.self, from: Data(#"{"installId": "abc"}"#.utf8)).installId, "abc")
        XCTAssertEqual(try d.decode(API.ReportResponse.self, from: Data(#"{"received": true}"#.utf8)).received, true)
        let hail = try d.decode(API.HailState.self, from: Data(#"{"ask": {"pub": "p", "box": "b"}, "reply": "r", "expiresAt": 9}"#.utf8))
        XCTAssertEqual(hail.ask, API.HailAsk(pub: "p", box: "b"))
        XCTAssertNil(hail.confirm)
        let error = try d.decode(API.ErrorBody.self, from: Data(#"{"error": "field_not_allowed", "field": "latitude"}"#.utf8))
        XCTAssertEqual(error.code, .fieldNotAllowed)
        let clock = try d.decode(API.ErrorBody.self, from: Data(#"{"error": "proof_invalid", "serverTime": 1765479600}"#.utf8))
        XCTAssertEqual(clock.code, .proofInvalid)
        XCTAssertEqual(clock.serverTime, 1_765_479_600)
        let taken = try d.decode(API.MooringResponse.self, from: Data(#"{"expiresAt": 1, "taken": ["Q2xhc3NpZmllZGJ5dGVzMQ"]}"#.utf8))
        XCTAssertEqual(taken.taken, ["Q2xhc3NpZmllZGJ5dGVzMQ"])
        XCTAssertEqual(try d.decode(API.ErrorBody.self, from: Data(#"{"error": "new_code"}"#.utf8)).code, nil)
    }

    // MARK: Nothing about where anyone is

    /// One of every body the phone sends or reads, every optional filled.
    func everyPayload() -> [(String, Encodable)] {
        var me = HarbourSelf(seenBy: .crewAndHarbour)
        me.dropAnchor(at: F.lantern, fix: F.fix(5), now: now, in: F.london)
        me.raiseRidingLight(now: now, in: F.london)
        me.setMovingOn(true, now: now, in: F.london)
        guard case .put(let mooring) = me.write(now: now, notes: [API.NoteBox(tag: tag, box: "b")], dropTags: [tag]) else {
            fatalError()
        }
        let tally = PlaceTally(anchored: .several, heading: .several, riding: true)
        let hail = API.HailState(ask: API.HailAsk(pub: "p", box: "b"), reply: "r", confirm: "c", expiresAt: 1)
        let look = API.LookResponse(step: 1_765_484_400, nextStep: 1_765_485_000, squares: ["2011.1275": [F.lantern.place: tally]],
                                    notes: [tag: "box"], slots: ["s": hail])
        return [
            ("install", API.InstallRequest(publicKey: "k")), ("installed", API.InstallResponse(installId: "i")),
            ("challenge", API.ChallengeResponse(challenge: "c", expiresAt: 1)),
            ("attest", API.AttestRequest(keyId: "k", attestation: "a", challenge: "c")),
            ("token", API.TokenRequest(installId: "i", time: 1, proof: .signature("s"))),
            ("token a", API.TokenRequest(installId: "i", time: 1, proof: .assertion("a"))),
            ("tokened", API.TokenResponse(token: "t", expiresAt: 1)),
            ("look", API.LookRequest(squares: [F.lantern.square], tags: [tag], slots: ["s"])), ("looked", look),
            ("mooring", mooring), ("moored", API.MooringResponse(expiresAt: 1, ridingUntil: 2, taken: [tag])),
            ("open", API.HailOpenRequest(link: true)),
            ("ask", API.HailAsk(pub: "p", box: "b")), ("reply", API.HailBox(box: "b")), ("hail", hail),
            ("report", API.ReportRequest(category: .crew, text: "t", replyTo: "a@example.com")),
            ("reported", API.ReportResponse(received: true)),
            ("leave", API.LeaveRequest(installId: "i", time: 1, proof: .signature("s"))),
            ("error", API.ErrorBody(error: .rateLimited, retryAfter: 30, field: "x", serverTime: 1)),
        ]
    }

    func testNoPayloadCarriesACoordinateDistanceRouteOrArrival() throws {
        let banned = ["lat", "lon", "lng", "coord", "position", "location", "distance", "metre", "meter", "bearing", "course",
                      "speed", "accuracy", "altitude", "route", "eta", "arriv", "fix", "geo", "address"]
        // The only numbers on the wire are times, in whole seconds, and a slot's ttl.
        let numeric: Set<String> = ["time", "expiresAt", "step", "nextStep", "ridingUntil", "retryAfter", "ttl", "serverTime"]
        for (name, payload) in everyPayload() {
            func walk(_ v: HarbourJSONValue, key: String?) {
                switch v {
                case .object(let o):
                    for (k, child) in o {
                        let lower = k.lowercased()
                        for b in banned { XCTAssertFalse(lower.contains(b), "\(name) has \(k)") }
                        walk(child, key: k)
                    }
                case .array(let a): a.forEach { walk($0, key: key) }
                case .double: XCTFail("\(name).\(key ?? "?") is a fraction")
                case .int: XCTAssertTrue(key.map(numeric.contains) ?? false, "\(name).\(key ?? "?") is a number")
                case .string(let s):
                    // Map squares ("2011.1275") are the only strings that read as numbers.
                    let isSquare = (key == "square" || key == "squares") && HarbourSquare(key: s) != nil
                    XCTAssertTrue(Double(s) == nil || isSquare, "\(name).\(key ?? "?") hides a number in a string: \(s)")
                case .bool, .null: break
                }
            }
            walk(try json(HarbourAnyEncodable(payload)), key: nil)
        }
    }

    func testNoPayloadTypeHoldsAPositionOrADistance() {
        for (name, payload) in everyPayload() {
            func walk(_ value: Any, path: String) {
                XCTAssertFalse(value is Double || value is Float || value is Coordinate || value is Date
                               || value is HarbourPub || value is Bearing || value is RouteFigures || value is HarbourFix,
                               "\(path) is \(type(of: value))")
                for child in Mirror(reflecting: value).children { walk(child.value, path: path + "." + (child.label ?? "_")) }
            }
            walk(payload, path: name)
        }
    }

    // MARK: Signed messages, formats

    func testSignedMessages() {
        XCTAssertEqual(API.tokenMessage(installId: "abc", time: 1_765_484_400),
                       Array("binnacle token v1".utf8) + [0] + Array("abc".utf8) + [0] + Array("1765484400".utf8))
        XCTAssertNotEqual(API.leaveMessage(installId: "abc", time: 1), API.tokenMessage(installId: "abc", time: 1))
        XCTAssertEqual(API.clientValue(version: "1.0", build: "42"), "1.0 (42)")
        XCTAssertEqual(API.Path.hailConfirm("AAA"), "/v1/hail/AAA/confirm")
        XCTAssertEqual(API.signedTime(now: now), HarbourClock.seconds(now))
        XCTAssertEqual(API.signedTime(now: now, serverOffset: -420), HarbourClock.seconds(now) - 420)
    }

    func testPlaceIDsTagsAndSlots() {
        XCTAssertTrue(API.isPlaceID("I63802885C8189B2B"))
        XCTAssertTrue(API.isPlaceID("a.b_c-D"))
        XCTAssertTrue(API.isPlaceID(String(repeating: "A", count: 64)))
        for bad in ["", String(repeating: "A", count: 65), "a b", "é", "a/b", "a:b"] { XCTAssertFalse(API.isPlaceID(bad), bad) }
        XCTAssertTrue(API.isTag(Base64URL.encode([UInt8](repeating: 1, count: 16))))
        XCTAssertFalse(API.isTag(Base64URL.encode([UInt8](repeating: 1, count: 15))))
        XCTAssertFalse(API.isTag("Q2xhc3NpZmllZA=="))
    }

    func testBase64URL() {
        var rng = SeededRandom(seed: 2)
        for n in 0..<48 {
            let bytes = (0..<n).map { _ in UInt8.random(in: 0...255, using: &rng) }
            let s = Base64URL.encode(bytes)
            XCTAssertFalse(s.contains("=") || s.contains("+") || s.contains("/"))
            XCTAssertEqual(Base64URL.decode(s), bytes)
        }
        XCTAssertEqual(Base64URL.encode([0xFB, 0xFF]), "-_8")
        XCTAssertEqual(Base64URL.decode("AA"), [0])
        for bad in ["A", "AB", "AA==", "+/8", "A A", "AAAAA", "é"] { XCTAssertNil(Base64URL.decode(bad), bad) }
    }

    // MARK: Reading replies

    func reply(_ status: Int, _ body: String, header: String? = nil) -> HarbourReply {
        HarbourReply.classify(status: status, body: Data(body.utf8), retryAfter: header, now: now)
    }

    func testRepliesAreRead() {
        XCTAssertEqual(reply(200, "{}"), .ok)
        XCTAssertEqual(reply(204, ""), .ok)
        XCTAssertEqual(reply(401, #"{"error": "token_replaced"}"#), .renewToken)
        XCTAssertEqual(reply(403, #"{"error": "install_unknown"}"#), .register)
        // A clock 7 minutes fast: sign once more with the server's.
        let t = HarbourClock.seconds(now)
        XCTAssertEqual(reply(403, #"{"error": "proof_invalid", "serverTime": \#(t - 420)}"#), .resign(serverOffset: -420))
        XCTAssertEqual(reply(403, #"{"error": "proof_invalid"}"#), .resign(serverOffset: nil))
        XCTAssertEqual(reply(403, #"{"error": "not_yours"}"#), .refused(.notYours))
        XCTAssertEqual(reply(400, #"{"error": "field_not_allowed", "field": "lat"}"#), .refused(.fieldNotAllowed))
        XCTAssertEqual(reply(422, #"{"error": "rule"}"#), .refused(.rule))
        XCTAssertEqual(reply(404, #"{"error": "not_found"}"#), .lapsed)
        XCTAssertEqual(reply(409, #"{"error": "slot_used"}"#), .used)
        XCTAssertEqual(reply(426, #"{"error": "upgrade"}"#), .upgrade)
        XCTAssertEqual(reply(429, #"{"error": "rate_limited", "retryAfter": 12}"#, header: "12"), .wait(seconds: 12))
        XCTAssertEqual(reply(429, #"{"error": "rate_limited"}"#, header: "40"), .wait(seconds: 40))
        XCTAssertEqual(reply(503, #"{"error": "harbour_closed", "retryAfter": 600}"#), .closed(until: now.addingTimeInterval(600)))
        XCTAssertEqual(reply(503, #"{"error": "harbour_closed"}"#), .closed(until: HarbourClock.nextUTCMidnight(after: now)))
        for code in ["method_not_allowed", "not_configured", "server_error"] {
            XCTAssertNotNil(API.ErrorBody(error: API.ErrorCode(rawValue: code)!).code, code)
        }
        XCTAssertEqual(reply(405, #"{"error": "method_not_allowed"}"#), .noWord)
        XCTAssertEqual(reply(500, #"{"error": "not_configured"}"#), .noWord)
    }

    func testAnythingButTheHarboursJSONIsNoWord() {
        // Cloudflare's daily-limit answers hold the phone off for an hour at most.
        let hour = now.addingTimeInterval(3600)
        let page = "<html><title>Worker exceeded resource limits | example.com | Cloudflare</title><body><h1>Error 1027</h1></body></html>"
        for status in [429, 500, 503] {
            XCTAssertEqual(reply(status, page), .closed(until: hour), "Cloudflare's daily limit")
            XCTAssertEqual(reply(status, "error code: 1027"), .closed(until: hour), "its plain-text form")
        }
        let lateEvening = HarbourFixtures.local(2026, 12, 11, 23, 30)
        XCTAssertEqual(HarbourReply.classify(status: 503, body: Data("error code: 1027".utf8), retryAfter: nil, now: lateEvening),
                       .closed(until: HarbourClock.nextUTCMidnight(after: lateEvening)), "never past midnight UTC")
        // A pub's Wi-Fi page that mentions 1027 isn't Cloudflare's.
        for portal in ["<html>Sign in to the Wi-Fi. Help: 0131 555 1027</html>", "<html>Error 1027: accept the terms</html>"] {
            XCTAssertEqual(reply(511, portal), .noWord, portal)
            XCTAssertEqual(reply(302, portal), .noWord, portal)
        }
        XCTAssertEqual(reply(403, "<html>Sign in to the pub's Wi-Fi</html>"), .noWord)
        XCTAssertEqual(reply(401, "<html>portal</html>"), .noWord)
        XCTAssertEqual(reply(429, "rate limited"), .noWord, "the edge's own block page")
        XCTAssertEqual(reply(502, "{}"), .noWord)
        let portal = HarbourReply.read(API.TokenResponse.self, status: 200, body: Data("<html>Welcome</html>".utf8), retryAfter: nil, now: now)
        XCTAssertEqual(portal.reply, .noWord)
        XCTAssertNil(portal.value)
        let good = HarbourReply.read(API.TokenResponse.self, status: 200, body: Data(#"{"token":"t","expiresAt":5}"#.utf8), retryAfter: nil, now: now)
        XCTAssertEqual(good.reply, .ok)
        XCTAssertEqual(good.value?.expiresAt, 5)
    }
}

/// Wraps an existential so it can be encoded.
struct HarbourAnyEncodable: Encodable {
    let value: Encodable
    init(_ value: Encodable) { self.value = value }
    func encode(to encoder: Encoder) throws { try value.encode(to: encoder) }
}
