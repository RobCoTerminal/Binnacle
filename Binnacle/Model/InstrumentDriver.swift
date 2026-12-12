import Foundation
import Observation
import QuartzCore
import BinnacleCore

/// The heading under the lubber line, as north mode's plate and answer line read it.
struct LubberReading: Equatable {
    /// Whole degrees, 0…359.
    var degrees: Int
    /// One of the 32 points, held across an edge by `CompassPoint.Reader`.
    var point: String
    /// True north (the demo, Core Motion's true north, or magnetic plus the
    /// declination), otherwise magnetic.
    var isTrue: Bool
}

/// Runs the compass as a physical object. Once a display frame it reads the
/// sensors (or the demo's sway), works out the light from the real sky, steps
/// the instrument and publishes the pose to draw. One driver serves the app:
/// the onboarding compass and the compass screen share it, so the card settles
/// once, when it first appears.
@MainActor
@Observable
final class InstrumentDriver {
    /// The frame to draw. Changes up to 120 times a second; only small leaf views read it.
    private(set) var pose: Instrument.Pose = .still(card: 0, pointer: nil)
    /// The same light, smoothed over about a second and published at most ten times a
    /// second, for large flat things (the wool background).
    private(set) var room: SurfaceLight = .studio
    /// The pose's light for the nameplate, unsmoothed but republished only when
    /// it visibly changes, so the plate's sheen keeps up with the compass's
    /// without the plate being redrawn for every tremor of the hand.
    private(set) var plate: SurfaceLight = .studio
    /// The card under the lubber line, in whole degrees: not the raw sensor,
    /// so it reads what the compass shows. Republished only when it changes,
    /// and at most ten times a second; only north mode's small views read it.
    private(set) var lubber: LubberReading?

    /// Reduce Motion: no overshoot, rocking or parallax, and the light follows
    /// only the resting pose. Set by the screens.
    @ObservationIgnored var calm = false

    /// The riding light's stand view (docs/social.md): set by the harbour
    /// while the light is up, the compass is on screen and the scene is
    /// active. Until then the only stand work a frame does is reading this.
    @ObservationIgnored var standArmed = false {
        didSet {
            // The hand's push is read only while the detector runs.
            if standArmed != oldValue { MotionSensor.shared.wantsAcceleration = standArmed }
            guard !standArmed, oldValue else { return }
            stand = HarbourStand()
            standShowing = false
        }
    }
    /// Told when the phone has lain face up and still for 3 s, and when it's
    /// lifted: the harbour shows the stand view and keeps the screen awake.
    @ObservationIgnored var onStandChanged: ((Bool) -> Void)?
    @ObservationIgnored private var stand = HarbourStand()
    /// The stand view shows: the lamp is turned up and the pace is the stand's.
    @ObservationIgnored private var standShowing = false

    /// How weathered the compass is. An old one has a small bubble under its glass.
    var patina: Double {
        get { patinaLevel }
        set {
            patinaLevel = newValue
            instrument.tuning.bubbleRadius = Instrument.bubbleRadius(patina: newValue)
        }
    }

    /// How far off north a new card starts, degrees, as if just picked up.
    private static let startingSwing = 24.0

    @ObservationIgnored private var patinaLevel = 0.0
    @ObservationIgnored private var instrument = Instrument(startingSwing: InstrumentDriver.startingSwing)
    /// The instrument has taken its first step. Until then it can wait for the
    /// phone's grip to be known (see `waitsForMotion(at:demo:)`).
    @ObservationIgnored private var hasStepped = false
    @ObservationIgnored private var waitingSince: CFTimeInterval?
    @ObservationIgnored private weak var model: AppModel?
    @ObservationIgnored private var fixedBearing: Double?
    private let haptics: Haptics

    // The display link and its pace.
    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var lastTime: CFTimeInterval?
    @ObservationIgnored private var pace: Pace?
    @ObservationIgnored private var throttled = false
    @ObservationIgnored private var throttleCheckedAt: CFTimeInterval?
    // Since when the instrument has been at rest, or steady; the last step's pose.
    @ObservationIgnored private var restingSince: CFTimeInterval?
    @ObservationIgnored private var steadySince: CFTimeInterval?
    @ObservationIgnored private var lastStep: Instrument.Pose?

    // The light: the sky's, worked out every 15 s, and the light the eye has adapted to.
    @ObservationIgnored private var sky: Lighting?
    @ObservationIgnored private var skyWorkedOutAt: CFTimeInterval?
    @ObservationIgnored private var lighting: Lighting?
    @ObservationIgnored private var roomLight: SurfaceLight?
    @ObservationIgnored private var roomPublishedAt: CFTimeInterval?
    @ObservationIgnored private var pointReader = CompassPoint.Reader()
    @ObservationIgnored private var lubberPublishedAt: CFTimeInterval?

    /// The last gravity Core Motion gave, held through the moments it has none
    /// (just after starting, or while changing reference frame), so the light
    /// doesn't flick to lying flat and back.
    @ObservationIgnored private var heldGravity: Vector3?

    @ObservationIgnored private var tourStart: CFTimeInterval?
    @ObservationIgnored private var tourStep = 0

    init() {
        haptics = Haptics()
    }

    /// What to point at. `model == nil` (onboarding) uses `fixedBearing` and no position.
    func attach(model: AppModel?, fixedBearing: Double? = nil) {
        self.model = model
        self.fixedBearing = fixedBearing
    }

    /// Sensors and display link on. Calling it again does nothing.
    func start() {
        guard link == nil else { return }
        let now = CACurrentMediaTime()
        if tourStart == nil { tourStart = now }
        pace = nil
        lastTime = nil
        restingSince = nil
        steadySince = nil
        lastStep = nil
        waitingSince = nil
        // The display link's clock stops while the phone sleeps, so a cached sky
        // may be hours old: work it out afresh, and let the eye take the present
        // light at once rather than adapt from the old one.
        skyWorkedOutAt = nil
        lighting = nil
        roomLight = nil
        // One step now, so the first frame drawn already shows this pose and light.
        advance(to: now)
        let link = CADisplayLink(target: FrameTarget(driver: self), selector: #selector(FrameTarget.tick(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    /// Sensors and display link off. Calling it again does nothing.
    func stop() {
        link?.invalidate()
        link = nil
        pace = nil
        lastTime = nil
        MotionSensor.shared.stop()
    }

    /// A tap on the glass at `point`: device space, fractions of the glass's radius.
    func knock(at point: Vector2) {
        instrument.knock(at: point)
        haptics.knock()
    }

    // MARK: Frames

    /// One display frame at `time` (the display link's clock).
    fileprivate func advance(to time: CFTimeInterval) {
        let dt = lastTime.map { max(0, time - $0) } ?? 0
        lastTime = time
        let model = self.model
        let demo = model?.isDemo ?? false
        if demo { runTour(at: time, model: model) }

        // The bowl, which is the phone: which way it faces, how it's held, how it's turning.
        var heading = 0.0
        var headingIsTrue = false
        var gravity: Vector3?
        var rotation: Vector3?
        var shake = 0.0
        if demo {
            MotionSensor.shared.stop()
            let t = Demo.clock
            heading = Demo.heading(at: t)
            headingIsTrue = true
            gravity = Demo.gravity(at: t)
        } else {
            let motion = MotionSensor.shared
            motion.start(trueNorth: model?.access == .granted)
            let reading = motion.reading
            if let reading {
                heldGravity = reading.gravity
                rotation = reading.rotationRate
                if standArmed { shake = reading.userAcceleration.length }
            }
            gravity = heldGravity
            if let reading, let north = reading.heading {
                heading = reading.isTrueNorth ? north : Geo.normalize(north + (model?.declination ?? 0))
                headingIsTrue = reading.isTrueNorth || model?.declination != nil
            } else if let north = model?.heading {
                heading = north
                headingIsTrue = model?.declination != nil
            }
        }

        // The chosen pub's true bearing, or north in north mode: the same spring either way.
        let bearing: Double?
        if let model {
            bearing = model.pointerBearing
        } else {
            bearing = fixedBearing
        }

        // The stand view: comparisons only (`HarbourStand.feed`), and only
        // while the harbour has armed it.
        if standArmed, let gravity {
            let showing = stand.feed(gravity: gravity, shake: shake, at: Date(timeIntervalSinceReferenceDate: time),
                                     ridingLightUp: true, sceneActive: true)
            if showing != standShowing {
                standShowing = showing
                onStandChanged?(showing)
            }
        }

        // Eyes adapt: a second to a darker light, half a second to a brighter one.
        var target = skyLighting(at: time, model: model)
        // The stand view turns the binnacle lamp up, so the compass glows on
        // the table; the eye's adaptation is how it rises.
        if standShowing { target.lamp = max(target.lamp, HarbourStand.lampLevel) }
        let lit: Lighting
        if let current = lighting {
            let tau = Self.brightness(target) < Self.brightness(current) ? 1.0 : 0.5
            var adapted = current.mixed(with: target, 1 - exp(-dt / tau))
            // The phase is a fact about the sky, not something the eye blends.
            adapted.phase = target.phase
            lit = adapted
        } else {
            lit = target
        }
        lighting = lit

        let next: Instrument.Pose
        let waiting = waitsForMotion(at: time, demo: demo)
        if waiting {
            // The card as it starts, before its first step.
            next = .still(card: Self.startingSwing - heading, pointer: bearing, lighting: lit)
        } else {
            let input = Instrument.Input(
                heading: heading,
                gravity: gravity,
                rotationRate: rotation,
                bearing: bearing,
                lighting: lit,
                calm: calm
            )
            next = instrument.step(input, dt: dt)
            hasStepped = true
        }
        if next.isVisiblyDifferent(from: pose) { pose = next }
        if model != nil { readLubber(card: next.card, isTrue: headingIsTrue, at: time) }

        // The nameplate is lit frame by frame, but redrawn only for a visible change.
        let surface = SurfaceLight(pose: next)
        if surface.isVisiblyDifferent(from: plate) { plate = surface }

        // The room changes slowly and is large, so it's smoothed and published sparingly.
        let smoothed = roomLight.map { $0.mixed(toward: surface, 1 - exp(-dt / 1.0)) } ?? surface
        roomLight = smoothed
        let due = roomPublishedAt.map { time - $0 >= 0.1 } ?? true
        if due, smoothed.isVisiblyDifferent(from: room) {
            room = smoothed
            roomPublishedAt = time
        }

        let steady = !waiting && lastStep.map { Self.isSteady(next, after: $0, dt: dt) } == true
        lastStep = waiting ? nil : next
        setPace(atRest: !waiting && instrument.isAtRest, steady: steady, at: time, sensing: !demo)
    }

    /// The card under the lubber line, published when it changes, at most ten times a second.
    private func readLubber(card: Double, isTrue: Bool, at time: CFTimeInterval) {
        if let at = lubberPublishedAt, time - at < 0.1, lubber != nil { return }
        let reading = LubberReading(
            degrees: CompassPoint.lubber(card: card),
            point: pointReader.read(Geo.normalize(-card)),
            isTrue: isTrue
        )
        guard reading != lubber else { return }
        lubber = reading
        lubberPublishedAt = time
    }

    /// Before Core Motion's first sample the phone's grip isn't known, and
    /// stepping the instrument then would take a phone lying flat as its resting
    /// grip: once the real grip arrived, the card, the glint and the floor would
    /// slide for seconds while the resting pose caught up. So a new instrument
    /// waits up to half a second for that sample, showing the card as it starts.
    /// Without motion sensors (the Simulator), or in the demo, it doesn't wait.
    private func waitsForMotion(at time: CFTimeInterval, demo: Bool) -> Bool {
        guard !hasStepped, !demo, heldGravity == nil, MotionSensor.shared.isAvailable else { return false }
        let since = waitingSince ?? time
        waitingSince = since
        return time - since < 0.5
    }

    /// The light of the sky over the compass, worked out every 15 s, or at once
    /// when a position first arrives. Without a position, the studio light.
    private func skyLighting(at time: CFTimeInterval, model: AppModel?) -> Lighting {
        let demo = model?.isDemo ?? false
        let place: Coordinate? = demo ? Demo.here : model?.coordinate
        guard let place else {
            sky = nil
            return .studio
        }
        if let sky, let at = skyWorkedOutAt, time - at < 15 { return sky }
        let date = (demo || LaunchOptions.sky != nil) ? Demo.skyDate(LaunchOptions.sky) : Date()
        let fresh = Lighting.sky(at: date, coordinate: place)
        sky = fresh
        skyWorkedOutAt = time
        return fresh
    }

    /// How bright a light looks overall, to tell whether the eye is adapting up or down.
    private static func brightness(_ l: Lighting) -> Double {
        l.keyIntensity * l.keyColor.luma * 0.6 + l.ambient.luma + l.lamp * 0.25
    }

    /// Full rate while anything moves fast; 60 while it only drifts; a slow
    /// pace, and slower sensors, once the instrument is still. Low Power Mode
    /// or a hot phone caps it at 60. Rest and steadiness count only once they
    /// have lasted a moment, and end at once, so noise at a threshold doesn't
    /// flip the pace (and the sensors' rate) from frame to frame.
    private func setPace(atRest: Bool, steady: Bool, at time: CFTimeInterval, sensing: Bool) {
        let resting = Self.held(atRest, since: &restingSince, for: 0.75, at: time)
        let drifting = Self.held(steady, since: &steadySince, for: 0.3, at: time)
        if sensing { MotionSensor.shared.setResting(resting, stand: standShowing) }
        if throttleCheckedAt.map({ time - $0 >= 1 }) ?? true {
            let info = ProcessInfo.processInfo
            let heat = info.thermalState
            throttled = info.isLowPowerModeEnabled || heat == .serious || heat == .critical
            throttleCheckedAt = time
        }
        let wanted: Pace
        if standShowing {
            wanted = .stand
        } else if resting {
            wanted = .resting
        } else if throttled {
            wanted = .capped
        } else {
            wanted = drifting ? .steady : .moving
        }
        guard let link, wanted != pace else { return }
        link.preferredFrameRateRange = wanted.range
        pace = wanted
    }

    /// True once `condition` has held for `hold` seconds; false as soon as it lapses.
    private static func held(_ condition: Bool, since start: inout CFTimeInterval?, for hold: Double, at time: CFTimeInterval) -> Bool {
        guard condition else {
            start = nil
            return false
        }
        let since = start ?? time
        start = since
        return time - since >= hold
    }

    /// Held in the hand the instrument is never quite at rest, but while the
    /// card and the pointer turn by less than 3° a second, the card hardly
    /// rocks and the bubble has settled, 60 frames a second show it as
    /// smoothly as 120.
    private static func isSteady(_ pose: Instrument.Pose, after last: Instrument.Pose, dt: Double) -> Bool {
        guard dt > 0 else { return false }
        let pointerTurn: Double
        switch (pose.pointer, last.pointer) {
        case let (now?, before?): pointerTurn = abs(now - before) / dt
        case (nil, nil): pointerTurn = 0
        default: return false
        }
        let cardTurn = abs(pose.card - last.card) / dt
        let bubbleSpeed = (pose.bubble - last.bubble).length / dt
        return cardTurn < 3 && pointerTurn < 3
            && pose.cardTilt.length < 0.05
            && bubbleSpeed < 0.01
    }

    // MARK: The tour

    private enum TourMove {
        case knock(Vector2)
        case cycle(Int)
        case board(Bool)
        case needle(NeedleMode)
    }

    /// `-tour`, for the CI video: two knocks and two changes of pub, then the
    /// board opens and the needle is thrown to north, in seconds from the driver's start.
    private static let tour: [(at: Double, move: TourMove)] = [
        (3.5, .knock(Vector2(0.35, 0.45))),
        (6, .cycle(1)),
        (9, .knock(Vector2(-0.4, -0.2))),
        (11, .cycle(-1)),
        (11.8, .board(true)),
        (12.4, .needle(.north)),
    ]

    private func runTour(at time: CFTimeInterval, model: AppModel?) {
        guard LaunchOptions.tour, let start = tourStart, tourStep < Self.tour.count else { return }
        let step = Self.tour[tourStep]
        guard time - start >= step.at else { return }
        tourStep += 1
        switch step.move {
        case .knock(let point): knock(at: point)
        case .cycle(let by): model?.cycleTarget(by)
        case .board(let open): model?.boardRequest = open
        case .needle(let mode):
            // The board's switch sees the model change and runs its throw.
            haptics.snap()
            model?.setNeedle(mode)
        }
    }

    // MARK: The display link

    /// How often the display link fires. `stand` is the riding light's stand
    /// view, the phone lying still on a table: its lowest rate (a default,
    /// to measure on a phone).
    private enum Pace {
        case moving, steady, capped, resting, stand

        var range: CAFrameRateRange {
            switch self {
            case .moving: return CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
            case .steady: return CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
            case .capped: return CAFrameRateRange(minimum: 60, maximum: 60, preferred: 60)
            case .resting: return CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
            case .stand: return CAFrameRateRange(minimum: 10, maximum: 15, preferred: 10)
            }
        }
    }

    /// The display link's target. A display link holds its target strongly, so
    /// this small object stands in for the driver and holds it weakly; if the
    /// driver has gone, it stops the link.
    @MainActor
    private final class FrameTarget: NSObject {
        private weak var driver: InstrumentDriver?

        init(driver: InstrumentDriver) {
            self.driver = driver
            super.init()
        }

        @objc func tick(_ link: CADisplayLink) {
            guard let driver else {
                link.invalidate()
                return
            }
            driver.advance(to: link.timestamp)
        }
    }
}
