// Core Image stand-in, added for the harbour's bring-aboard code (H3): only
// what Binnacle/Harbour/InviteCode.swift uses, with the iOS 26 SDK's
// signatures from developer.apple.com/tutorials/data/documentation/coreimage/...json,
// read 12 December 2026 and saved at scratchpad/h3/docs3/coreimage_*.json.
// In the SDK `qrCodeGenerator()` and `CIQRCodeGenerator` come with
// `import CoreImage.CIFilterBuiltins`, a Clang submodule; check.sh turns that
// import into `import CoreImage` for this Swift stand-in (line kept).
@_exported import FoundationGaps

// coreimage/ciimage (iOS 5): `class CIImage` : NSObject, Sendable
// ciimage/extent: `var extent: CGRect { get }`; transformed(by:): `func transformed(by matrix: CGAffineTransform) -> CIImage`
open class CIImage: NSObject, @unchecked Sendable {
    open var extent: CGRect { .zero }
    open func transformed(by matrix: CGAffineTransform) -> CIImage { self }
}

// coreimage/cifilterprotocol (an Objective-C protocol, so class-bound);
// cifilterprotocol/outputimage (iOS 5): `var outputImage: CIImage? { get }`
public protocol CIFilterProtocol: NSObjectProtocol {
    var outputImage: CIImage? { get }
}

// coreimage/cifilter-swift.class (iOS 5): `class CIFilter` : NSObject
open class CIFilter: NSObject {
    open var outputImage: CIImage? { nil }
}

// coreimage/ciqrcodegenerator: `protocol CIQRCodeGenerator : CIFilterProtocol`
// message (iOS 8): `var message: Data { get set }`; correctionlevel: `var correctionLevel: String { get set }`
public protocol CIQRCodeGenerator: CIFilterProtocol {
    var message: Data { get set }
    var correctionLevel: String { get set }
}

// coreimage/cifilter-swift.class/qrcodegenerator() (iOS 13):
//   `class func qrCodeGenerator() -> any CIFilter & CIQRCodeGenerator`
extension CIFilter {
    public class func qrCodeGenerator() -> any CIFilter & CIQRCodeGenerator { _QRCodeGenerator() }
}
private final class _QRCodeGenerator: CIFilter, CIQRCodeGenerator {
    var message = Data()
    var correctionLevel = "M"
}

// coreimage/cicontext (iOS 5): `class CIContext` : NSObject, Sendable
// cicontext/init() (iOS 5): `init()`; createcgimage(_:from:): `func createCGImage(_ image: CIImage, from fromRect: CGRect) -> CGImage?`
open class CIContext: NSObject, @unchecked Sendable {
    public override init() { super.init() }
    open func createCGImage(_ image: CIImage, from fromRect: CGRect) -> CGImage? { nil }
}

// Added for the code's colours (H3 review fixes, 12 December 2026), from
// developer.apple.com/tutorials/data/documentation/coreimage/...json saved at
// scratchpad/h3/docs4/:
// cicolor (iOS 5): `class CIColor` : NSObject, Sendable (coreimage_cicolor.json)
// cicolor/init(red:green:blue:) (iOS 5): `convenience init(red: CGFloat, green: CGFloat, blue: CGFloat)`
open class CIColor: NSObject, @unchecked Sendable {
    public override init() { super.init() }
    public convenience init(red: CGFloat, green: CGFloat, blue: CGFloat) { self.init() }
}

// cifalsecolor: `protocol CIFalseColor : CIFilterProtocol`
// inputimage (iOS 5): `var inputImage: CIImage? { get set }`
// color0, color1 (iOS 5): `var color0: CIColor { get set }`, `var color1: CIColor { get set }`
public protocol CIFalseColor: CIFilterProtocol {
    var inputImage: CIImage? { get set }
    var color0: CIColor { get set }
    var color1: CIColor { get set }
}

// cifilter-swift.class/falsecolor() (iOS 13): `class func falseColor() -> any CIFilter & CIFalseColor`
extension CIFilter {
    public class func falseColor() -> any CIFilter & CIFalseColor { _FalseColor() }
}
private final class _FalseColor: CIFilter, CIFalseColor {
    var inputImage: CIImage?
    var color0 = CIColor()
    var color1 = CIColor()
}
