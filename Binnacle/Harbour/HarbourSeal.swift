import Foundation
import CryptoKit
import BinnacleCore

/// The crew's cryptography, with CryptoKit and the core's labels
/// (`HarbourCrypto`), so two phones derive the same keys, words and tags:
///
/// - Each bring-aboard makes a fresh X25519 key pair on each phone (a
///   default: no key is shared across a person's crew, and nothing outlives
///   Remove). The pair key is HKDF-SHA256 of their shared secret, salted with
///   the slot, with `pairInfo(opener:asker:)`; then both private keys are dropped.
/// - The three words are HKDF of the pair key under `wordsInfo` (empty salt).
/// - A tag is the first 16 bytes of HMAC-SHA256(pair key, `tagMessage`).
/// - Boxes are ChaChaPoly with a random nonce, `combined` (nonce, text, tag),
///   authenticating `noteContext(tag:)` or `aboardContext(slot:part:)`.
///
/// Pure functions on bytes, with no actor: the model calls the batch ones
/// (`sealNotes`, `openNotes`) off the main actor. Keys cross as `Data`.
enum HarbourSeal {
    /// One side's X25519 key pair for a bring-aboard.
    struct KeyPair: Sendable {
        let privateKey: Data
        let publicKey: [UInt8]
    }

    static func newKeyPair() -> KeyPair {
        let key = Curve25519.KeyAgreement.PrivateKey()
        return KeyPair(privateKey: key.rawRepresentation, publicKey: [UInt8](key.publicKey.rawRepresentation))
    }

    /// Random bytes from the system's secure generator (slots).
    static func randomBytes(_ count: Int) -> [UInt8] {
        var rng = SystemRandomNumberGenerator()
        return (0..<count).map { _ in UInt8.random(in: .min ... .max, using: &rng) }
    }

    /// The pair key both phones arrive at: `privateKey` is this phone's,
    /// `theirs` the other's public key; `opener` and `asker` are A's and B's
    /// public keys, in that order on both phones. Nil if a key is malformed.
    static func pairKey(privateKey: Data, theirs: [UInt8], slot: [UInt8], opener: [UInt8], asker: [UInt8]) -> Data? {
        guard theirs.count == HarbourCrypto.publicKeyLength, slot.count == HarbourCrypto.slotLength,
              let mine = try? Curve25519.KeyAgreement.PrivateKey(rawRepresentation: privateKey),
              let other = try? Curve25519.KeyAgreement.PublicKey(rawRepresentation: theirs),
              let secret = try? mine.sharedSecretFromKeyAgreement(with: other) else { return nil }
        let key = secret.hkdfDerivedSymmetricKey(using: SHA256.self, salt: slot,
                                                 sharedInfo: HarbourCrypto.pairInfo(opener: opener, asker: asker), outputByteCount: 32)
        return key.withUnsafeBytes { Data($0) }
    }

    /// The three words for a pair key: the same on both phones only if both
    /// hold the same key.
    static func words(pairKey: Data) -> [String] {
        let bytes = HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: pairKey), salt: [UInt8](),
                                           info: HarbourCrypto.wordsInfo, outputByteCount: PairingWords.byteCount)
            .withUnsafeBytes { [UInt8]($0) }
        return PairingWords.words(from: bytes) ?? []
    }

    /// The tag a note from `senderKey` is filed under on `night`
    /// (`HarbourClock.tagNight`), base64url. The writer passes its own key
    /// for the pair; the reader the friend's.
    static func tag(pairKey: Data, senderKey: [UInt8], night: String) -> String {
        let mac = HMAC<SHA256>.authenticationCode(for: HarbourCrypto.tagMessage(senderKey: senderKey, night: night),
                                                  using: SymmetricKey(data: pairKey))
        return Base64URL.encode(Array(Array(mac).prefix(HarbourCrypto.tagLength)))
    }

    /// Seals a padded plaintext, base64url, or nil if it couldn't (or would
    /// be over the server's 400 bytes).
    static func seal(_ plaintext: [UInt8], pairKey: Data, context: [UInt8]) -> String? {
        guard let box = try? ChaChaPoly.seal(plaintext, using: SymmetricKey(data: pairKey), nonce: ChaChaPoly.Nonce(),
                                             authenticating: context) else { return nil }
        let bytes = [UInt8](box.combined)
        return bytes.count <= HarbourRules.maxBoxBytes ? Base64URL.encode(bytes) : nil
    }

    /// Opens a box, or nil for anything that isn't one sealed with this key
    /// for this context.
    static func open(_ box: String, pairKey: Data, context: [UInt8]) -> [UInt8]? {
        guard let bytes = Base64URL.decode(box), bytes.count <= HarbourRules.maxBoxBytes,
              let sealed = try? ChaChaPoly.SealedBox(combined: bytes),
              let plain = try? ChaChaPoly.open(sealed, using: SymmetricKey(data: pairKey), authenticating: context) else { return nil }
        return [UInt8](plain)
    }

    // MARK: Crew notes, in batches off the main actor

    /// One crew member to seal a note for: the tag it's filed under and the pair key.
    struct NoteTarget: Sendable {
        let tag: String
        let pairKey: Data
    }

    /// The same note sealed for each crew member, each box authenticating its own tag.
    @concurrent
    static func sealNotes(_ plaintext: [UInt8], for targets: [NoteTarget]) async -> [HarbourAPI.NoteBox] {
        targets.compactMap { t in
            guard let tagBytes = Base64URL.decode(t.tag),
                  let box = seal(plaintext, pairKey: t.pairKey, context: HarbourCrypto.noteContext(tag: tagBytes)) else { return nil }
            return HarbourAPI.NoteBox(tag: t.tag, box: box)
        }
    }

    /// A box a look brought, to open: the tag it came under, the box and the
    /// pair key of the crew member whose tag it is.
    struct NoteBoxToOpen: Sendable {
        let id: UUID
        let tag: String
        let box: String
        let pairKey: Data
    }

    /// Opens notes, keyed by crew member. A box that doesn't open, or holds
    /// anything this build wouldn't write, is left out (read as no note).
    @concurrent
    static func openNotes(_ boxes: [NoteBoxToOpen]) async -> [UUID: CrewNote] {
        var out: [UUID: CrewNote] = [:]
        for b in boxes {
            guard let tagBytes = Base64URL.decode(b.tag),
                  let plain = open(b.box, pairKey: b.pairKey, context: HarbourCrypto.noteContext(tag: tagBytes)),
                  let note = CrewNote(plaintext: plain) else { continue }
            out[b.id] = note
        }
        return out
    }
}
