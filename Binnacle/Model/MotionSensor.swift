import CoreMotion
import BinnacleCore

/// How the phone is held and turning, from Core Motion's fused device motion.
/// Updates run without a handler: the instrument reads the latest sample once
/// a frame from its display link, so nothing crosses threads. Apple asks for
/// one motion manager per app, so there's one shared sensor.
@MainActor
final class MotionSensor {
    /// One sample, in device space (x right, y toward the top, z out of the glass).
    struct Reading: Sendable {
        /// Points down; a phone lying face-up reads (0, 0, −1).
        var gravity: Vector3
        /// Radians per second about the phone's own axes.
        var rotationRate: Vector3
        /// Degrees clockwise from north, when the reference frame knows where north is.
        var heading: Double?
        /// The heading is from true north; otherwise it's magnetic.
        var isTrueNorth: Bool
        /// The hand's push on the phone, gravity taken out, in g: from the
        /// same sample, for the riding light's stand view (`HarbourStand`).
        var userAcceleration = Vector3(0, 0, 0)
    }

    static let shared = MotionSensor()

    private let manager = CMMotionManager()
    /// The reference frame updates are running in; nil while stopped.
    private var frame: CMAttitudeReferenceFrame?
    /// Whether the running frame was asked to be true north.
    private var askedForTrueNorth = false
    private var interval: TimeInterval = 1.0 / 100
    /// Whether `reading` carries user acceleration: only while the riding
    /// light's stand detector runs (`InstrumentDriver.standArmed`), so no frame
    /// reads it before then.
    var wantsAcceleration = false

    /// The running frame turns magnetic north into true north itself.
    var knowsTrueNorth: Bool { frame == .xTrueNorthZVertical }

    private init() {
        // The app shows its own hint ("swing the compass") instead of the system's.
        manager.showsDeviceMovementDisplay = false
        manager.deviceMotionUpdateInterval = interval
    }

    /// Starts updates, or restarts them in a new reference frame if the wanted
    /// one has changed. Cheap enough to call every frame.
    /// - Parameter trueNorth: Location is authorised, so Core Motion can turn
    ///   magnetic north into true north itself.
    func start(trueNorth: Bool) {
        if frame != nil, trueNorth == askedForTrueNorth { return }
        guard manager.isDeviceMotionAvailable else { return }
        askedForTrueNorth = trueNorth
        let wanted = Self.referenceFrame(trueNorth: trueNorth)
        if let frame, frame == wanted { return }
        if frame != nil { manager.stopDeviceMotionUpdates() }
        manager.startDeviceMotionUpdates(using: wanted)
        frame = wanted
    }

    /// The phone has the sensors for device motion (the Simulator doesn't).
    var isAvailable: Bool { manager.isDeviceMotionAvailable }

    func stop() {
        guard frame != nil else { return }
        manager.stopDeviceMotionUpdates()
        frame = nil
    }

    /// A hundred samples a second while the card moves; thirty when it rests,
    /// which is plenty to notice it being picked up and saves power; ten while
    /// the riding light's stand view shows, the phone lying still on a table
    /// (a default, to measure on a phone).
    func setResting(_ resting: Bool, stand: Bool = false) {
        let wanted: TimeInterval = stand ? 1.0 / 10 : resting ? 1.0 / 30 : 1.0 / 100
        guard wanted != interval else { return }
        interval = wanted
        manager.deviceMotionUpdateInterval = wanted
    }

    /// The latest sample, or nil while stopped or before the first one arrives
    /// (and always in the Simulator, which has no motion sensors).
    var reading: Reading? {
        guard let frame, let motion = manager.deviceMotion else { return nil }
        let isTrueNorth = frame == .xTrueNorthZVertical
        let knowsNorth = isTrueNorth || frame == .xMagneticNorthZVertical
        let heading = motion.heading
        let g = motion.gravity
        let w = motion.rotationRate
        var reading = Reading(
            gravity: Vector3(g.x, g.y, g.z),
            rotationRate: Vector3(w.x, w.y, w.z),
            heading: knowsNorth && heading >= 0 ? heading : nil,
            isTrueNorth: isTrueNorth
        )
        if wantsAcceleration {
            let a = motion.userAcceleration
            reading.userAcceleration = Vector3(a.x, a.y, a.z)
        }
        return reading
    }

    /// True north needs a position; magnetic north needs a magnetometer. Without
    /// either, the frame still keeps z vertical, so the tilt and the light work.
    private static func referenceFrame(trueNorth: Bool) -> CMAttitudeReferenceFrame {
        let available = CMMotionManager.availableAttitudeReferenceFrames()
        if trueNorth, available.contains(.xTrueNorthZVertical) { return .xTrueNorthZVertical }
        if available.contains(.xMagneticNorthZVertical) { return .xMagneticNorthZVertical }
        return .xArbitraryCorrectedZVertical
    }
}
