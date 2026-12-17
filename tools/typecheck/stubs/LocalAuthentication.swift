// LocalAuthentication stand-in, added for the harbour (H3); no earlier version
// of this file. Only the type CryptoKit's Secure Enclave initialisers name.
// localauthentication/lacontext (iOS 8): `class LAContext`, inherits NSObject,
// saved at scratchpad/h3/docs2/localauthentication_lacontext.json.
@_exported import FoundationGaps

open class LAContext: NSObject {
    public override init() { super.init() }
}
