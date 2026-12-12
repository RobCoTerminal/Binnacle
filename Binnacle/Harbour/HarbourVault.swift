import Foundation
import BinnacleCore

/// What the harbour keeps on this phone, and wiping it.
///
/// - Keychain, this device only (never restored to another phone): the
///   install key and its ID, the night's token, the crew with their keys,
///   open link slots, and a leave that couldn't be sent.
/// - UserDefaults: whether and when you joined, your state (settled, so
///   nothing in it outlasts 06:00), the callsign, your name for new crew, the
///   write budget and the back-off state.
/// - Memory only: counts, opened notes, crew readings, looked-up Place IDs.
///
/// Before anyone joins, only `isJoined`, `joinedEarlier` and `leaveIsPending`
/// are read (defaults reads, at launch). The demo never comes here.
///
/// Keychain calls block the thread they're made on (Apple's
/// `SecItemCopyMatching` page warns against the main thread), so every one
/// the harbour makes goes through one serial queue, in the order it was
/// asked for: a read sees every write asked for before it.
enum HarbourVault {
    /// Keychain accounts.
    enum Item {
        static let install = "harbour.install"
        static let token = "harbour.token"
        static let crew = "harbour.crew"
        static let hails = "harbour.hails"
        static let leave = "harbour.leave"
        /// Everything a join starts without and a leave wipes. Not a pending
        /// leave: that's for an install the server may still hold.
        static let wiped = [install, token, crew, hails]
    }

    private static var defaults: UserDefaults { .standard }

    // MARK: Consent

    /// Joined under the current terms. A phone that joined under older ones
    /// is behind the join card again (`HarbourRules.consentVersion`).
    static var isJoined: Bool { defaults.integer(forKey: DefaultsKey.harbourJoined) >= HarbourRules.consentVersion }

    /// Joined under older terms: behind the join card again, and still able
    /// to leave, so the server's copy of that install can be deleted.
    static var joinedEarlier: Bool {
        let version = defaults.integer(forKey: DefaultsKey.harbourJoined)
        return version > 0 && version < HarbourRules.consentVersion
    }

    static var joinedAt: Date? { defaults.object(forKey: DefaultsKey.harbourJoinedAt) as? Date }

    /// Records consent (with the age confirmation the join card asked for).
    /// Keychain items outlive a deleted app, so anything left from an earlier
    /// install is deleted first, along with any old state in the defaults. An
    /// earlier install the server may still hold becomes a pending leave, so
    /// its copy there is deleted too. The defaults change now; the Keychain's
    /// part is queued now, ahead of anything saved after it, and `done` hears
    /// whether a leave is pending once it's finished.
    static func join(at date: Date, then done: @escaping @Sendable (Bool) -> Void) {
        wipeDefaults()
        defaults.set(HarbourRules.consentVersion, forKey: DefaultsKey.harbourJoined)
        defaults.set(date, forKey: DefaultsKey.harbourJoinedAt)
        keychain.async { done(leaveBehind()) }
    }

    /// Leaving: everything but a pending leave, and consent with it. The
    /// defaults go now. On the Keychain's queue, the install and the token as
    /// last saved become the pending leave, whatever the app shows (the demo
    /// included), and then the harbour's items are deleted; `done` hears
    /// whether there's a leave to send.
    static func leave(then done: @escaping @Sendable (Bool) -> Void) {
        wipeDefaults()
        keychain.async { done(leaveBehind()) }
    }

    /// On the Keychain's queue: a registered install becomes the pending
    /// leave (unless one is pending already), then the harbour's items go.
    private static func leaveBehind() -> Bool {
        if !leaveIsPending, let install = secret(InstallRecord.self, Item.install), let id = install.installId {
            let token = secret(TokenRecord.self, Item.token)?.token
            setSecretNow(PendingLeave(installId: id, key: install.key, token: token), Item.leave)
            defaults.set(true, forKey: DefaultsKey.harbourLeavePending)
        }
        for item in Item.wiped { Keychain.setData(nil, for: item) }
        return leaveIsPending
    }

    private static func wipeDefaults() {
        for key in [DefaultsKey.harbourJoinedAt, DefaultsKey.harbourSelf, DefaultsKey.harbourCallsign, DefaultsKey.harbourOfferedName,
                    DefaultsKey.harbourBudget, DefaultsKey.harbourServerHolds, DefaultsKey.harbourClosedUntil, DefaultsKey.harbourServerOffset] {
            defaults.removeObject(forKey: key)
        }
        defaults.set(0, forKey: DefaultsKey.harbourJoined)
    }

    // MARK: Values

    static func value<T: Decodable>(_ type: T.Type, forKey key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    static func set<T: Encodable>(_ value: T?, forKey key: String) {
        guard let value, let data = try? JSONEncoder().encode(value) else {
            defaults.removeObject(forKey: key)
            return
        }
        defaults.set(data, forKey: key)
    }

    static func date(forKey key: String) -> Date? { defaults.object(forKey: key) as? Date }

    static func setDate(_ date: Date?, forKey key: String) {
        if let date { defaults.set(date, forKey: key) } else { defaults.removeObject(forKey: key) }
    }

    static var offeredName: String? {
        get { defaults.string(forKey: DefaultsKey.harbourOfferedName) }
        set { defaults.set(newValue, forKey: DefaultsKey.harbourOfferedName) }
    }

    static var serverOffset: Int {
        get { defaults.integer(forKey: DefaultsKey.harbourServerOffset) }
        set { defaults.set(newValue, forKey: DefaultsKey.harbourServerOffset) }
    }

    // MARK: Keychain

    /// The harbour's Keychain calls, one at a time, in order.
    private static let keychain = DispatchQueue(label: "binnacle.harbour.keychain", qos: .userInitiated)

    /// Runs `work` on the Keychain's queue, after every call asked for before it.
    static func inOrder<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
        await withCheckedContinuation { continuation in
            keychain.async { continuation.resume(returning: work()) }
        }
    }

    /// What a joined phone keeps in the Keychain, read in one go off the main thread.
    struct Secrets: Sendable {
        var crew: [CrewMate]
        var token: TokenRecord?
        var install: InstallRecord?
        var hails: [LinkHail]
    }

    static func loadSecrets() async -> Secrets {
        await inOrder {
            Secrets(crew: secret([CrewMate].self, Item.crew) ?? [],
                    token: secret(TokenRecord.self, Item.token),
                    install: secret(InstallRecord.self, Item.install),
                    hails: secret([LinkHail].self, Item.hails) ?? [])
        }
    }

    /// Reads an item. Only on the Keychain's queue (`inOrder`).
    private static func secret<T: Decodable>(_ type: T.Type, _ item: String) -> T? {
        guard let data = Keychain.data(for: item) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private static func setSecretNow<T: Encodable>(_ value: T?, _ item: String) {
        Keychain.setData(value.flatMap { try? JSONEncoder().encode($0) }, for: item)
    }

    /// Saves an item (or deletes it, for nil) without waiting: encoded now,
    /// written on the Keychain's queue after every call asked for before it.
    static func setSecret<T: Encodable>(_ value: T?, _ item: String) {
        let data = value.flatMap { try? JSONEncoder().encode($0) }
        keychain.async { Keychain.setData(data, for: item) }
    }

    // MARK: A leave that couldn't be sent

    static var leaveIsPending: Bool { defaults.bool(forKey: DefaultsKey.harbourLeavePending) }

    /// The leave waiting to be sent, read on the Keychain's queue.
    static func pendingLeave() async -> PendingLeave? {
        await inOrder { leaveIsPending ? secret(PendingLeave.self, Item.leave) : nil }
    }

    /// Done with: the flag goes at once, the item in order.
    static func clearPendingLeave() {
        defaults.set(false, forKey: DefaultsKey.harbourLeavePending)
        setSecret(Optional<PendingLeave>.none, Item.leave)
    }
}

/// The install key and, once registered, its ID.
struct InstallRecord: Codable, Sendable {
    var key: InstallKey
    var installId: String?
}

/// The night's token. `night` is the tag night it was issued in
/// (`HarbourSchedule.needsToken`).
struct TokenRecord: Codable, Sendable {
    var token: String
    var expiresAt: Date
    var night: String
}

/// What leaving needs once everything else is wiped: the install's ID and
/// key to sign with, and the token if there was one. The only request the
/// phone sends without consent.
struct PendingLeave: Codable, Sendable {
    var installId: String
    var key: InstallKey
    var token: String?
}

/// A bring-aboard slot opened by link: its looks carry it until it lapses
/// (15 minutes), and its private key stays until then.
struct LinkHail: Codable, Hashable, Sendable {
    var slot: [UInt8]
    var keys: SavedKeyPair
    var expiresAt: Date

    var slotID: String { Base64URL.encode(slot) }
}

/// An X25519 key pair as saved for a link slot.
struct SavedKeyPair: Codable, Hashable, Sendable {
    var privateKey: Data
    var publicKey: [UInt8]

    init(_ pair: HarbourSeal.KeyPair) {
        privateKey = pair.privateKey
        publicKey = pair.publicKey
    }

    var pair: HarbourSeal.KeyPair { HarbourSeal.KeyPair(privateKey: privateKey, publicKey: publicKey) }
}
