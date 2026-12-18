// CoreText stand-in: only what the app uses, with Apple's documented
// signatures (developer.apple.com/documentation/coretext/..., fetched
// 11 Dec 2026). Added for the type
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

// --- Added for the share cards' placement by each glyph's drawn ink (18 Dec 2026, from
// run 50366107284). Signatures from developer.apple.com/tutorials/data/documentation/
// coretext/...json, fetched 18 Dec 2026. ---

// corefoundation/cfarray: `class CFArray`, toll-free bridged with NSArray.
public typealias CFArray = NSArray
// coretext/ctrun: `class CTRun`.
public final class CTRun: NSObject {}
// coretext/ctlinegetglyphruns(_:): `func CTLineGetGlyphRuns(_ line: CTLine) -> CFArray`
public func CTLineGetGlyphRuns(_ line: CTLine) -> CFArray { [] }
// coretext/ctrungetglyphcount(_:): `func CTRunGetGlyphCount(_ run: CTRun) -> CFIndex`
public func CTRunGetGlyphCount(_ run: CTRun) -> CFIndex { 0 }
// coretext/ctrungetglyphs(_:_:_:): `func CTRunGetGlyphs(_ run: CTRun, _ range: CFRange,
//   _ buffer: UnsafeMutablePointer<CGGlyph>)`
public func CTRunGetGlyphs(_ run: CTRun, _ range: CFRange, _ buffer: UnsafeMutablePointer<CGGlyph>) {}
// coretext/ctrungetpositions(_:_:_:): `func CTRunGetPositions(_ run: CTRun, _ range: CFRange,
//   _ buffer: UnsafeMutablePointer<CGPoint>)`
public func CTRunGetPositions(_ run: CTRun, _ range: CFRange, _ buffer: UnsafeMutablePointer<CGPoint>) {}
// coretext/ctrungetattributes(_:): `func CTRunGetAttributes(_ run: CTRun) -> CFDictionary`.
// CFDictionary is NSDictionary's toll-free twin; typed NSDictionary here, as Security's
// stand-in already names a CFDictionary and a file may import both.
public func CTRunGetAttributes(_ run: CTRun) -> NSDictionary { [:] }
// coretext/ctfontcreatepathforglyph(_:_:_:): `func CTFontCreatePathForGlyph(_ font: CTFont,
//   _ glyph: CGGlyph, _ matrix: UnsafePointer<CGAffineTransform>?) -> CGPath?`
public func CTFontCreatePathForGlyph(_ font: CTFont, _ glyph: CGGlyph, _ matrix: UnsafePointer<CGAffineTransform>?) -> CGPath? { nil }
// coretext/kctfontattributename: `let kCTFontAttributeName: CFString` (NSString here, as above).
nonisolated(unsafe) public let kCTFontAttributeName: NSString = "NSFont"
// coretext/ctfontorientation: `enum CTFontOrientation` (raw type UInt32); `case default`, the
// font's native orientation, 0; horizontal 1, vertical 2.
public enum CTFontOrientation: UInt32, @unchecked Sendable {
    case `default` = 0, horizontal = 1, vertical = 2
}
// coretext/ctfontgetboundingrectsforglyphs(_:_:_:_:_:): `func CTFontGetBoundingRectsForGlyphs(
//   _ font: CTFont, _ orientation: CTFontOrientation, _ glyphs: UnsafePointer<CGGlyph>,
//   _ boundingRects: UnsafeMutablePointer<CGRect>?, _ count: CFIndex) -> CGRect`
public func CTFontGetBoundingRectsForGlyphs(_ font: CTFont, _ orientation: CTFontOrientation, _ glyphs: UnsafePointer<CGGlyph>, _ boundingRects: UnsafeMutablePointer<CGRect>?, _ count: CFIndex) -> CGRect { .null }
