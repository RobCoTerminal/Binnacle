// AVFoundation stand-in, added for the harbour's code scanner (H3): only what
// Binnacle/Harbour/CodeScanner.swift uses, with the iOS 26 SDK's signatures
// from developer.apple.com/tutorials/data/documentation/avfoundation/...json,
// read 12 December 2026 and saved at scratchpad/h3/docs3/avfoundation_*.json.
// Bodies are placeholders. The classes are NSObject subclasses and, as the
// docs list them, not Sendable, except AVCaptureVideoPreviewLayer (Sendable).
@_exported import FoundationGaps
@_exported import QuartzCore

// avfoundation/avmediatype (struct, RawRepresentable); avmediatype/video (iOS 4): `static let video: AVMediaType`
public struct AVMediaType: Hashable, RawRepresentable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let video = AVMediaType(rawValue: "vide")
}

// avfoundation/avauthorizationstatus (iOS 7): enum, Int raw values, Sendable
public enum AVAuthorizationStatus: Int, @unchecked Sendable {
    case notDetermined = 0, restricted = 1, denied = 2, authorized = 3
}

// avfoundation/avcapturedevice (iOS 4): `class AVCaptureDevice` : NSObject
open class AVCaptureDevice: NSObject {
    // avcapturedevice/authorizationstatus(for:) (iOS 7):
    //   `class func authorizationStatus(for mediaType: AVMediaType) -> AVAuthorizationStatus`
    open class func authorizationStatus(for mediaType: AVMediaType) -> AVAuthorizationStatus { .notDetermined }
    // avcapturedevice/requestaccess(for:completionhandler:) (iOS 7), its async form:
    //   `class func requestAccess(for mediaType: AVMediaType) async -> Bool`
    open class func requestAccess(for mediaType: AVMediaType) async -> Bool { false }
    // avcapturedevice/default(for:) (iOS 4): `class func `default`(for mediaType: AVMediaType) -> AVCaptureDevice?`
    open class func `default`(for mediaType: AVMediaType) -> AVCaptureDevice? { nil }
}

// avfoundation/avcaptureinput (iOS 4): `class AVCaptureInput` : NSObject
open class AVCaptureInput: NSObject {}

// avfoundation/avcapturedeviceinput (iOS 4): `class AVCaptureDeviceInput` : AVCaptureInput
// avcapturedeviceinput/init(device:): `init(device: AVCaptureDevice) throws`
open class AVCaptureDeviceInput: AVCaptureInput {
    public init(device: AVCaptureDevice) throws { super.init() }
}

// avfoundation/avcaptureoutput (iOS 4): `class AVCaptureOutput` : NSObject
open class AVCaptureOutput: NSObject {}

// avfoundation/avcaptureconnection (iOS 4): `class AVCaptureConnection` : NSObject
open class AVCaptureConnection: NSObject {}

// avfoundation/avcapturesession (iOS 4): `class AVCaptureSession` : NSObject (not Sendable)
open class AVCaptureSession: NSObject {
    public override init() { super.init() }
    // avcapturesession/canaddinput(_:), addinput(_:), canaddoutput(_:), addoutput(_:),
    // startrunning(), stoprunning() (all iOS 4)
    open func canAddInput(_ input: AVCaptureInput) -> Bool { false }
    open func addInput(_ input: AVCaptureInput) {}
    open func canAddOutput(_ output: AVCaptureOutput) -> Bool { false }
    open func addOutput(_ output: AVCaptureOutput) {}
    open func startRunning() {}
    open func stopRunning() {}
    // avcapturesession/beginconfiguration(), commitconfiguration() (iOS 4): `func beginConfiguration()`,
    // `func commitConfiguration()` (added for the H3 review fixes; scratchpad/h3/docs4/avfoundation_*.json)
    open func beginConfiguration() {}
    open func commitConfiguration() {}
}

// avfoundation/avmetadataobject (iOS 6): `class AVMetadataObject` : NSObject
// avmetadataobject/objecttype (iOS 6): `struct ObjectType` (RawRepresentable);
// avmetadataobject/objecttype/qr (iOS 7): `static let qr: AVMetadataObject.ObjectType`
open class AVMetadataObject: NSObject {
    public struct ObjectType: Hashable, RawRepresentable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let qr = ObjectType(rawValue: "org.iso.QRCode")
    }
}

// avfoundation/avmetadatamachinereadablecodeobject (iOS 7): : AVMetadataObject
// avmetadatamachinereadablecodeobject/stringvalue: `var stringValue: String? { get }`
open class AVMetadataMachineReadableCodeObject: AVMetadataObject {
    open var stringValue: String? { nil }
}

// avfoundation/avcapturemetadataoutputobjectsdelegate (iOS 6):
//   `protocol AVCaptureMetadataOutputObjectsDelegate : NSObjectProtocol`
// metadataoutput(_:didoutput:from:): `optional func metadataOutput(_ output: AVCaptureMetadataOutput,
//   didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection)`
// (Optional in Objective-C; here a requirement with a default, which Linux allows.)
public protocol AVCaptureMetadataOutputObjectsDelegate: NSObjectProtocol {
    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection)
}
extension AVCaptureMetadataOutputObjectsDelegate {
    public func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {}
}

// avfoundation/avcapturemetadataoutput (iOS 6): `class AVCaptureMetadataOutput` : AVCaptureOutput
open class AVCaptureMetadataOutput: AVCaptureOutput {
    public override init() { super.init() }
    // setmetadataobjectsdelegate(_:queue:): `func setMetadataObjectsDelegate(
    //   _ objectsDelegate: (any AVCaptureMetadataOutputObjectsDelegate)?, queue objectsCallbackQueue: dispatch_queue_t?)`
    // (dispatch_queue_t is DispatchQueue in Swift)
    open func setMetadataObjectsDelegate(_ objectsDelegate: (any AVCaptureMetadataOutputObjectsDelegate)?, queue objectsCallbackQueue: DispatchQueue?) {}
    // metadataobjecttypes: `var metadataObjectTypes: [AVMetadataObject.ObjectType]! { get set }`
    open var metadataObjectTypes: [AVMetadataObject.ObjectType]! = []
}

// avfoundation/avlayervideogravity (struct, RawRepresentable);
// avlayervideogravity/resizeaspectfill (iOS 4): `static let resizeAspectFill: AVLayerVideoGravity`
public struct AVLayerVideoGravity: Hashable, RawRepresentable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let resizeAspectFill = AVLayerVideoGravity(rawValue: "AVLayerVideoGravityResizeAspectFill")
}

// avfoundation/avcapturevideopreviewlayer (iOS 4): `class AVCaptureVideoPreviewLayer` : CALayer, Sendable
// session: `var session: AVCaptureSession? { get set }`; videogravity: `var videoGravity: AVLayerVideoGravity { get set }`
open class AVCaptureVideoPreviewLayer: CALayer, @unchecked Sendable {
    open var session: AVCaptureSession?
    open var videoGravity: AVLayerVideoGravity = .resizeAspectFill
}
