// Darwin Foundation (and the CoreGraphics / ObjectiveC types it re-exports)
// that swift-corelibs-foundation on Linux lacks. Implicitly imported into every
// app file by check.sh (-import-module), the way Foundation brings these on iOS.
// Signatures from developer.apple.com (iOS 26 SDK docs).
@_exported import Foundation
@_exported import FoundationNetworking   // URLRequest, URLSession, HTTPURLResponse live in Foundation on Darwin

// foundation/processinfo/thermalstate-swift.enum, ...-swift.property, islowpowermodeenabled
extension ProcessInfo {
    public enum ThermalState: Int, @unchecked Sendable {
        case nominal = 0, fair = 1, serious = 2, critical = 3
    }
    public var thermalState: ProcessInfo.ThermalState { .nominal }
    public var isLowPowerModeEnabled: Bool { false }
}

// CoreGraphics (re-exported by Foundation/UIKit/SwiftUI on iOS)
public struct CGAffineTransform: Equatable, Sendable {
    public var a: CGFloat, b: CGFloat, c: CGFloat, d: CGFloat, tx: CGFloat, ty: CGFloat
    public init() { a = 1; b = 0; c = 0; d = 1; tx = 0; ty = 0 }
    public init(a: CGFloat, b: CGFloat, c: CGFloat, d: CGFloat, tx: CGFloat, ty: CGFloat) { self.a = a; self.b = b; self.c = c; self.d = d; self.tx = tx; self.ty = ty }
    public init(translationX tx: CGFloat, y ty: CGFloat) { self.init(a: 1, b: 0, c: 0, d: 1, tx: tx, ty: ty) }
    public init(rotationAngle angle: CGFloat) { self.init() }
    public init(scaleX sx: CGFloat, y sy: CGFloat) { self.init() }
    public static var identity: CGAffineTransform { CGAffineTransform() }
    public func rotated(by angle: CGFloat) -> CGAffineTransform { self }
    public func translatedBy(x tx: CGFloat, y ty: CGFloat) -> CGAffineTransform { self }
    public func scaledBy(x sx: CGFloat, y sy: CGFloat) -> CGAffineTransform { self }
    /// CoreGraphics: `func concatenating(_ t2: CGAffineTransform) -> CGAffineTransform`
    public func concatenating(_ t2: CGAffineTransform) -> CGAffineTransform { self }
}
/// CoreGraphics: `func applying(_ t: CGAffineTransform) -> CGPoint`
extension CGPoint {
    public func applying(_ t: CGAffineTransform) -> CGPoint { self }
}
// --- Added for the harbour, H3. ---
// coregraphics/cgimage: `class CGImage`, Equatable, Hashable, Sendable (a Core
// Foundation type).
public final class CGImage: Hashable, @unchecked Sendable {
    public static func == (a: CGImage, b: CGImage) -> Bool { a === b }
    public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
    // --- Added for the UI tests' measured contrast (18 Dec 2026). ---
    // coregraphics/cgimage/width, height: `var width: Int { get }`, `var height: Int { get }`
    public var width: Int { 0 }
    public var height: Int { 0 }
    // coregraphics/cgimage/cropping(to:): `func cropping(to rect: CGRect) -> CGImage?`
    public func cropping(to rect: CGRect) -> CGImage? { nil }
}
// coregraphics/cgcolorspace: `class CGColorSpace` (a Core Foundation type, Sendable), and
// coregraphics/cgcolorspacecreatedevicergb(): `func CGColorSpaceCreateDeviceRGB() -> CGColorSpace`
public final class CGColorSpace: @unchecked Sendable {}
public func CGColorSpaceCreateDeviceRGB() -> CGColorSpace { CGColorSpace() }
// coregraphics/cgimagealphainfo: `enum CGImageAlphaInfo: UInt32` (none 0, premultipliedLast 1,
// premultipliedFirst 2, last 3, first 4, noneSkipLast 5, noneSkipFirst 6, alphaOnly 7)
public enum CGImageAlphaInfo: UInt32, @unchecked Sendable {
    case none = 0, premultipliedLast, premultipliedFirst, last, first, noneSkipLast, noneSkipFirst, alphaOnly
}
// coregraphics/cgcontext: `class CGContext`;
// init(data:width:height:bitsPerComponent:bytesPerRow:space:bitmapInfo:):
// `init?(data: UnsafeMutableRawPointer?, width: Int, height: Int, bitsPerComponent: Int,
//  bytesPerRow: Int, space: CGColorSpace, bitmapInfo: UInt32)`;
// draw(_:in:byTiling:): `func draw(_ image: CGImage, in rect: CGRect, byTiling: Bool = false)`
public final class CGContext {
    public init?(data: UnsafeMutableRawPointer?, width: Int, height: Int, bitsPerComponent: Int, bytesPerRow: Int, space: CGColorSpace, bitmapInfo: UInt32) { return nil }
    public func draw(_ image: CGImage, in rect: CGRect, byTiling: Bool = false) {}
}
public enum CGLineCap: Int32, @unchecked Sendable { case butt = 0, round = 1, square = 2 }
public enum CGLineJoin: Int32, @unchecked Sendable { case miter = 0, round = 1, bevel = 2 }

// ObjectiveC.Selector: init(_ str: String). `#selector(...)` is rewritten by
// check.sh to `_harnessSelector(...)`, which checks the method reference exists.
public struct Selector: Hashable, Sendable {
    public init(_ str: String) {}
}
public func _harnessSelector<T>(_ method: T) -> Selector { Selector("") }

// objectivec/autoreleasepool(invoking:) (iOS 1.0):
// `func autoreleasepool<E, Result>(invoking body: () throws(E) -> Result) throws(E) -> Result where E : Error, Result : ~Copyable`
public func autoreleasepool<E, Result>(invoking body: () throws(E) -> Result) throws(E) -> Result where E: Error, Result: ~Copyable { try body() }

// --- Added for the type specimen's fixes. ---
// foundation/bundle/urls(forresourceswithextension:subdirectory:) (iOS 4.0):
// `func urls(forResourcesWithExtension ext: String?, subdirectory subpath: String?) -> [URL]?`
// swift-corelibs-foundation's returns [NSURL]?; this is Darwin's, chosen where [URL] is asked for.
extension Bundle {
    public func urls(forResourcesWithExtension ext: String?, subdirectory subpath: String?) -> [URL]? { nil }
}

// --- Added for the UI tests' type-check. ---
// foundation/nspredicate/init(format:_:) (iOS 8.0):
// `convenience init(format predicateFormat: String, _ args: any CVarArg...)`
// swift-corelibs-foundation marks it unavailable ("Predicate strings and key-value coding are
// not supported"), so check.sh rewrites `NSPredicate(format:` to `_harnessPredicate(format:`,
// which takes Darwin's arguments and returns an NSPredicate.
public func _harnessPredicate(format predicateFormat: String, _ args: any CVarArg...) -> NSPredicate {
    NSPredicate(value: true)
}

// --- Added for the share cards (18 Dec 2026). ---
// foundation/nsmutableattributedstring: `class NSMutableAttributedString` (iOS 3.2), an
// Objective-C class that keeps NSObject's `init()` on Darwin, so
// `NSMutableAttributedString()` is an empty string there; swift-corelibs-foundation's
// has only `init(string:)` and its siblings.
extension NSMutableAttributedString {
    public convenience init() { self.init(string: "") }
}
// --- Added for the share cards' placement by each glyph's drawn ink (18 Dec 2026). ---
// corefoundation/cfindex: `typealias CFIndex = Int`.
public typealias CFIndex = Int
// corefoundation/cfrange: `struct CFRange`, with `init(location: CFIndex, length: CFIndex)`.
public struct CFRange: Sendable {
    public var location: CFIndex
    public var length: CFIndex
    public init(location: CFIndex, length: CFIndex) { self.location = location; self.length = length }
}
// coregraphics/cgglyph: `typealias CGGlyph = CGFontIndex`; coregraphics/cgfontindex:
// `typealias CGFontIndex = UInt16`.
public typealias CGFontIndex = UInt16
public typealias CGGlyph = CGFontIndex
// coregraphics/cgpath: `class CGPath` (a Core Foundation type; Equatable, Hashable, not
// Sendable); coregraphics/cgpath/boundingboxofpath: `var boundingBoxOfPath: CGRect { get }`,
// the smallest rectangle round the path's points, not its curves' control points.
public final class CGPath {
    public var boundingBoxOfPath: CGRect { .null }
}
