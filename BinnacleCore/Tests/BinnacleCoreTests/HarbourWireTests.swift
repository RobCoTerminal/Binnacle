import Foundation
import XCTest
@testable import BinnacleCore

/// The wire both sides build to. `server/tests/fixtures/wire.json` holds the
/// bodies the phone sends and the answers it reads; the server's
/// `tests/wire.test.js` sends the same bodies to the Worker and checks its
/// error codes against the same list. A change to either side that the
/// other doesn't make fails one of the two suites.
final class HarbourWireTests: XCTestCase {
    typealias API = HarbourAPI
    typealias F = HarbourFixtures

    /// The fixture's evening: 19:00 in London, 11 December 2026.
    let now = HarbourFixtures.local(2026, 12, 11, 19)
    let tag = "Q2xhc3NpZmllZGJ5dGVzMQ"
    let installId = Base64URL.encode((0..<32).map { UInt8($0) })

    struct Wire: Decodable {
        var now: Int
        var errorCodes: [String]
        var errors: [HarbourJSONValue]
        var requests: [String: HarbourJSONValue]
        var responses: [String: HarbourJSONValue]
    }

    func fixture() throws -> (wire: Wire, data: Data) {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("server/tests/fixtures/wire.json")
        guard let data = try? Data(contentsOf: url) else {
            XCTFail("server/tests/fixtures/wire.json is missing: the phone and the server have nothing to agree on")
            throw CocoaError(.fileNoSuchFile)
        }
        return (try JSONDecoder().decode(Wire.self, from: data), data)
    }

    func json<T: Encodable>(_ value: T) throws -> HarbourJSONValue {
        try JSONDecoder().decode(HarbourJSONValue.self, from: JSONEncoder().encode(value))
    }

    func value(_ v: HarbourJSONValue) throws -> Data {
        // Back to bytes, to decode as one of the core's types.
        func plain(_ v: HarbourJSONValue) -> Any {
            switch v {
            case .null: return NSNull()
            case .bool(let b): return b
            case .int(let i): return i
            case .double(let d): return d
            case .string(let s): return s
            case .array(let a): return a.map(plain)
            case .object(let o): return o.mapValues(plain)
            }
        }
        return try JSONSerialization.data(withJSONObject: plain(v))
    }

    func testTheFixtureIsForThisEvening() throws {
        XCTAssertEqual(try fixture().wire.now, HarbourClock.seconds(now))
    }

    func testThePhonesBodiesAreTheOnesTheServerTakes() throws {
        let wire = try fixture().wire
        let note = API.NoteBox(tag: tag, box: "Ym94")

        var me = HarbourSelf(seenBy: .crewAndHarbour)
        me.dropAnchor(at: F.lantern, fix: F.fix(5), now: now, in: F.london)
        me.raiseRidingLight(now: now, in: F.london)
        guard case .put(let mooring) = me.write(now: now, notes: [note], dropTags: []) else { return XCTFail() }
        XCTAssertEqual(try json(mooring), wire.requests["mooring"])

        var friend = HarbourSelf(seenBy: .crew)
        friend.setUnderWay(to: F.lantern, now: now, in: F.london)
        guard case .put(let crewOnly) = friend.write(now: now, notes: [], dropTags: []) else { return XCTFail() }
        XCTAssertEqual(try json(crewOnly), wire.requests["mooringCrewOnly"])

        let slot = Base64URL.encode((0..<16).map { UInt8($0) })
        XCTAssertEqual(try json(API.LookRequest(squares: [HarbourSquare(pub: F.lantern)], tags: [tag], slots: [slot])),
                       wire.requests["look"])

        let flags = String(repeating: "\u{1F3F4}\u{E0067}\u{E0062}\u{E0073}\u{E0063}\u{E0074}\u{E007F}", count: 300)
        XCTAssertEqual(try json(API.ReportRequest(category: .other, text: flags, replyTo: "someone@example.com")),
                       wire.requests["report"])

        XCTAssertEqual(try json(API.HailOpenRequest(link: false)), wire.requests["hailOpen"])
        XCTAssertEqual(try json(API.HailAsk(pub: Base64URL.encode([UInt8](repeating: 7, count: 32)), box: "Ym94")),
                       wire.requests["hailAsk"])
        XCTAssertEqual(try json(API.HailBox(box: "Ym94")), wire.requests["hailBox"])

        let time = API.signedTime(now: now)
        XCTAssertEqual(try json(API.TokenRequest(installId: installId, time: time, proof: .signature("c2ln"))),
                       wire.requests["token"])
        XCTAssertEqual(try json(API.LeaveRequest(installId: installId, time: time, proof: .signature("c2ln"))),
                       wire.requests["leave"])
    }

    func testThePhoneKnowsEveryErrorTheServerSends() throws {
        let wire = try fixture().wire
        XCTAssertEqual(Set(API.ErrorCode.allCases.map(\.rawValue)), Set(wire.errorCodes))
        for example in wire.errors {
            let body = try JSONDecoder().decode(API.ErrorBody.self, from: value(example))
            XCTAssertNotNil(body.code, "\(body.error) isn't one the phone knows")
        }
        let stale = try XCTUnwrap(wire.errors.first { (try? JSONDecoder().decode(API.ErrorBody.self, from: value($0)))?.code == .proofInvalid })
        XCTAssertEqual(HarbourReply.classify(status: 403, body: try value(stale), retryAfter: nil, now: now.addingTimeInterval(-90)),
                       .resign(serverOffset: 90), "signed again with the server's clock")
    }

    func testThePhoneReadsTheServersAnswers() throws {
        let wire = try fixture().wire
        let at = wire.now
        func read(_ key: String) throws -> API.MooringResponse {
            let body = try value(try XCTUnwrap(wire.responses[key]))
            let (reply, decoded) = HarbourReply.read(API.MooringResponse.self, status: 200, body: body, retryAfter: nil, now: now)
            XCTAssertEqual(reply, .ok)
            return try XCTUnwrap(decoded)
        }
        XCTAssertEqual(try read("mooring"), API.MooringResponse(expiresAt: at + 7200, ridingUntil: at + 3 * 3600))
        XCTAssertEqual(try read("mooringCrewOnly"), API.MooringResponse(expiresAt: at + 45 * 60))
        XCTAssertEqual(try read("taken"), API.MooringResponse(expiresAt: at + 7200, taken: [tag]))

        // The answer to the fixture's own write keeps the light as the phone raised it.
        var me = HarbourSelf(seenBy: .crewAndHarbour)
        me.dropAnchor(at: F.lantern, fix: F.fix(5), now: now, in: F.london)
        me.raiseRidingLight(now: now, in: F.london)
        guard case .put(let sent) = me.write(now: now, notes: [], dropTags: []) else { return XCTFail() }
        XCTAssertFalse(me.apply(try read("mooring"), to: sent, now: now))
    }
}
