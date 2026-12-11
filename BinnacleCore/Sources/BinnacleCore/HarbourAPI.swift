import Foundation

// The harbour API's request and response bodies (docs/harbour-api.md, version
// 1), shared by the app and the tests. Binary values are base64url strings;
// times are whole seconds since 1970. No body carries a coordinate, distance,
// bearing, route or time of arrival, and `HarbourAPITests` checks every one.
// The server refuses any field it doesn't expect, so these structs are the
// whole of what can be sent. Optional fields are left out when nil.

public enum HarbourAPI {
    public static let version = 1
    /// Every request carries `Binnacle-Client: <version> (<build>)`.
    public static let clientHeader = "Binnacle-Client"
    public static func clientValue(version: String, build: String) -> String { "\(version) (\(build))" }

    /// Paths under the base URL `https://harbour.<domain>`.
    public enum Path {
        public static let install = "/v1/install"
        public static let challenge = "/v1/challenge"
        public static let attest = "/v1/attest"
        public static let token = "/v1/token"
        public static let look = "/v1/look"
        public static let mooring = "/v1/mooring"
        public static let report = "/v1/report"
        public static let leave = "/v1/leave"
        public static func hail(_ slot: String) -> String { "/v1/hail/\(slot)" }
        public static func hailAsk(_ slot: String) -> String { "/v1/hail/\(slot)/ask" }
        public static func hailReply(_ slot: String) -> String { "/v1/hail/\(slot)/reply" }
        public static func hailConfirm(_ slot: String) -> String { "/v1/hail/\(slot)/confirm" }
        public static let aboard = "/aboard"
    }

    // MARK: Proving it's the app

    /// `POST /v1/install`: an install key's public key, 65 bytes X9.63.
    public struct InstallRequest: Codable, Hashable, Sendable {
        public var publicKey: String
        public init(publicKey: String) { self.publicKey = publicKey }
    }

    /// The answer to install and attest.
    public struct InstallResponse: Codable, Hashable, Sendable {
        public var installId: String
        public init(installId: String) { self.installId = installId }
    }

    /// `POST /v1/challenge`'s answer.
    public struct ChallengeResponse: Codable, Hashable, Sendable {
        public var challenge: String
        public var expiresAt: Int
        public init(challenge: String, expiresAt: Int) {
            self.challenge = challenge
            self.expiresAt = expiresAt
        }
    }

    /// `POST /v1/attest`.
    public struct AttestRequest: Codable, Hashable, Sendable {
        public var keyId: String
        public var attestation: String
        public var challenge: String
        public init(keyId: String, attestation: String, challenge: String) {
            self.keyId = keyId
            self.attestation = attestation
            self.challenge = challenge
        }
    }

    /// The proof on a token or leave request: an install key's signature, or
    /// an App Attest assertion.
    public enum Proof: Hashable, Sendable {
        case signature(String)
        case assertion(String)
    }

    /// `POST /v1/token`.
    public struct TokenRequest: Codable, Hashable, Sendable {
        public var installId: String
        public var time: Int
        public var signature: String?
        public var assertion: String?

        public init(installId: String, time: Int, proof: Proof) {
            self.installId = installId
            self.time = time
            switch proof {
            case .signature(let s): signature = s
            case .assertion(let a): assertion = a
            }
        }
    }

    /// A token and when it expires.
    public struct TokenResponse: Codable, Hashable, Sendable {
        public var token: String
        public var expiresAt: Int
        public init(token: String, expiresAt: Int) {
            self.token = token
            self.expiresAt = expiresAt
        }
    }

    /// What a token request's signature or assertion covers: `binnacle token
    /// v1`, a zero byte, the install ID, a zero byte and the time in decimal.
    /// For an assertion, its SHA-256 is the client data hash.
    public static func tokenMessage(installId: String, time: Int) -> [UInt8] {
        signedMessage("binnacle token v1", installId: installId, time: time)
    }

    /// What leaving's proof covers: the same shape under its own label, so a
    /// token request's proof can't be replayed to leave.
    public static func leaveMessage(installId: String, time: Int) -> [UInt8] {
        signedMessage("binnacle leave v1", installId: installId, time: time)
    }

    static func signedMessage(_ label: String, installId: String, time: Int) -> [UInt8] {
        var m = Array(label.utf8)
        m.append(0)
        m += installId.utf8
        m.append(0)
        m += String(time).utf8
        return m
    }

    /// The time to sign: the phone's clock, moved by the offset a refusal
    /// gave (`HarbourReply.resign`), so a phone whose clock is off still joins
    /// and can still leave.
    public static func signedTime(now: Date, serverOffset: Int = 0) -> Int {
        HarbourClock.seconds(now) + serverOffset
    }

    // MARK: Looking

    /// `POST /v1/look`: map squares without an answer from this step, this
    /// night's crew tags, and slots this phone opened by link. Never a place,
    /// pub, position or callsign.
    public struct LookRequest: Codable, Hashable, Sendable {
        public var squares: [String]
        public var tags: [String]
        public var slots: [String]

        public init(squares: [HarbourSquare], tags: [String], slots: [String]) {
            self.squares = squares.prefix(HarbourRules.maxSquaresPerLook).map(\.key)
            self.tags = Array(tags.prefix(HarbourRules.maxTagsPerLook))
            self.slots = Array(slots.prefix(HarbourRules.maxSlotsPerLook))
        }

        public var isEmpty: Bool { squares.isEmpty && tags.isEmpty && slots.isEmpty }
    }

    /// The answer to a look.
    public struct LookResponse: Codable, Hashable, Sendable {
        /// The start of the current 10-minute step, and of the next.
        public var step: Int
        public var nextStep: Int
        /// By square key, then by place: only places with something to report.
        public var squares: [String: [String: PlaceTally]]
        /// A sealed box for each tag with a live note. A tag with none is crew who are dark.
        public var notes: [String: String]
        /// What `GET /v1/hail/{slot}` would return, for each slot asked about.
        public var slots: [String: HailState]

        public init(step: Int, nextStep: Int, squares: [String: [String: PlaceTally]] = [:],
                    notes: [String: String] = [:], slots: [String: HailState] = [:]) {
            self.step = step
            self.nextStep = nextStep
            self.squares = squares
            self.notes = notes
            self.slots = slots
        }
    }

    // MARK: Showing yourself

    /// One crew member's sealed note on a write.
    public struct NoteBox: Codable, Hashable, Sendable {
        public var tag: String
        public var box: String
        public init(tag: String, box: String) {
            self.tag = tag
            self.box = box
        }
    }

    /// `PUT /v1/mooring`. Build it from your state with `HarbourSelf.write`,
    /// which keeps its rules: a place and square only when seen by the
    /// harbour, the riding light only at anchor, at most 24 notes and tags.
    public struct MooringRequest: Codable, Hashable, Sendable {
        public var state: HarbourWay
        /// Seen by the harbour.
        public var harbour: Bool
        public var place: String?
        public var square: String?
        /// When the riding light lowers itself, by the phone's clock: sent while
        /// it's up, at anchor only. The server caps it at 3 hours from the
        /// write, so a write held back can't stretch it.
        public var ridingUntil: Int?
        public var expiresAt: Int
        public var notes: [NoteBox]
        public var dropTags: [String]

        public init(state: HarbourWay, harbour: Bool, place: String?, square: HarbourSquare?, ridingUntil: Int?,
                    expiresAt: Int, notes: [NoteBox], dropTags: [String]) {
            self.state = state
            self.harbour = harbour
            self.place = harbour ? place : nil
            self.square = harbour ? square?.key : nil
            self.ridingUntil = state == .anchored ? ridingUntil : nil
            self.expiresAt = expiresAt
            self.notes = Array(notes.prefix(HarbourRules.maxNotesPerWrite))
            self.dropTags = Array(dropTags.prefix(HarbourRules.maxDropTagsPerWrite))
        }

        /// Whether this write renews `last` as the server will see it: the same
        /// state, Seen by, place and square, sent while the server's copy of
        /// `last` is still live (`acknowledgedUntil`, the `expiresAt` it
        /// answered) by the same token. Only then may it leave out crew notes
        /// that haven't changed: the server keeps them through a renewal, so a
        /// renewal writes one row. Any other write, and the first after a new
        /// token, sends every crew member's note.
        public func renews(_ last: MooringRequest, acknowledgedUntil: Date, now: Date) -> Bool {
            state == last.state && harbour == last.harbour && place == last.place && square == last.square
                && now < acknowledgedUntil
        }
    }

    /// The answer to a mooring write: the server's expiry, capped; when its
    /// riding light lowers; and any crew tags it skipped because another
    /// handle holds them (a crew member who claimed your tag for them first:
    /// only they miss your note).
    public struct MooringResponse: Codable, Hashable, Sendable {
        public var expiresAt: Int
        public var ridingUntil: Int?
        public var taken: [String]?
        public init(expiresAt: Int, ridingUntil: Int? = nil, taken: [String]? = nil) {
            self.expiresAt = expiresAt
            self.ridingUntil = ridingUntil
            self.taken = taken
        }
    }

    // `DELETE /v1/mooring` takes no body: the server deletes the handle's
    // notes from its own list, so going dark can't be refused for one.

    // MARK: Bringing aboard

    /// `PUT /v1/hail/{slot}`: 300 seconds for a code, 900 for a link.
    public struct HailOpenRequest: Codable, Hashable, Sendable {
        public var ttl: Int
        public init(link: Bool) { ttl = BringAboard.ttl(link: link) }
    }

    /// `POST /v1/hail/{slot}/ask`: B's public key and B's offered name, sealed.
    public struct HailAsk: Codable, Hashable, Sendable {
        public var pub: String
        public var box: String
        public init(pub: String, box: String) {
            self.pub = pub
            self.box = box
        }
    }

    /// `POST /v1/hail/{slot}/reply` and `/confirm`: one sealed box.
    public struct HailBox: Codable, Hashable, Sendable {
        public var box: String
        public init(box: String) { self.box = box }
    }

    /// A slot as `GET /v1/hail/{slot}` returns it, with only the parts that exist.
    public struct HailState: Codable, Hashable, Sendable {
        public var ask: HailAsk?
        public var reply: String?
        public var confirm: String?
        public var expiresAt: Int
        public init(ask: HailAsk? = nil, reply: String? = nil, confirm: String? = nil, expiresAt: Int) {
            self.ask = ask
            self.reply = reply
            self.confirm = confirm
            self.expiresAt = expiresAt
        }
    }

    // MARK: Reports and leaving

    public enum ReportCategory: String, Codable, CaseIterable, Sendable {
        /// Someone in my crew.
        case crew
        /// Someone I think is under 18.
        case under18
        /// A safety worry.
        case safety
        /// Something else.
        case other
    }

    /// `POST /v1/report`. Text is cut to 2,000 Unicode code points and a reply
    /// address to 254, as the server counts them, at a character's end so no
    /// emoji is split; an empty reply address is left out.
    public struct ReportRequest: Codable, Hashable, Sendable {
        public var category: ReportCategory
        public var text: String
        public var replyTo: String?

        public init(category: ReportCategory, text: String, replyTo: String?) {
            self.category = category
            self.text = Self.cut(text, to: HarbourRules.reportTextLimit)
            let reply = replyTo?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            self.replyTo = reply.isEmpty ? nil : Self.cut(reply, to: HarbourRules.replyToLimit)
        }

        /// The longest run of whole characters from the start with at most
        /// `limit` code points.
        static func cut(_ s: String, to limit: Int) -> String {
            guard s.unicodeScalars.count > limit else { return s }
            var used = 0
            var end = s.startIndex
            for i in s.indices {
                let n = s[i].unicodeScalars.count
                if used + n > limit { break }
                used += n
                end = s.index(after: i)
            }
            return String(s[..<end])
        }
    }

    public struct ReportResponse: Codable, Hashable, Sendable {
        public var received: Bool
        public init(received: Bool) { self.received = received }
    }

    /// `POST /v1/leave`: deletes everything on the server. With the token and
    /// the same kind of proof as a token request, over `leaveMessage`. The
    /// server finds the handle's notes itself.
    public struct LeaveRequest: Codable, Hashable, Sendable {
        public var installId: String
        public var time: Int
        public var signature: String?
        public var assertion: String?

        public init(installId: String, time: Int, proof: Proof) {
            self.installId = installId
            self.time = time
            switch proof {
            case .signature(let s): signature = s
            case .assertion(let a): assertion = a
            }
        }
    }

    // MARK: Errors

    /// The `error` codes the server sends: every one, checked against the
    /// server's source by both test suites (`server/tests/fixtures/wire.json`).
    public enum ErrorCode: String, Codable, CaseIterable, Sendable {
        case badRequest = "bad_request"
        case fieldNotAllowed = "field_not_allowed"
        case tokenMissing = "token_missing"
        case tokenExpired = "token_expired"
        case tokenInvalid = "token_invalid"
        case tokenReplaced = "token_replaced"
        case attestRequired = "attest_required"
        case installUnknown = "install_unknown"
        case proofInvalid = "proof_invalid"
        case notYours = "not_yours"
        case notFound = "not_found"
        case methodNotAllowed = "method_not_allowed"
        case slotUsed = "slot_used"
        case tooLarge = "too_large"
        case rule
        case upgrade
        case rateLimited = "rate_limited"
        case notConfigured = "not_configured"
        case serverError = "server_error"
        case harbourClosed = "harbour_closed"
    }

    /// An error body: `{"error": "<code>", "retryAfter": <seconds>}`, the
    /// field's name for `field_not_allowed`, and the server's clock for a
    /// signed time it wouldn't take (`proof_invalid`).
    public struct ErrorBody: Codable, Hashable, Sendable {
        public var error: String
        public var retryAfter: Int?
        public var field: String?
        public var serverTime: Int?
        public init(error: ErrorCode, retryAfter: Int? = nil, field: String? = nil, serverTime: Int? = nil) {
            self.error = error.rawValue
            self.retryAfter = retryAfter
            self.field = field
            self.serverTime = serverTime
        }
        public var code: ErrorCode? { ErrorCode(rawValue: error) }
    }

    // MARK: Wire formats

    /// An Apple Place ID as the API takes it: 1–64 characters of `A–Z a–z 0–9 . _ -`.
    public static func isPlaceID(_ s: String) -> Bool {
        let u = s.utf8
        guard (1...64).contains(u.count) else { return false }
        return u.allSatisfy { b in
            (b >= 0x30 && b <= 0x39) || (b >= 0x41 && b <= 0x5A) || (b >= 0x61 && b <= 0x7A) || b == 0x2E || b == 0x5F || b == 0x2D
        }
    }

    /// A tag or a slot: 16 bytes, base64url.
    public static func isTag(_ s: String) -> Bool { Base64URL.decode(s)?.count == HarbourCrypto.tagLength }
    public static func isSlot(_ s: String) -> Bool { Base64URL.decode(s)?.count == HarbourCrypto.slotLength }
}

// MARK: - Your state as a write

/// The next write for your state: a mooring, or going dark (`DELETE`, no body).
public enum HarbourWrite: Hashable, Sendable {
    case put(HarbourAPI.MooringRequest)
    case dark
}

extension HarbourSelf {
    /// What to send for your state at `now`: the state, Seen by, the expiry,
    /// the riding light's time, a sealed note per crew member and the tags
    /// to drop, plus the pub's place and square only when seen by the
    /// harbour. Nothing about where the phone is. On a renewal
    /// (`MooringRequest.renews`) notes that haven't changed can be left out.
    public func write(now: Date, notes: [HarbourAPI.NoteBox], dropTags: [String]) -> HarbourWrite {
        let s = settled(at: now)
        guard let m = s.mooring else { return .dark }
        let harbour = seenBy == .crewAndHarbour
        return .put(HarbourAPI.MooringRequest(
            state: m.way, harbour: harbour, place: m.pub.place, square: m.pub.square,
            ridingUntil: s.ridingLight(at: now).map(HarbourClock.seconds), expiresAt: HarbourClock.seconds(m.expiresAt),
            notes: notes, dropTags: dropTags))
    }

    /// Takes the server's answer to `sent`: its riding light is the one that
    /// counts. If the light is still as it was sent, it lowers when the server
    /// says (sooner, never later), or now if the server has it down: a write
    /// that arrived after the light's time, say. Returns whether it changed.
    @discardableResult
    public mutating func apply(_ reply: HarbourAPI.MooringResponse, to sent: HarbourAPI.MooringRequest, now: Date) -> Bool {
        guard var m = mooring, m.way == .anchored, sent.state == .anchored,
              let mine = m.ridingUntil, HarbourClock.seconds(mine) == sent.ridingUntil else { return false }
        guard let theirs = reply.ridingUntil.map(HarbourClock.date) else {
            m.ridingUntil = nil
            mooring = m
            return true
        }
        guard theirs < mine else { return false }
        m.ridingUntil = theirs
        mooring = m
        return true
    }
}

// MARK: - Reading a reply

/// What the phone does with an answer from the harbour.
public enum HarbourReply: Hashable, Sendable {
    /// Done.
    case ok
    /// 401: get a new token once, then retry once.
    case renewToken
    /// 403 `install_unknown`: register again.
    case register
    /// 403 `proof_invalid` on a token or leave request: sign once more, moving
    /// the signed time by `serverOffset` seconds (the server's clock less the
    /// phone's) when the server sent its clock. A second refusal is final.
    case resign(serverOffset: Int?)
    /// 404: a slot that's unknown or lapsed ("This code has run out.").
    case lapsed
    /// 409: the slot was already asked or opened.
    case used
    /// 400, 413, 422 and other 403s: a bug or a refusal. Don't retry; "No word from the harbour".
    case refused(HarbourAPI.ErrorCode?)
    /// 426: "Update Binnacle to use the harbour."
    case upgrade
    /// 429: wait this long (before jitter).
    case wait(seconds: Int)
    /// 503 `harbour_closed`, or Cloudflare's daily-limit page: nothing until
    /// then (`HarbourSchedule.retry` spreads the phones' return).
    case closed(until: Date)
    /// Anything else, or an answer that isn't the harbour's (a captive portal,
    /// Cloudflare's pages): "No word from the harbour", and retry with backoff.
    case noWord

    /// Reads a status, its body and a `Retry-After` header.
    public static func classify(status: Int, body: Data, retryAfter header: String?, now: Date) -> HarbourReply {
        let error = try? JSONDecoder().decode(HarbourAPI.ErrorBody.self, from: body)
        let wait = error?.retryAfter ?? header.flatMap { Int($0.trimmingCharacters(in: .whitespaces)) }
        switch status {
        case 200...299:
            return .ok
        case 401 where error != nil:
            return .renewToken
        case 403 where error?.code == .installUnknown:
            return .register
        case 403 where error?.code == .proofInvalid:
            return .resign(serverOffset: error?.serverTime.map { $0 - HarbourClock.seconds(now) })
        case 404 where error != nil:
            return .lapsed
        case 409 where error != nil:
            return .used
        case 400, 403, 413, 422:
            guard let error else { return .noWord }
            return .refused(error.code)
        case 426 where error != nil:
            return .upgrade
        case 429 where error != nil:
            return .wait(seconds: max(1, wait ?? 30))
        case 503 where error?.code == .harbourClosed:
            if let wait { return .closed(until: now.addingTimeInterval(TimeInterval(max(1, wait)))) }
            return .closed(until: HarbourClock.nextUTCMidnight(after: now))
        default:
            // Cloudflare's own page when the Worker's daily requests are spent.
            // Only the harbour's own word holds the phone off until midnight;
            // a page is trusted for an hour at most.
            if error == nil, isDailyLimitPage(body) {
                return .closed(until: min(HarbourClock.nextUTCMidnight(after: now), now.addingTimeInterval(dailyLimitPause)))
            }
            return .noWord
        }
    }

    /// The longest a Cloudflare limit page holds the phone off.
    public static let dailyLimitPause: TimeInterval = 3600

    /// Reads an answer expected to carry `T`: a 2xx whose body isn't a `T`
    /// (a captive portal's page, say) is no word from the harbour.
    public static func read<T: Decodable>(_ type: T.Type, status: Int, body: Data, retryAfter header: String?,
                                          now: Date) -> (reply: HarbourReply, value: T?) {
        let reply = classify(status: status, body: body, retryAfter: header, now: now)
        guard reply == .ok else { return (reply, nil) }
        guard let value = try? JSONDecoder().decode(type, from: body) else { return (.noWord, nil) }
        return (.ok, value)
    }

    /// Cloudflare's Error 1027 answer: the free plan's daily requests are used
    /// up. Its plain-text form reads "error code: 1027"; its page names both
    /// "Error 1027" and Cloudflare. A captive portal that merely mentions 1027
    /// (in a phone number, say) isn't it.
    static func isDailyLimitPage(_ body: Data) -> Bool {
        guard let text = String(data: body.prefix(64 * 1024), encoding: .utf8)?.lowercased() else { return false }
        if text.contains("error code: 1027") { return true }
        return text.contains("error 1027") && text.contains("cloudflare")
    }
}

// MARK: - Base64url

/// Base64url without padding, as the API carries binary values.
public enum Base64URL {
    public static func encode(_ bytes: [UInt8]) -> String {
        var s = Data(bytes).base64EncodedString()
        while s.last == "=" { s.removeLast() }
        return String(s.map { $0 == "+" ? "-" : $0 == "/" ? "_" : $0 })
    }

    /// Nil for anything that isn't base64url without padding.
    public static func decode(_ s: String) -> [UInt8]? {
        guard s.utf8.count % 4 != 1 else { return nil }
        var b = ""
        b.reserveCapacity(s.utf8.count + 3)
        for c in s.unicodeScalars {
            switch c {
            case "A"..."Z", "a"..."z", "0"..."9": b.unicodeScalars.append(c)
            case "-": b.append("+")
            case "_": b.append("/")
            default: return nil
            }
        }
        while b.utf8.count % 4 != 0 { b.append("=") }
        guard let data = Data(base64Encoded: b) else { return nil }
        let bytes = [UInt8](data)
        // Only the canonical encoding: unused trailing bits must be zero.
        return encode(bytes) == s ? bytes : nil
    }
}
