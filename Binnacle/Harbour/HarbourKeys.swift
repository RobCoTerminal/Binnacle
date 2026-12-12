import Foundation
import CryptoKit
import Security
import BinnacleCore

/// How the phone proves to the harbour that it holds its key
/// (docs/harbour-api.md, "Proving it's the app"). The starter build has only
/// the install key. App Attest needs the team ID and bundle ID, which come
/// with the Developer Program; it lands in H5 behind the same seam, giving
/// `.assertion` proofs instead of `.signature` ones.
protocol HarbourProver: Sendable {
    /// The proof over a token or leave message (`HarbourAPI.tokenMessage`, `leaveMessage`).
    func proof(for message: [UInt8]) async throws -> HarbourAPI.Proof
}

enum HarbourKeyError: Error {
    /// The Secure Enclave's access control couldn't be made.
    case accessControl
}

/// The install key: a P-256 signing key made on the first request after
/// joining, kept on this phone only, and registered with `POST /v1/install`.
/// In the Secure Enclave where there is one, so the key itself never leaves
/// it; the Keychain holds only the enclave's handle for it. Elsewhere (the
/// Simulator) a software key, kept in the Keychain on this device only.
/// Signing needs no Face ID or passcode prompt: the key is usable after the
/// first unlock.
struct InstallKey: Codable, Hashable, Sendable, HarbourProver {
    /// The enclave's `dataRepresentation` (a handle only this phone's enclave
    /// can use), or the software key's `rawRepresentation`.
    var blob: Data
    var enclave: Bool

    /// A new key. Does Secure Enclave work, so call it off the main actor.
    static func make() throws -> InstallKey {
        if SecureEnclave.isAvailable {
            guard let access = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly, .privateKeyUsage, nil) else {
                throw HarbourKeyError.accessControl
            }
            let key = try SecureEnclave.P256.Signing.PrivateKey(compactRepresentable: true, accessControl: access, authenticationContext: nil)
            return InstallKey(blob: key.dataRepresentation, enclave: true)
        }
        return InstallKey(blob: P256.Signing.PrivateKey().rawRepresentation, enclave: false)
    }

    /// The public key as `POST /v1/install` takes it: 65 bytes, X9.63 uncompressed, base64url.
    func publicKey() throws -> String {
        let x963 = enclave
            ? try SecureEnclave.P256.Signing.PrivateKey(dataRepresentation: blob, authenticationContext: nil).publicKey.x963Representation
            : try P256.Signing.PrivateKey(rawRepresentation: blob).publicKey.x963Representation
        return Base64URL.encode([UInt8](x963))
    }

    /// The signature's r‖s (`rawRepresentation`), which WebCrypto verifies as it is, base64url.
    func sign(_ message: [UInt8]) throws -> String {
        let signature = enclave
            ? try SecureEnclave.P256.Signing.PrivateKey(dataRepresentation: blob, authenticationContext: nil).signature(for: message)
            : try P256.Signing.PrivateKey(rawRepresentation: blob).signature(for: message)
        return Base64URL.encode([UInt8](signature.rawRepresentation))
    }

    @concurrent
    func proof(for message: [UInt8]) async throws -> HarbourAPI.Proof {
        .signature(try sign(message))
    }

    /// Made off the main actor: the enclave can take a moment.
    @concurrent
    static func makeOffMain() async throws -> InstallKey { try make() }

    @concurrent
    func publicKeyOffMain() async throws -> String { try publicKey() }
}
