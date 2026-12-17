// CryptoKit stand-in, added for the harbour (H3); no earlier version of this
// file. Only what the app uses, with the signatures on Apple's documentation
// pages (developer.apple.com/documentation/cryptokit/..., read 12 Dec 2026),
// saved as JSON under scratchpad/h3/docs/ and scratchpad/h3/docs2/:
//   cryptokit_chachapoly.json, _chachapoly_sealedbox.json, _chachapoly_nonce.json,
//   _curve25519_keyagreement_privatekey.json, _curve25519_keyagreement_publickey.json,
//   _sharedsecret.json, _hkdf.json (iOS 14), _hmac.json, _hashedauthenticationcode.json,
//   _symmetrickey.json, _sha256.json, _p256_signing_privatekey.json,
//   _p256_signing_publickey.json, _p256_signing_ecdsasignature.json,
//   _secureenclave_isavailable.json, _secureenclave_p256_signing_privatekey.json.
// Everything else iOS 13. The generic constraints (DataProtocol for messages,
// salts, infos and authenticated data; ContiguousBytes for raw representations)
// are CryptoKit's as its Swift interface declares them. Bodies are inert: the
// harness only type-checks.
@_exported import FoundationGaps
import Security
import LocalAuthentication

// cryptokit/hashfunction: `protocol HashFunction` (the app names SHA256 only).
public protocol HashFunction: Sendable {
    init()
}

// cryptokit/sha256: `struct SHA256`, HashFunction, Sendable; `static let byteCount: Int`.
public struct SHA256: HashFunction {
    public init() {}
    public static let byteCount: Int = 32
}

// cryptokit/symmetrickeysize
public struct SymmetricKeySize: Sendable {
    public let bitCount: Int
    public init(bitCount: Int) { self.bitCount = bitCount }
    public static var bits128: SymmetricKeySize { .init(bitCount: 128) }
    public static var bits256: SymmetricKeySize { .init(bitCount: 256) }
}

// cryptokit/symmetrickey: `struct SymmetricKey`, ContiguousBytes, Equatable, Sendable;
// `init<D>(data: D)` (D: ContiguousBytes), `init(size:)`, `var bitCount: Int`.
public struct SymmetricKey: ContiguousBytes, Equatable, Sendable {
    public init<D>(data: D) where D: ContiguousBytes {}
    public init(size: SymmetricKeySize) {}
    public var bitCount: Int { 256 }
    public func withUnsafeBytes<R>(_ body: (UnsafeRawBufferPointer) throws -> R) rethrows -> R {
        try [UInt8]().withUnsafeBytes(body)
    }
}

// cryptokit/hashedauthenticationcode: `struct HashedAuthenticationCode<H> where H: HashFunction`,
// ContiguousBytes, Hashable, Sequence (of UInt8), Sendable; `var byteCount: Int`.
public struct HashedAuthenticationCode<H: HashFunction>: ContiguousBytes, Hashable, Sequence, Sendable {
    public var byteCount: Int { 32 }
    public func makeIterator() -> Array<UInt8>.Iterator { [UInt8]().makeIterator() }
    public func withUnsafeBytes<R>(_ body: (UnsafeRawBufferPointer) throws -> R) rethrows -> R {
        try [UInt8]().withUnsafeBytes(body)
    }
}

// cryptokit/hmac: `struct HMAC<H> where H: HashFunction`, Sendable; `typealias MAC`;
// `static func authenticationCode<D>(for: D, using: SymmetricKey) -> HMAC<H>.MAC` (D: DataProtocol).
public struct HMAC<H: HashFunction>: Sendable {
    public typealias MAC = HashedAuthenticationCode<H>
    public static func authenticationCode<D>(for data: D, using key: SymmetricKey) -> HMAC<H>.MAC where D: DataProtocol {
        HashedAuthenticationCode<H>()
    }
}

// cryptokit/hkdf (iOS 14): `struct HKDF<H> where H: HashFunction`, Sendable;
// `static func deriveKey<Info>(inputKeyMaterial:info:outputByteCount:) -> SymmetricKey` and
// `static func deriveKey<Salt, Info>(inputKeyMaterial:salt:info:outputByteCount:) -> SymmetricKey`.
public struct HKDF<H: HashFunction>: Sendable {
    public static func deriveKey<Info>(inputKeyMaterial: SymmetricKey, info: Info, outputByteCount: Int) -> SymmetricKey
        where Info: DataProtocol { SymmetricKey(size: .bits256) }
    public static func deriveKey<Salt, Info>(inputKeyMaterial: SymmetricKey, salt: Salt, info: Info, outputByteCount: Int) -> SymmetricKey
        where Salt: DataProtocol, Info: DataProtocol { SymmetricKey(size: .bits256) }
}

// cryptokit/sharedsecret: `struct SharedSecret`, ContiguousBytes, Hashable, Sendable;
// `func hkdfDerivedSymmetricKey<H, Salt, SI>(using: H.Type, salt: Salt, sharedInfo: SI,
// outputByteCount: Int) -> SymmetricKey` (H: HashFunction, Salt: DataProtocol, SI: DataProtocol).
public struct SharedSecret: ContiguousBytes, Hashable, Sendable {
    public func hkdfDerivedSymmetricKey<H, Salt, SI>(using hashFunction: H.Type, salt: Salt, sharedInfo: SI, outputByteCount: Int) -> SymmetricKey
        where H: HashFunction, Salt: DataProtocol, SI: DataProtocol { SymmetricKey(size: .bits256) }
    public func withUnsafeBytes<R>(_ body: (UnsafeRawBufferPointer) throws -> R) rethrows -> R {
        try [UInt8]().withUnsafeBytes(body)
    }
}

// cryptokit/curve25519: `enum Curve25519`; KeyAgreement.PrivateKey and PublicKey, Sendable.
public enum Curve25519: Sendable {
    public enum KeyAgreement: Sendable {
        // `init()`, `init<D>(rawRepresentation: D) throws` (D: ContiguousBytes),
        // `var rawRepresentation: Data`, `var publicKey`, `func sharedSecretFromKeyAgreement(with:) throws -> SharedSecret`.
        public struct PrivateKey: Sendable {
            public init() {}
            public init<D>(rawRepresentation data: D) throws where D: ContiguousBytes {}
            public var rawRepresentation: Data { Data() }
            public var publicKey: Curve25519.KeyAgreement.PublicKey { PublicKey() }
            public func sharedSecretFromKeyAgreement(with publicKeyShare: Curve25519.KeyAgreement.PublicKey) throws -> SharedSecret {
                SharedSecret()
            }
        }
        // `init<D>(rawRepresentation: D) throws` (D: ContiguousBytes), `var rawRepresentation: Data`.
        public struct PublicKey: Sendable {
            init() {}
            public init<D>(rawRepresentation data: D) throws where D: ContiguousBytes {}
            public var rawRepresentation: Data { Data() }
        }
    }
}

// cryptokit/chachapoly: `enum ChaChaPoly`, Sendable.
public enum ChaChaPoly: Sendable {
    // `struct Nonce`: `init()` (random), ContiguousBytes, Sequence, Sendable.
    public struct Nonce: Sendable {
        public init() {}
    }
    // `@frozen struct SealedBox`: `init<D>(combined: D) throws` (D: DataProtocol), `let combined: Data`, Sendable.
    public struct SealedBox: Sendable {
        public init<D>(combined: D) throws where D: DataProtocol { self.combined = Data() }
        public let combined: Data
    }
    // `static func seal<Plaintext, AuthenticatedData>(_: Plaintext, using: SymmetricKey, nonce: ChaChaPoly.Nonce?,
    // authenticating: AuthenticatedData) throws -> ChaChaPoly.SealedBox` (both DataProtocol).
    public static func seal<Plaintext, AuthenticatedData>(_ message: Plaintext, using key: SymmetricKey, nonce: ChaChaPoly.Nonce? = nil,
                                                          authenticating authenticatedData: AuthenticatedData) throws -> ChaChaPoly.SealedBox
        where Plaintext: DataProtocol, AuthenticatedData: DataProtocol { try SealedBox(combined: Data()) }
    // `static func open<AuthenticatedData>(_: ChaChaPoly.SealedBox, using: SymmetricKey,
    // authenticating: AuthenticatedData) throws -> Data` (DataProtocol).
    public static func open<AuthenticatedData>(_ sealedBox: ChaChaPoly.SealedBox, using key: SymmetricKey,
                                               authenticating authenticatedData: AuthenticatedData) throws -> Data
        where AuthenticatedData: DataProtocol { Data() }
}

// cryptokit/p256: `enum P256`; Signing.PrivateKey, PublicKey and ECDSASignature, Sendable.
public enum P256: Sendable {
    public enum Signing: Sendable {
        // `init<Bytes>(rawRepresentation: Bytes) throws` (ContiguousBytes), `init(compactRepresentable: Bool)`,
        // `var rawRepresentation: Data`, `var publicKey`, `func signature<D>(for: D) throws -> ECDSASignature` (DataProtocol).
        public struct PrivateKey: Sendable {
            public init(compactRepresentable: Bool = true) {}
            public init<Bytes>(rawRepresentation: Bytes) throws where Bytes: ContiguousBytes {}
            public var rawRepresentation: Data { Data() }
            public var publicKey: P256.Signing.PublicKey { PublicKey() }
            public func signature<D>(for data: D) throws -> P256.Signing.ECDSASignature where D: DataProtocol { ECDSASignature() }
        }
        // `var x963Representation: Data { get }`.
        public struct PublicKey: Sendable {
            init() {}
            public var x963Representation: Data { Data() }
        }
        // `var rawRepresentation: Data` (r‖s).
        public struct ECDSASignature: ContiguousBytes, Sendable {
            init() {}
            public var rawRepresentation: Data { Data() }
            public func withUnsafeBytes<R>(_ body: (UnsafeRawBufferPointer) throws -> R) rethrows -> R {
                try [UInt8]().withUnsafeBytes(body)
            }
        }
    }
}

// cryptokit/secureenclave: `enum SecureEnclave`; `static var isAvailable: Bool { get }`.
public enum SecureEnclave: Sendable {
    public static var isAvailable: Bool { false }
    public enum P256: Sendable {
        public enum Signing: Sendable {
            // `struct PrivateKey`, Sendable:
            // `init(compactRepresentable: Bool, accessControl: SecAccessControl, authenticationContext: LAContext?) throws`,
            // `init(dataRepresentation: Data, authenticationContext: LAContext?) throws`,
            // `let dataRepresentation: Data`, `let publicKey: P256.Signing.PublicKey`,
            // `func signature<D>(for: D) throws -> P256.Signing.ECDSASignature` (DataProtocol).
            // The page also lists forms without `authenticationContext`; the app always
            // passes it, so its calls are unambiguous whichever the SDK has.
            public struct PrivateKey: Sendable {
                public init(compactRepresentable: Bool = true, accessControl: SecAccessControl, authenticationContext: LAContext? = nil) throws {
                    dataRepresentation = Data()
                    publicKey = CryptoKit.P256.Signing.PublicKey()
                }
                public init(dataRepresentation: Data, authenticationContext: LAContext? = nil) throws {
                    self.dataRepresentation = dataRepresentation
                    publicKey = CryptoKit.P256.Signing.PublicKey()
                }
                public let dataRepresentation: Data
                public let publicKey: CryptoKit.P256.Signing.PublicKey
                public func signature<D>(for data: D) throws -> CryptoKit.P256.Signing.ECDSASignature where D: DataProtocol {
                    CryptoKit.P256.Signing.ECDSASignature()
                }
            }
        }
    }
}
