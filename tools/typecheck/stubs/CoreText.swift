// CoreText stand-in: only what the app uses, with Apple's documented
// signatures (developer.apple.com/documentation/coretext/..., fetched
// 11 Dec 2026; JSON saved under typespec/fixes/docs/). Added for the type
// specimen's Suffix pairing; no earlier version of this file.
@_exported import FoundationGaps

// CFURL and CFError toll-free bridge to NSURL and NSError on Darwin, so
// `url as CFURL` is a bridging cast there, as it is here.
public typealias CFURL = NSURL
public typealias CFError = NSError

// coretext/ctfontmanagerscope: `enum CTFontManagerScope`;
// coretext/ctfontmanagerscope/process: `case process`.
public enum CTFontManagerScope: UInt32, @unchecked Sendable {
    case none = 0, process = 1, persistent = 2, session = 3
}

// coretext/ctfontmanagerregisterfontsforurl(_:_:_:) (iOS 4.1):
// `func CTFontManagerRegisterFontsForURL(_ fontURL: CFURL, _ scope: CTFontManagerScope,
//   _ error: UnsafeMutablePointer<Unmanaged<CFError>?>?) -> Bool`
public func CTFontManagerRegisterFontsForURL(_ fontURL: CFURL, _ scope: CTFontManagerScope, _ error: UnsafeMutablePointer<Unmanaged<CFError>?>?) -> Bool { true }
