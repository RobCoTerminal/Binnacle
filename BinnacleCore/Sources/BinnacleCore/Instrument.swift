import Foundation

/// The compass as a physical object, stepped once a frame: a magnetised card
/// floating in liquid, a pointer set on the card, an air bubble under a domed
/// glass, and one light in the world. It's arithmetic only, so it's tested
/// here. The app feeds the sensors in and draws the pose that comes out.
///
/// Conventions:
/// - Device space is Core Motion's: x right, y toward the top of the screen,
///   z out of the glass toward your eye.
/// - Rotations on the screen are degrees clockwise as you look at it, the same
///   as SwiftUI's `rotationEffect`.
/// - Positions under the glass are fractions of the glass's radius, in device
///   space (so y up; the app flips it for the screen).
public struct Instrument: Sendable {
    public struct Tuning: Hashable, Sendable {
        /// The card's swing, in radians per second, and its damping ratio.
        /// 3.4 rad/s and 0.55 settle in about two seconds with one small overshoot,
        /// like a well-filled marine card.
        public var cardFrequency = 3.4
        public var cardDamping = 0.55
        /// The share of the liquid's drag that follows the bowl when you turn.
        /// Turn quickly and the card is carried round a little, then swings back.
        public var bowlCoupling = 0.35
        /// The pointer swinging to a new bearing on the card.
        public var pointerFrequency = 6.0
        public var pointerDamping = 0.75
        /// The card rocking on its pivot when the bowl tips, and how far it can.
        public var tiltFrequency = 7.0
        public var tiltDamping = 0.32
        public var tiltCoupling = 0.5
        public var maxTilt = 8.0
        /// The domed glass: its radius of curvature over the glass's radius.
        /// Marine dome compasses are strongly curved; at 1.8 the rim of the
        /// glass leans about 34° from flat.
        public var domeRatio = 1.8
        /// The air bubble rising to the top of the dome. A well-filled compass
        /// has none; one creeps in with age (see `bubbleRadius(patina:)`).
        public var bubbleFrequency = 7.0
        public var bubbleDamping = 1.15
        public var bubbleRadius = 0.0
        /// How long the resting pose takes to catch up when you change your grip.
        public var restSettle = 2.5
        /// How deep the card and the bowl floor sit under the glass.
        public var cardDepth = 0.05
        public var floorDepth = 0.10

        public init() {}

        public static let standard = Tuning()

        /// For Reduce Motion: no overshoot, no rocking, no parallax. The needle
        /// and the bubble still move, because they carry information.
        public static let calm: Tuning = {
            var t = Tuning()
            t.cardDamping = 1
            t.bowlCoupling = 0
            t.pointerDamping = 1
            t.tiltCoupling = 0
            t.maxTilt = 0
            t.bubbleDamping = 1.6
            t.cardDepth = 0
            t.floorDepth = 0
            return t
        }()
    }

    public struct Input: Sendable {
        /// The way the phone faces, degrees clockwise from true north.
        public var heading: Double
        /// Core Motion's gravity, device space. `nil` means lying flat.
        public var gravity: Vector3?
        /// Core Motion's rotation rate, device space, radians per second.
        /// `nil` derives it from the change in heading and gravity.
        public var rotationRate: Vector3?
        /// The pub's true bearing. `nil` hides the pointer.
        public var bearing: Double?
        public var lighting: Lighting
        /// Reduce Motion.
        public var calm: Bool

        public init(heading: Double, gravity: Vector3? = nil, rotationRate: Vector3? = nil, bearing: Double? = nil, lighting: Lighting, calm: Bool = false) {
            self.heading = heading
            self.gravity = gravity
            self.rotationRate = rotationRate
            self.bearing = bearing
            self.lighting = lighting
            self.calm = calm
        }
    }

    /// Everything needed to draw one frame.
    public struct Pose: Hashable, Sendable {
        /// The card's rotation on screen. Unwrapped, so it never jumps a turn.
        public var card: Double
        /// The pointer's rotation on screen (card plus its bearing on the card).
        /// `nil` without a pub.
        public var pointer: Double?
        /// The card rocking on its pivot, degrees: x about the screen's
        /// horizontal axis (positive tips the top edge toward you), y about its
        /// vertical axis (positive tips the right edge away).
        public var cardTilt: Vector2
        /// How far the card and the bowl floor appear to slide under the glass
        /// as your viewpoint changes (parallax). Deeper layers slide toward
        /// your eye, as a coin in a cup moves with your head against the rim.
        public var cardShift: Vector2
        public var floorShift: Vector2
        /// The bubble's centre and radius.
        public var bubble: Vector2
        public var bubbleRadius: Double
        /// Toward the key light, device space, unit length.
        public var light: Vector3
        /// Toward your eye, device space, unit length: straight out of the glass
        /// until you change your grip.
        public var eye: Vector3
        /// World up, device space, unit length: where the glass's reflection of
        /// the sky meets its reflection of the ground.
        public var up: Vector3
        public var keyColor: RGB
        public var keyIntensity: Double
        public var softness: Double
        public var ambient: RGB
        public var lamp: Double
        /// The key light's reflection on the dome: where, how bright (0…1) and
        /// how big (radius).
        public var glint: Vector2
        public var glintStrength: Double
        public var glintSize: Double
        /// A low light that misses the dome's face catches its edge instead,
        /// as a bright arc on the light's side: its centre, in degrees clockwise
        /// from three o'clock on screen, and how bright it is (0…1).
        public var rimAngle: Double
        public var rimCatch: Double
        /// Spun brass shows a bright bow-tie across the light. Its axis, in
        /// degrees clockwise from three o'clock on screen, and how sharp it is
        /// (0 an even glow with the light overhead, 1 a hard bow-tie).
        public var sheenAngle: Double
        public var sheenContrast: Double
        /// How brightly the ivory card and the brass are lit. Multiply their
        /// colours by these. The card never drops below what keeps it legible.
        public var cardLight: RGB
        public var brassLight: RGB
        /// How dark shadows are: strong under one bright light, faint under a
        /// sky that lights everything.
        public var shadowStrength: Double

        public init(card: Double, pointer: Double?, cardTilt: Vector2, cardShift: Vector2, floorShift: Vector2, bubble: Vector2, bubbleRadius: Double, light: Vector3, eye: Vector3, up: Vector3, keyColor: RGB, keyIntensity: Double, softness: Double, ambient: RGB, lamp: Double, glint: Vector2, glintStrength: Double, glintSize: Double, rimAngle: Double, rimCatch: Double, sheenAngle: Double, sheenContrast: Double, cardLight: RGB, brassLight: RGB, shadowStrength: Double) {
            self.card = card
            self.pointer = pointer
            self.cardTilt = cardTilt
            self.cardShift = cardShift
            self.floorShift = floorShift
            self.bubble = bubble
            self.bubbleRadius = bubbleRadius
            self.light = light
            self.eye = eye
            self.up = up
            self.keyColor = keyColor
            self.keyIntensity = keyIntensity
            self.softness = softness
            self.ambient = ambient
            self.lamp = lamp
            self.glint = glint
            self.glintStrength = glintStrength
            self.glintSize = glintSize
            self.rimAngle = rimAngle
            self.rimCatch = rimCatch
            self.sheenAngle = sheenAngle
            self.sheenContrast = sheenContrast
            self.cardLight = cardLight
            self.brassLight = brassLight
            self.shadowStrength = shadowStrength
        }

        /// The direction the light comes from on screen, in degrees clockwise
        /// from three o'clock.
        public var lightAngle: Double { -atan2(light.y, light.x) * 180 / .pi }

        /// How squarely the light falls on the face: 1 straight down on it, 0 grazing or behind.
        public var facing: Double { max(0, light.z) }

        /// Where the shadow of something `height` above a surface falls,
        /// relative to the thing itself, in the same units as `height`.
        /// Away from the light, longer as the light gets lower.
        public func shadow(height: Double) -> Vector2 {
            (light.xy * (-height / max(light.z, 0.3))).clamped(to: 2.5 * height)
        }

        /// A still pose for pictures that don't move: share cards, onboarding,
        /// the icon. The phone lies flat facing north, so `lighting`'s world
        /// directions read straight onto the screen.
        public static func still(card: Double, pointer: Double?, lighting: Lighting = .studio) -> Pose {
            Instrument().compose(
                card: card,
                pointer: pointer.map { card + $0 },
                attitude: .flat(heading: 0),
                eyeShift: .zero,
                lighting: lighting,
                bubble: .zero,
                bubbleRadius: 0
            )
        }

        /// True when the change would show: a hundredth of a degree, a
        /// two-thousandth of the glass, a few thousandths of light. Frames that
        /// change less than this aren't worth drawing.
        public func isVisiblyDifferent(from o: Pose) -> Bool {
            func far(_ a: Double, _ b: Double, _ e: Double) -> Bool { abs(a - b) > e }
            func far(_ a: Vector2, _ b: Vector2, _ e: Double) -> Bool { (a - b).length > e }
            func far(_ a: RGB, _ b: RGB, _ e: Double) -> Bool { abs(a.r - b.r) > e || abs(a.g - b.g) > e || abs(a.b - b.b) > e }
            if (pointer == nil) != (o.pointer == nil) { return true }
            if let p = pointer, let q = o.pointer, far(p, q, 0.01) { return true }
            return far(card, o.card, 0.01)
                || far(cardTilt, o.cardTilt, 0.01)
                || far(cardShift, o.cardShift, 0.0005) || far(floorShift, o.floorShift, 0.0005)
                || far(bubble, o.bubble, 0.0005) || far(bubbleRadius, o.bubbleRadius, 0.0005)
                || (light - o.light).length > 0.0005 || (eye - o.eye).length > 0.0005 || (up - o.up).length > 0.0005
                || far(glint, o.glint, 0.0005) || far(glintStrength, o.glintStrength, 0.003) || far(glintSize, o.glintSize, 0.0005)
                || far(rimAngle, o.rimAngle, 0.05) || far(rimCatch, o.rimCatch, 0.003)
                || far(sheenAngle, o.sheenAngle, 0.05) || far(sheenContrast, o.sheenContrast, 0.003)
                || far(cardLight, o.cardLight, 0.003) || far(brassLight, o.brassLight, 0.003)
                || far(keyColor, o.keyColor, 0.003) || far(ambient, o.ambient, 0.003)
                || far(keyIntensity, o.keyIntensity, 0.003) || far(softness, o.softness, 0.003)
                || far(lamp, o.lamp, 0.003) || far(shadowStrength, o.shadowStrength, 0.003)
        }
    }

    public var tuning: Tuning

    // The card: its north mark's true bearing, and how fast that's changing.
    private var cardAngle: Double
    private var cardRate = 0.0
    // The pointer, as a bearing on the card.
    private var pointerAngle: Double?
    private var pointerRate = 0.0
    private var pointerTarget: Double?
    private var bearingUnwrapper = AngleUnwrapper()
    // The card rocking on its pivot.
    private var tilt = Vector2.zero
    private var tiltRate = Vector2.zero
    // The bubble.
    private var bubble: Vector2?
    private var bubbleRate = Vector2.zero
    private var bubbleTarget = Vector2.zero
    // The bowl, which is the phone.
    private var headingUnwrapper = AngleUnwrapper()
    private var lastHeading: Double?
    private var lastUp: Vector3?
    private var restingUp: Vector3?
    private var bowlRate = 0.0
    private var lastEyeShift = Vector2.zero

    /// How big the bubble under the glass is for a compass this weathered,
    /// as a fraction of the glass's radius. New brass has none: makers fit an
    /// expansion diaphragm so no air gets in. A bubble creeps in with age, and
    /// a large one would mean a leak, so it stays small.
    public static func bubbleRadius(patina: Double) -> Double {
        guard patina >= 0.12 else { return 0 }
        return 0.016 + 0.022 * smoothstep(0.12, 0.9, patina)
    }

    /// - Parameter startingSwing: How far off north the card starts, in degrees,
    ///   as if the compass had just been picked up.
    public init(tuning: Tuning = .standard, startingSwing: Double = 0) {
        self.tuning = tuning
        self.cardAngle = startingSwing
    }

    /// Advances the instrument by `dt` seconds and returns the frame to draw.
    /// Steps longer than a tenth of a second are shortened, so a pause doesn't
    /// throw the card about when frames resume.
    public mutating func step(_ input: Input, dt rawDT: Double) -> Pose {
        let dt = rawDT.isFinite ? clamp(rawDT, 0, 0.1) : 0
        var t = input.calm ? Tuning.calm : tuning
        t.bubbleRadius = tuning.bubbleRadius
        let rad = Double.pi / 180

        let heading = headingUnwrapper.feed(input.heading)
        let attitude = DeviceAttitude(gravity: input.gravity ?? Vector3(0, 0, -1), heading: input.heading)
        let up = attitude.up

        // How fast the bowl is turning about the vertical, clockwise seen from above.
        var turn = 0.0
        if let w = input.rotationRate {
            turn = -w.dot(up) / rad
        } else if let last = lastHeading, dt > 0 {
            turn = (heading - last) / dt
        }
        lastHeading = heading
        if dt > 0 { bowlRate += (turn - bowlRate) * (1 - exp(-dt / 0.06)) }

        // How fast the bowl is tipping, about the screen's own axes.
        var tipping = Vector2.zero
        if let w = input.rotationRate {
            tipping = Vector2(w.x, w.y) * (1 / rad)
        } else if let previous = lastUp, dt > 0 {
            let w = previous.cross(up) * (-1 / dt)
            tipping = Vector2(w.x, w.y) * (1 / rad)
        }
        lastUp = up

        // The pointer's bearing on the card.
        if let bearing = input.bearing {
            let target = bearingUnwrapper.feed(bearing)
            pointerTarget = target
            if pointerAngle == nil {
                pointerAngle = target
                pointerRate = 0
            }
        } else {
            pointerAngle = nil
            pointerTarget = nil
            pointerRate = 0
            bearingUnwrapper.reset()
        }

        // Where the bubble wants to be: the highest point under the dome.
        let rim = max(0, 0.95 - t.bubbleRadius)
        bubbleTarget = (up.xy * t.domeRatio).clamped(to: rim)
        if bubble == nil { bubble = bubbleTarget }

        if dt > 0 {
            let steps = max(1, Int((dt * 240).rounded(.up)))
            let h = dt / Double(steps)
            for _ in 0..<steps {
                integrate(h, t, rad: rad, tipping: tipping, rim: rim)
            }
        }

        // The resting pose drifts toward the present one; the difference is how
        // far your viewpoint has moved over the glass.
        let rest: Vector3
        if let previous = restingUp, dt > 0 {
            rest = (previous + (up - previous) * (1 - exp(-dt / max(t.restSettle, 0.01)))).normalized
        } else {
            rest = restingUp ?? up
        }
        // Only a real gravity reading may become the remembered grip: a frame
        // before the first sample would otherwise seed it with a flat phone,
        // and the view would slide for seconds once the real tilt arrives.
        restingUp = input.gravity == nil ? nil : rest
        let eyeShift = input.calm ? .zero : ((up - rest).xy * (1 / max(up.z, 0.4))).clamped(to: 0.35)
        lastEyeShift = eyeShift

        // Under Reduce Motion the light follows only the resting pose, so it
        // drifts slowly with your grip instead of flashing with every wobble.
        let lit = input.calm ? DeviceAttitude(gravity: -rest, heading: input.heading) : attitude

        let screenCard = cardAngle - heading
        return compose(
            card: screenCard,
            pointer: pointerAngle.map { screenCard + $0 },
            attitude: lit,
            eyeShift: eyeShift,
            lighting: input.lighting,
            bubble: bubble ?? bubbleTarget,
            bubbleRadius: t.bubbleRadius,
            tilt: tilt,
            depths: (t.cardDepth, t.floorDepth),
            domeRatio: t.domeRatio
        )
    }

    /// Someone taps the glass at `point` (a fraction of the glass's radius,
    /// device space). Like tapping a barometer: the pivot frees, the card
    /// jumps a little and rocks, and the bubble is pushed away from the finger.
    public mutating func knock(at point: Vector2) {
        let p = point.clamped(to: 1)
        cardRate += 10 * p.x + 5
        tiltRate += Vector2(-p.y, p.x) * 55
        let current = bubble ?? bubbleTarget
        var away = (current - p).normalized
        if away.length == 0 { away = Vector2(0, -1) }
        bubbleRate += away * 0.6
    }

    /// Nothing is moving enough to see. The app can slow its frame rate.
    public var isAtRest: Bool {
        let rad = Double.pi / 180
        let pointerSettled: Bool = {
            guard let angle = pointerAngle, let target = pointerTarget else { return true }
            return abs(angle - target) < 0.05 && abs(pointerRate) < 0.2
        }()
        let bubbleSettled = ((bubble ?? bubbleTarget) - bubbleTarget).length < 0.002 && bubbleRate.length < 0.005
        return abs(cardRate) < 0.2
            && abs(sin(cardAngle * rad)) < 0.002 && cos(cardAngle * rad) > 0
            && pointerSettled
            && tilt.length < 0.05 && tiltRate.length < 0.3
            && bubbleSettled
            && abs(bowlRate) < 0.5
            && lastEyeShift.length < 0.002
    }

    // MARK: Dynamics

    private mutating func integrate(_ h: Double, _ t: Tuning, rad: Double, tipping: Vector2, rim: Double) {
        // The card: the magnet pulls its north mark toward true north (the
        // torque goes as the sine of the error), and the liquid drags on it,
        // partly relative to the bowl.
        let w0 = t.cardFrequency
        let alpha = -w0 * w0 * sin(cardAngle * rad)
            - 2 * t.cardDamping * w0 * (cardRate - t.bowlCoupling * bowlRate) * rad
        cardRate += alpha / rad * h
        cardAngle += cardRate * h

        // The pointer, set on the card, swings to its bearing.
        if let target = pointerTarget, let angle = pointerAngle {
            let wp = t.pointerFrequency
            let acc = -wp * wp * (angle - target) - 2 * t.pointerDamping * wp * pointerRate
            pointerRate += acc * h
            pointerAngle = angle + pointerRate * h
        }

        // The card rocking: the liquid drags it as the bowl tips, the pivot rights it.
        if t.maxTilt > 0 {
            let wt = t.tiltFrequency
            let acc = tilt * (-wt * wt) - (tiltRate + tipping * t.tiltCoupling) * (2 * t.tiltDamping * wt)
            tiltRate += acc * h
            tilt += tiltRate * h
            if tilt.length > t.maxTilt {
                let n = tilt.normalized
                tilt = n * t.maxTilt
                let outward = tiltRate.dot(n)
                if outward > 0 { tiltRate -= n * outward }
            }
        } else {
            tilt = .zero
            tiltRate = .zero
        }

        // The bubble: buoyancy pushes it uphill under the dome, the liquid slows it,
        // and the rim of the glass stops it.
        if var b = bubble {
            let wb = t.bubbleFrequency
            let acc = (b - bubbleTarget) * (-wb * wb) - bubbleRate * (2 * t.bubbleDamping * wb)
            bubbleRate += acc * h
            b += bubbleRate * h
            if b.length > rim {
                let n = b.normalized
                b = n * rim
                let outward = bubbleRate.dot(n)
                if outward > 0 { bubbleRate -= n * outward }
            }
            bubble = b
        }
    }

    // MARK: Light

    fileprivate func compose(
        card: Double,
        pointer: Double?,
        attitude: DeviceAttitude,
        eyeShift: Vector2,
        lighting: Lighting,
        bubble: Vector2,
        bubbleRadius: Double,
        tilt: Vector2 = .zero,
        depths: (card: Double, floor: Double) = (0, 0),
        domeRatio: Double = Tuning.standard.domeRatio
    ) -> Pose {
        let light = attitude.toDevice(lighting.key).normalized
        let eye = Vector3(eyeShift.x, eyeShift.y, 1).normalized
        let half = (light + eye).normalized

        // The reflection of the light on the dome sits where the glass faces
        // halfway between the light and your eye.
        let curvature = 1 / max(domeRatio, 0.1)
        var glint = Vector2(0, 0)
        var glintStrength = 0.0
        var reach = 2.0
        if half.z > 0.05 {
            glint = half.xy * (1 / (half.z * curvature))
            reach = glint.length
            let onGlass = 1 - smoothstep(0.9, 1.15, reach)
            let grazing = 1 - max(0, half.dot(eye))
            glintStrength = lighting.keyIntensity
                * smoothstep(0, 0.2, light.z)
                * onGlass
                * (1 - 0.6 * lighting.softness)
                * (0.6 + 0.4 * min(1, grazing * 4))
            glint = glint.clamped(to: 1.2)
        }
        let rimAngle = -atan2(half.y, half.x) * 180 / .pi
        let rimCatch = lighting.keyIntensity
            * smoothstep(-0.05, 0.15, light.z)
            * smoothstep(0.75, 1.25, reach)
            * smoothstep(0.02, 0.2, half.xy.length)
            * (1 - 0.5 * lighting.softness)

        // Spun brass is brightest along the line through the centre that points
        // at the light, and evenly bright with the light straight overhead.
        let along = half.xy
        let sheenAngle = -atan2(along.y, along.x) * 180 / .pi
        let sheenContrast = smoothstep(0.03, 0.55, along.length)

        let facing = max(0, light.z)
        let key = lighting.keyColor * (lighting.keyIntensity * facing)
        let lamp = Lighting.lampColor * (lighting.lamp * max(0, Lighting.lampDirection.z))
        let cardLight = (lighting.ambient + key + lamp).clamped(0.62, 1.15)
        let brassKey = lighting.keyColor * (lighting.keyIntensity * (0.35 + 0.65 * facing))
        let brassLight = (lighting.ambient * 0.9 + brassKey + lamp * 0.25).clamped(0.5, 1.15)
        let shadowStrength = lighting.keyIntensity * facing / (lighting.keyIntensity * facing + lighting.ambient.luma + 0.05)

        return Pose(
            card: card,
            pointer: pointer,
            cardTilt: tilt,
            cardShift: eyeShift * depths.card,
            floorShift: eyeShift * depths.floor,
            bubble: bubble,
            bubbleRadius: bubbleRadius,
            light: light,
            eye: eye,
            up: attitude.up,
            keyColor: lighting.keyColor,
            keyIntensity: lighting.keyIntensity,
            softness: lighting.softness,
            ambient: lighting.ambient,
            lamp: lighting.lamp,
            glint: glint,
            glintStrength: clamp(glintStrength, 0, 1),
            glintSize: 0.07 + 0.45 * lighting.softness,
            rimAngle: rimAngle,
            rimCatch: clamp(rimCatch, 0, 1),
            sheenAngle: sheenAngle,
            sheenContrast: sheenContrast,
            cardLight: cardLight,
            brassLight: brassLight,
            shadowStrength: clamp(shadowStrength, 0, 1)
        )
    }
}
