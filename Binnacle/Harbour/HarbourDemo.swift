import Foundation
import BinnacleCore

/// The demo harbour: an invented harbour round the demo's pubs at Leith, for
/// previews, CI screenshots and App Review (Guideline 2.3.1). It comes only
/// from `-harbour demo|riding` (with `-demo`) or Settings' labelled Demo
/// harbour switch, is marked DEMO wherever it shows, and never touches the
/// network, the Keychain or the defaults. The names are invented, like the pubs.
enum HarbourDemo {
    // MARK: Time

    /// The demo's clock: with `-demo`, the demo's sky (21:41 in London by
    /// default) plus the time since launch, so the riding light "lowers itself
    /// at 23:11" as in the mock-ups. With the Settings switch in a normal
    /// build, the phone's own clock.
    static func now() -> Date {
        LaunchOptions.isDemo ? Demo.skyDate(LaunchOptions.sky).addingTimeInterval(Demo.clock) : Date()
    }

    /// The demo's times read in London, where it's set; the switch's in the phone's own zone.
    static var zone: TimeZone {
        LaunchOptions.isDemo ? (TimeZone(identifier: "Europe/London") ?? .current) : .current
    }

    // MARK: Pubs and callsigns

    /// A demo pub as the harbour knows it (`Demo.pubs` carry fixed Place IDs).
    static func pub(_ id: String) -> HarbourPub? {
        Demo.pubs(now: Date()).first { $0.id == id }.flatMap(HarbourPub.init)
    }

    /// Your callsign in the demo: "Grey Fulmar".
    static let callsign = Callsign(qualifier: 0, name: 0)

    /// Ailsa's: "Steady Solan", so the shots never show two phones with the same one.
    static let ailsaCallsign: Callsign? = {
        guard let q = Callsign.qualifiers.firstIndex(of: "Steady"), let n = Callsign.names.firstIndex(of: "Solan") else { return nil }
        return Callsign(qualifier: q, name: n)
    }()

    /// Draws in the demo come from this, so the shots are the same every run.
    static func random() -> SeededRandom { SeededRandom(seed: 0xB1_77AC_1E) }

    // MARK: You

    /// `-harbour demo`: dark, seen by crew only. `-harbour riding`: at anchor
    /// at The Ship's Lantern since 90 minutes ago, seen by crew and harbour,
    /// the riding light raised then (so it lowers 90 minutes from now),
    /// renewed 10 minutes ago.
    static func me(riding: Bool, now: Date) -> HarbourSelf {
        guard riding, let lantern = pub("demo:lantern") else { return HarbourSelf() }
        let raised = now.addingTimeInterval(-90 * 60)
        let renewed = now.addingTimeInterval(-10 * 60)
        let mooring = Mooring(way: .anchored, pub: lantern, since: raised, renewedAt: renewed,
                              expiresAt: HarbourSelf.anchoredExpiry(from: renewed, in: zone),
                              ridingUntil: HarbourSelf.ridingLightExpiry(from: raised, in: zone))
        return HarbourSelf(mooring: mooring, seenBy: .crewAndHarbour)
    }

    /// Callsigns new each night; with the riding light, tonight's is Grey Fulmar.
    static func callsignLog(riding: Bool, now: Date) -> CallsignLog {
        CallsignLog(setting: .newEachNight, callsign: riding ? callsign : nil,
                    until: riding ? HarbourClock.nightEnd(after: now, in: zone) : nil)
    }

    // MARK: Crew

    /// A demo crew member and what their last note said.
    struct Mate {
        let id: UUID
        /// Relabelled in memory in the demo, never saved.
        var label: String
        let callsign: Callsign?
        let aboardSince: Date
        /// Nil: dark.
        let note: CrewNote?
    }

    /// Four crew, newest first:
    ///
    /// | Name | Callsign | State | Aboard since |
    /// |---|---|---|---|
    /// | Rona | none | Bound for The Old Customs House, moving on | 11 Dec |
    /// | Ailsa | Steady Solan | At anchor at The Ship's Lantern, riding light up | 10 Dec |
    /// | Morven | none | Dark | 2 Nov |
    /// | Fenella | none | At anchor at The Harbour Light | 28 Sep |
    static func crew(now: Date) -> [Mate] {
        let end = HarbourClock.nightEnd(after: now, in: zone)
        func note(_ way: HarbourWay, _ id: String, riding: TimeInterval? = nil, movingOn: TimeInterval? = nil, callsign: Callsign? = nil) -> CrewNote? {
            guard let pub = pub(id) else { return nil }
            return CrewNote(way: way, pub: pub, expiresAt: end, ridingUntil: riding.map { now.addingTimeInterval($0) },
                            movingOnUntil: movingOn.map { now.addingTimeInterval($0) }, callsign: callsign)
        }
        return [
            Mate(id: mateID(2), label: "Rona", callsign: nil, aboardSince: day(2026, 12, 11),
                 note: note(.underWay, "demo:customs", movingOn: 20 * 60)),
            Mate(id: mateID(1), label: "Ailsa", callsign: ailsaCallsign, aboardSince: day(2026, 12, 10),
                 note: note(.anchored, "demo:lantern", riding: 80 * 60, callsign: ailsaCallsign)),
            Mate(id: mateID(3), label: "Morven", callsign: nil, aboardSince: day(2026, 11, 2), note: nil),
            Mate(id: mateID(4), label: "Fenella", callsign: nil, aboardSince: day(2026, 9, 28),
                 note: note(.anchored, "demo:harbour")),
        ]
    }

    private static func mateID(_ n: UInt8) -> UUID {
        UUID(uuid: (0xDE, 0x30, 0, 0, 0, 0, 0x40, 0, 0x80, 0, 0, 0, 0, 0, 0, n))
    }

    private static func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        ServiceRules.calendar(in: zone).date(from: DateComponents(year: y, month: m, day: d, hour: 21)) ?? Date(timeIntervalSince1970: 0)
    }

    // MARK: Counts

    /// The counts on the demo's pubs, as a look would bring them, held for a
    /// year of steps so the demo never asks again:
    ///
    /// | Pub | Anchored | Heading in | Riding light |
    /// |---|---|---|---|
    /// | The Ship's Lantern | a few | some | yes |
    /// | The Old Customs House | nothing | several | no |
    /// | The Harbour Light | several | nothing | no |
    /// | The others | nothing to report | | |
    static func tallies(now: Date) -> HarbourTallies {
        let wanted: [String: PlaceTally] = [
            "demo:lantern": PlaceTally(anchored: .few, heading: .some, riding: true),
            "demo:customs": PlaceTally(anchored: .nothing, heading: .several, riding: false),
            "demo:harbour": PlaceTally(anchored: .several, heading: .nothing, riding: false),
        ]
        var squares: [String: [String: PlaceTally]] = [:]
        for pub in Demo.pubs(now: Date()) {
            guard let hp = HarbourPub(pub) else { continue }
            var places = squares[hp.square.key] ?? [:]
            if let tally = wanted[pub.id] { places[hp.place] = tally }
            squares[hp.square.key] = places
        }
        let step = HarbourClock.stepStart(HarbourClock.seconds(now))
        var tallies = HarbourTallies()
        tallies.record(HarbourAPI.LookResponse(step: step, nextStep: step + 365 * 86_400, squares: squares))
        return tallies
    }

    // MARK: Bringing aboard

    /// The demo's code: an all-zero key and slot. Nothing is sent.
    static let invite = HarbourInvite(publicKey: [UInt8](repeating: 0, count: HarbourCrypto.publicKeyLength),
                                      slot: [UInt8](repeating: 0, count: HarbourCrypto.slotLength))

    /// Who asks in the demo, and the three words both phones show: GALE · OAR · TIDE.
    static let asker = "Rona"
    static let words = ["gale", "oar", "tide"]

    /// Your name for new crew in the demo, in memory only: Settings' name
    /// row and the caption under the code read it ("Islay · good for 5 minutes").
    static let offeredName = "Islay"
}
