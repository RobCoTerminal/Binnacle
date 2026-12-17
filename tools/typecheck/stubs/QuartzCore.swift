// QuartzCore stand-in (developer.apple.com/documentation/quartzcore/...).
@_exported import FoundationGaps

public typealias CFTimeInterval = Double

// quartzcore/cacurrentmediatime()
public func CACurrentMediaTime() -> CFTimeInterval { 0 }

// quartzcore/caframeraterange: struct, Sendable; init(minimum: Float, maximum: Float, preferred: Float? = nil)
public struct CAFrameRateRange: Equatable, Sendable {
    public var minimum: Float
    public var maximum: Float
    public var preferred: Float?
    public init(minimum: Float, maximum: Float, preferred: Float? = nil) { self.minimum = minimum; self.maximum = maximum; self.preferred = preferred }
    public static let `default` = CAFrameRateRange(minimum: 0, maximum: 0)
}

// --- Added for the harbour, H3 (backup: QuartzCore.swift.before-h3). ---
// quartzcore/calayer (iOS 2): `class CALayer` : NSObject (not Sendable),
// saved at scratchpad/h3/docs3/quartzcore_calayer.json.
open class CALayer: NSObject {
    public override init() { super.init() }
}

// quartzcore/cadisplaylink: `class CADisplayLink` (not Sendable, not @MainActor)
open class CADisplayLink: NSObject {
    public init(target: Any, selector sel: Selector) {}
    open func add(to runloop: RunLoop, forMode mode: RunLoop.Mode) {}
    open func remove(from runloop: RunLoop, forMode mode: RunLoop.Mode) {}
    open func invalidate() {}
    open var timestamp: CFTimeInterval { 0 }
    open var duration: CFTimeInterval { 0 }
    open var targetTimestamp: CFTimeInterval { 0 }
    open var isPaused: Bool = false
    open var preferredFrameRateRange: CAFrameRateRange = .default
}
