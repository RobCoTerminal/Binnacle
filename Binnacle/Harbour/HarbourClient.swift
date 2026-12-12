import Foundation
import OSLog
import BinnacleCore

/// The phone's side of docs/harbour-api.md: one ephemeral URLSession, JSON
/// in and out, every answer read through `HarbourReply`. Made on the first
/// request after joining, never before.
///
/// Encoding, the request, decoding and reading the reply all run off the main
/// actor (`@concurrent`); callers pass and get back the core's `Sendable`
/// bodies. Tokens and bodies are never logged: the log gets an error code at
/// most. While `HarbourEndpoint` still has the placeholder address, nothing
/// is sent at all and every call answers `.noWord`.
final class HarbourClient: Sendable {
    /// A reply and, when it was 2xx and the body read as `T`, the value.
    struct Answer<T: Sendable>: Sendable {
        var reply: HarbourReply
        var value: T?
    }

    private let session: URLSession
    private let clientValue: String

    private static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Binnacle", category: "harbour")

    init() {
        // Defaults (Claude's): no cache, no cookies, short timeouts, two
        // connections. A session doesn't wait for connectivity unless asked
        // (`waitsForConnectivity` starts false), so a request with no signal
        // fails at once and the schedule retries; App Transport Security
        // already holds every connection to TLS 1.2 or later.
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        config.httpMaximumConnectionsPerHost = 2
        session = URLSession(configuration: config)
        let info = Bundle.main.infoDictionary
        clientValue = HarbourAPI.clientValue(version: info?["CFBundleShortVersionString"] as? String ?? "0",
                                             build: info?["CFBundleVersion"] as? String ?? "0")
    }

    // MARK: Calls

    @concurrent
    func install(_ body: HarbourAPI.InstallRequest) async -> Answer<HarbourAPI.InstallResponse> {
        await decode(send("POST", HarbourAPI.Path.install, body: body, token: nil))
    }

    @concurrent
    func token(_ body: HarbourAPI.TokenRequest) async -> Answer<HarbourAPI.TokenResponse> {
        await decode(send("POST", HarbourAPI.Path.token, body: body, token: nil))
    }

    @concurrent
    func look(_ body: HarbourAPI.LookRequest, token: String) async -> Answer<HarbourAPI.LookResponse> {
        await decode(send("POST", HarbourAPI.Path.look, body: body, token: token))
    }

    @concurrent
    func moor(_ body: HarbourAPI.MooringRequest, token: String) async -> Answer<HarbourAPI.MooringResponse> {
        await decode(send("PUT", HarbourAPI.Path.mooring, body: body, token: token))
    }

    /// `DELETE /v1/mooring`: go dark or weigh anchor. No body.
    @concurrent
    func dark(token: String) async -> HarbourReply {
        await send("DELETE", HarbourAPI.Path.mooring, body: Optional<HarbourAPI.HailBox>.none, token: token).reply
    }

    @concurrent
    func openHail(_ slot: String, link: Bool, token: String) async -> HarbourReply {
        await send("PUT", HarbourAPI.Path.hail(slot), body: HarbourAPI.HailOpenRequest(link: link), token: token).reply
    }

    @concurrent
    func ask(_ slot: String, _ body: HarbourAPI.HailAsk, token: String) async -> HarbourReply {
        await send("POST", HarbourAPI.Path.hailAsk(slot), body: body, token: token).reply
    }

    @concurrent
    func reply(_ slot: String, box: String, token: String) async -> HarbourReply {
        await send("POST", HarbourAPI.Path.hailReply(slot), body: HarbourAPI.HailBox(box: box), token: token).reply
    }

    @concurrent
    func confirm(_ slot: String, box: String, token: String) async -> HarbourReply {
        await send("POST", HarbourAPI.Path.hailConfirm(slot), body: HarbourAPI.HailBox(box: box), token: token).reply
    }

    @concurrent
    func poll(_ slot: String, token: String) async -> Answer<HarbourAPI.HailState> {
        await decode(send("GET", HarbourAPI.Path.hail(slot), body: Optional<HarbourAPI.HailBox>.none, token: token))
    }

    @concurrent
    func closeHail(_ slot: String, token: String) async -> HarbourReply {
        await send("DELETE", HarbourAPI.Path.hail(slot), body: Optional<HarbourAPI.HailBox>.none, token: token).reply
    }

    @concurrent
    func report(_ body: HarbourAPI.ReportRequest, token: String) async -> HarbourReply {
        await send("POST", HarbourAPI.Path.report, body: body, token: token).reply
    }

    /// `POST /v1/leave`, with the token if the phone still has one.
    @concurrent
    func leave(_ body: HarbourAPI.LeaveRequest, token: String?) async -> HarbourReply {
        await send("POST", HarbourAPI.Path.leave, body: body, token: token).reply
    }

    // MARK: The wire

    /// What came back: the reply as `HarbourReply.classify` reads it, and the
    /// body and time for decoding.
    private struct Raw: Sendable {
        var reply: HarbourReply
        var status: Int
        var body: Data
        var retryAfter: String?
        var at: Date
    }

    private func send<Body: Encodable & Sendable>(_ method: String, _ path: String, body: Body?, token: String?) async -> Raw {
        let now = Date()
        // No harbour to ask yet: nothing leaves the phone.
        guard HarbourEndpoint.isOpen else { return Raw(reply: .noWord, status: 0, body: Data(), retryAfter: nil, at: now) }
        var request = URLRequest(url: HarbourEndpoint.url(path))
        request.httpMethod = method
        request.setValue(clientValue, forHTTPHeaderField: HarbourAPI.clientHeader)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        if let body {
            guard let data = try? JSONEncoder().encode(body) else {
                return Raw(reply: .refused(.badRequest), status: 0, body: Data(), retryAfter: nil, at: now)
            }
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = data
        }
        do {
            let (data, response) = try await session.data(for: request)
            let http = response as? HTTPURLResponse
            let status = http?.statusCode ?? 0
            let retryAfter = http?.value(forHTTPHeaderField: "Retry-After")
            let at = Date()
            let reply = HarbourReply.classify(status: status, body: data, retryAfter: retryAfter, now: at)
            if case .refused(let code) = reply {
                Self.log.error("Harbour refused \(method, privacy: .public) \(path.hasPrefix("/v1/hail") ? "/v1/hail" : path, privacy: .public): \(code?.rawValue ?? "unknown", privacy: .public)")
            }
            return Raw(reply: reply, status: status, body: data, retryAfter: retryAfter, at: at)
        } catch {
            // Offline, a timeout, a captive portal that won't answer: no word.
            return Raw(reply: .noWord, status: 0, body: Data(), retryAfter: nil, at: Date())
        }
    }

    private func decode<T: Decodable & Sendable>(_ raw: Raw) -> Answer<T> {
        guard raw.reply == .ok else { return Answer(reply: raw.reply, value: nil) }
        let read = HarbourReply.read(T.self, status: raw.status, body: raw.body, retryAfter: raw.retryAfter, now: raw.at)
        return Answer(reply: read.reply, value: read.value)
    }
}
