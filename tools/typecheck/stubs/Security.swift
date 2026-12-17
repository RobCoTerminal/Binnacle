// Security stand-in (developer.apple.com/documentation/security/...).
// CFString/CFDictionary toll-free bridge to NSString/NSDictionary on Darwin.
// Clang-imported constants are not Sendable-checked; `nonisolated(unsafe)` matches that.
@_exported import FoundationGaps

public typealias CFTypeRef = AnyObject
public typealias CFString = NSString
public typealias CFDictionary = NSDictionary
public typealias OSStatus = Int32

public var errSecSuccess: OSStatus { 0 }
nonisolated(unsafe) public let kSecClass: CFString = "class"
nonisolated(unsafe) public let kSecClassGenericPassword: CFString = "genp"
nonisolated(unsafe) public let kSecAttrService: CFString = "svce"
nonisolated(unsafe) public let kSecAttrAccount: CFString = "acct"
nonisolated(unsafe) public let kSecReturnData: CFString = "r_Data"
nonisolated(unsafe) public let kSecMatchLimit: CFString = "m_Limit"
nonisolated(unsafe) public let kSecMatchLimitOne: CFString = "m_LimitOne"
nonisolated(unsafe) public let kSecValueData: CFString = "v_Data"
nonisolated(unsafe) public let kSecAttrAccessible: CFString = "pdmn"
nonisolated(unsafe) public let kSecAttrAccessibleAfterFirstUnlock: CFString = "ck"

// Imported C functions: results are implicitly discardable.
@discardableResult public func SecItemCopyMatching(_ query: CFDictionary, _ result: UnsafeMutablePointer<CFTypeRef?>?) -> OSStatus { 0 }
@discardableResult public func SecItemDelete(_ query: CFDictionary) -> OSStatus { 0 }
@discardableResult public func SecItemAdd(_ attributes: CFDictionary, _ result: UnsafeMutablePointer<CFTypeRef?>?) -> OSStatus { 0 }

// --- Added for the harbour, H3 (backup: Security.swift.before-h3). ---
// security/ksecattraccessibleafterfirstunlockthisdeviceonly (iOS 4):
// `let kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly: CFString`, saved at
// scratchpad/h3/docs2/security_ksecattraccessibleafterfirstunlockthisdeviceonly.json.
nonisolated(unsafe) public let kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly: CFString = "cku"

// CoreFoundation types the call below names (CFAllocator, CFError are CF classes;
// CFOptionFlags is `typealias CFOptionFlags = UInt`).
public final class CFAllocator {}
public final class CFError {}
public typealias CFOptionFlags = UInt

// security/secaccesscontrol (iOS 2): `class SecAccessControl` (a CF type; not Sendable),
// saved at scratchpad/h3/docs2/security_secaccesscontrol.json.
public final class SecAccessControl {}

// security/secaccesscontrolcreateflags (iOS 8): `struct SecAccessControlCreateFlags`,
// OptionSet, Sendable, `init(rawValue: CFOptionFlags)`, `static var privateKeyUsage`,
// saved at scratchpad/h3/docs2/security_secaccesscontrolcreateflags.json.
public struct SecAccessControlCreateFlags: OptionSet, Sendable {
    public let rawValue: CFOptionFlags
    public init(rawValue: CFOptionFlags) { self.rawValue = rawValue }
    public static var userPresence: SecAccessControlCreateFlags { .init(rawValue: 1 << 0) }
    public static var privateKeyUsage: SecAccessControlCreateFlags { .init(rawValue: 1 << 30) }
}

// security/secaccesscontrolcreatewithflags(_:_:_:_:) (iOS 8):
// `func SecAccessControlCreateWithFlags(_ allocator: CFAllocator?, _ protection: CFTypeRef,
//   _ flags: SecAccessControlCreateFlags, _ error: UnsafeMutablePointer<Unmanaged<CFError>?>?) -> SecAccessControl?`,
// saved at scratchpad/h3/docs2/security_secaccesscontrolcreatewithflags__________.json.
public func SecAccessControlCreateWithFlags(_ allocator: CFAllocator?, _ protection: CFTypeRef, _ flags: SecAccessControlCreateFlags,
                                            _ error: UnsafeMutablePointer<Unmanaged<CFError>?>?) -> SecAccessControl? { SecAccessControl() }
