// CoreMotion stand-in (developer.apple.com/documentation/coremotion/...).
@_exported import FoundationGaps

// coremotion/cmattitudereferenceframe: OptionSet, Sendable
public struct CMAttitudeReferenceFrame: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static var xArbitraryZVertical: CMAttitudeReferenceFrame { .init(rawValue: 1) }
    public static var xArbitraryCorrectedZVertical: CMAttitudeReferenceFrame { .init(rawValue: 2) }
    public static var xMagneticNorthZVertical: CMAttitudeReferenceFrame { .init(rawValue: 4) }
    public static var xTrueNorthZVertical: CMAttitudeReferenceFrame { .init(rawValue: 8) }
}

// coremotion/cmacceleration, cmrotationrate: C structs of Double (BitwiseSendable)
public struct CMAcceleration: Sendable {
    public var x: Double, y: Double, z: Double
    public init() { x = 0; y = 0; z = 0 }
    public init(x: Double, y: Double, z: Double) { self.x = x; self.y = y; self.z = z }
}
public struct CMRotationRate: Sendable {
    public var x: Double, y: Double, z: Double
    public init() { x = 0; y = 0; z = 0 }
    public init(x: Double, y: Double, z: Double) { self.x = x; self.y = y; self.z = z }
}

// coremotion/cmlogitem, cmdevicemotion: classes, not Sendable
open class CMLogItem: NSObject {
    open var timestamp: TimeInterval { 0 }
}
open class CMDeviceMotion: CMLogItem {
    open var gravity: CMAcceleration { CMAcceleration() }
    open var userAcceleration: CMAcceleration { CMAcceleration() }
    open var rotationRate: CMRotationRate { CMRotationRate() }
    open var heading: Double { 0 }
}

// coremotion/cmmotionmanager: class, not Sendable
open class CMMotionManager: NSObject {
    public override init() { super.init() }
    open var deviceMotionUpdateInterval: TimeInterval = 0.01
    open var isDeviceMotionAvailable: Bool { false }
    open var isDeviceMotionActive: Bool { false }
    open var showsDeviceMovementDisplay: Bool = false
    open var deviceMotion: CMDeviceMotion? { nil }
    open var attitudeReferenceFrame: CMAttitudeReferenceFrame { [] }
    open class func availableAttitudeReferenceFrames() -> CMAttitudeReferenceFrame { [] }
    open func startDeviceMotionUpdates() {}
    open func startDeviceMotionUpdates(using referenceFrame: CMAttitudeReferenceFrame) {}
    open func stopDeviceMotionUpdates() {}
}
