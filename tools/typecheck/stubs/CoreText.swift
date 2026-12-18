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

// --- Added for the share cards' layout (18 Dec 2026): measuring a line with the
// same fonts it's drawn with. Signatures from developer.apple.com/tutorials/data/
// documentation/coretext/...json and corefoundation/cfattributedstring.json,
// fetched 18 Dec 2026. ---

// corefoundation/cfattributedstring: `class CFAttributedString` (Equatable, Hashable),
// toll-free bridged with NSAttributedString, so `s as CFAttributedString` is a
// bridging cast on Darwin; a typealias makes it the same cast here.
public typealias CFAttributedString = NSAttributedString

// coretext/ctfont: `class CTFont` (Equatable, Hashable; not Sendable). UIFont is
// toll-free bridged with it, so `uiFont as CTFont` is a cast on Darwin; UIKit's
// stand-in makes UIFont a subclass of this one to the same effect.
open class CTFont: NSObject {}

// coretext/ctline: `class CTLine` (Equatable, Hashable).
public final class CTLine: NSObject {}

// coretext/ctlineboundsoptions: `struct CTLineBoundsOptions` (OptionSet, Sendable);
// coretext/ctlineboundsoptions/useglyphpathbounds: `static var useGlyphPathBounds:
// CTLineBoundsOptions { get }`. Its raw type is CFOptionFlags (UInt); the value is
// kCTLineBoundsUseGlyphPathBounds, 1 << 3.
public struct CTLineBoundsOptions: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static var useGlyphPathBounds: CTLineBoundsOptions { CTLineBoundsOptions(rawValue: 1 << 3) }
}

// coretext/ctlinecreatewithattributedstring(_:) (iOS 3.2):
// `func CTLineCreateWithAttributedString(_ attrString: CFAttributedString) -> CTLine`
public func CTLineCreateWithAttributedString(_ attrString: CFAttributedString) -> CTLine { CTLine() }

// coretext/ctlinegettypographicbounds(_:_:_:_:) (iOS 3.2):
// `func CTLineGetTypographicBounds(_ line: CTLine, _ ascent: UnsafeMutablePointer<CGFloat>?,
//   _ descent: UnsafeMutablePointer<CGFloat>?, _ leading: UnsafeMutablePointer<CGFloat>?) -> Double`
public func CTLineGetTypographicBounds(_ line: CTLine, _ ascent: UnsafeMutablePointer<CGFloat>?, _ descent: UnsafeMutablePointer<CGFloat>?, _ leading: UnsafeMutablePointer<CGFloat>?) -> Double { 0 }

// coretext/ctlinegetboundswithoptions(_:_:) (iOS 6):
// `func CTLineGetBoundsWithOptions(_ line: CTLine, _ options: CTLineBoundsOptions) -> CGRect`
public func CTLineGetBoundsWithOptions(_ line: CTLine, _ options: CTLineBoundsOptions) -> CGRect { .zero }

// coretext/kcttrackingattributename (iOS 10) and kctbaselineoffsetattributename (iOS 11):
// `let kCTTrackingAttributeName: CFString`, `let kCTBaselineOffsetAttributeName: CFString`.
// CFString is NSString's toll-free twin; typed NSString here, as no CFString is visible to
// this module (Security's stand-in has one), so `as String` reads the same. Added for the
// share cards.
nonisolated(unsafe) public let kCTTrackingAttributeName: NSString = "CTTracking"
nonisolated(unsafe) public let kCTBaselineOffsetAttributeName: NSString = "CTBaselineOffset"
