import Foundation

/// The two-way switches on the board, and the board they're mounted on: the
/// laws their motion follows, so they can be tested here. The app animates
/// with these numbers; it doesn't step them per frame.
public enum ThrowSwitch {
    public enum Side: String, Codable, Sendable {
        case left, right
        public var other: Side { self == .left ? .right : .left }
    }

    /// Where the over-centre spring gives way, as a share of the finger's travel.
    public static let breakaway = 0.5
    /// Before it gives way, the shoe moves this share of the finger's travel:
    /// the detent spring takes up the rest.
    public static let give = 0.55
    /// How far the shoe rebounds off the stop, as a share of its travel. None under Reduce Motion.
    public static let bounce = 0.015

    /// Once over, a finger dragged back stays over until it is this far
    /// short of the start again: a little hysteresis, so a finger resting on
    /// centre can't make the switch chatter.
    public static let returnPoint = 0.35

    /// One drag on a switch. The finger's travel is a share of the slot's
    /// travel, positive toward the right. The app feeds every drag change in
    /// and reads where the shoe goes, and whether it snapped this time (play
    /// the rigid haptic and change the model then, not at release).
    public struct Drag: Sendable {
        public let start: Side
        public private(set) var isOver = false

        public init(from start: Side) {
            self.start = start
        }

        /// The side the switch is on now: the far one once it has snapped over.
        public var side: Side { isOver ? start.other : start }

        public mutating func move(fingerTravel travel: Double) -> (position: Double, snapped: Bool) {
            let toward = start == .left ? travel : -travel
            let was = isOver
            if isOver { isOver = toward >= returnPoint } else { isOver = toward >= breakaway }
            let along = isOver ? 1 : max(-0.02, toward) * give
            return (start == .left ? along : 1 - along, isOver != was)
        }
    }

    /// One step of a tap's throw: run `duration` seconds to `position` (a
    /// share of the travel from the start stop) with this curve.
    public struct Step: Hashable, Sendable {
        public enum Curve: String, Hashable, Sendable { case linear, easeIn, easeOut, easeInOut }
        public var duration: Double
        public var position: Double
        public var curve: Curve
    }

    /// Where the detent gives way on a tap: the shoe has loaded the spring to here.
    public static let loaded = breakaway * give

    /// A tap's throw. The snap (haptic and model change) comes at the end of
    /// the first step, at `snapTime`. Under Reduce Motion there's no rebound.
    public static let snapTime = 0.10
    public static func tapSteps(calm: Bool) -> [Step] {
        if calm {
            return [Step(duration: snapTime, position: loaded, curve: .linear),
                    Step(duration: 0.10, position: 1, curve: .easeOut)]
        }
        return [Step(duration: snapTime, position: loaded, curve: .easeIn),
                Step(duration: 0.08, position: 1, curve: .easeIn),
                Step(duration: 0.04, position: 1 - bounce, curve: .easeOut),
                Step(duration: 0.05, position: 1, curve: .easeInOut)]
    }

    /// A tap's throw as (time, position) keyframes, for previews and tests.
    public static func keyframes(calm: Bool) -> [(time: Double, position: Double)] {
        var t = 0.0
        var frames: [(time: Double, position: Double)] = [(0, 0)]
        for step in tapSteps(calm: calm) {
            t += step.duration
            frames.append((t, step.position))
        }
        return frames
    }
}

/// The board that pulls up from the bottom of the compass screen: a heavy,
/// well-damped panel. A released board settles open or shut by where it would
/// coast to, so a flick throws it.
public enum BoardThrow {
    /// Its spring: 13 rad/s (settled in about 0.4 s) and a damping ratio of
    /// 0.82, about 1 % overshoot. Reduce Motion: 1, none.
    public static let frequency = 13.0
    public static let damping = 0.82
    public static let calmDamping = 1.0
    /// How far ahead, seconds, a release is projected to decide where it rests.
    public static let projection = 0.2
    /// A flick at least this fast, points a second, decides by its direction alone.
    public static let flick = 600.0

    /// Whether a board released at `openness` (0 shut, 1 open), moving at
    /// `velocity` points a second (positive opening), over `travel` points, rests open.
    public static func restsOpen(openness: Double, velocity: Double, travel: Double) -> Bool {
        if abs(velocity) >= flick { return velocity > 0 }
        let projected = openness + velocity * projection / max(travel, 1)
        return projected >= 0.5
    }

    /// Dragged past a stop, the board gives a little, like a strap: the excess
    /// (in points) shrinks toward 12 pt.
    public static func band(excess: Double) -> Double {
        guard excess > 0 else { return 0 }
        return 12 * (1 - exp(-excess / 40))
    }

    /// How hard it lands on a stop, from its speed there (`settle`): the soft
    /// haptic's intensity, 0.2 for a board that creeps home (Reduce Motion),
    /// about 0.47 for a released push, 0.55 for a flick, never above 0.6.
    public static func landing(speed: Double) -> Double {
        min(0.6, 0.2 + max(0, abs(speed)) / 300)
    }

    /// The board's spring from release to the stop it rests at: how long it
    /// takes to first reach the stop (within half a point) and how fast it's
    /// going then. The app plays the landing haptic after that time, at
    /// `landing(speed:)`. `distance` is the points left to go; `velocity` is
    /// toward the stop, points a second.
    public static func settle(distance: Double, velocity: Double, calm: Bool) -> (time: Double, speed: Double) {
        let (k, c) = spring(calm: calm)
        var x = -abs(distance)      // offset from the stop
        var v = velocity * (distance < 0 ? -1 : 1)
        let dt = 1.0 / 2_000
        var t = 0.0
        while t < 2 {
            if x >= -0.5 { return (t, abs(v)) }
            let a = -k * x - c * v
            v += a * dt
            x += v * dt
            t += dt
        }
        return (t, 0)
    }

    /// SwiftUI's interpolating spring for these numbers (mass 1).
    public static func spring(calm: Bool) -> (stiffness: Double, damping: Double) {
        (frequency * frequency, 2 * (calm ? calmDamping : damping) * frequency)
    }
}

/// The harbour sheet's three-position switch (Dark · Under way · At anchor):
/// one shoe in one slot with three stops, and an over-centre detent between
/// each pair, each following `ThrowSwitch`'s law: it gives way at half the
/// gap, the shoe takes `ThrowSwitch.give` of the finger's travel before it
/// does, rebounds `ThrowSwitch.bounce` off a stop, and has the same
/// hysteresis. A haptic plays at each detent passed, but the app changes the
/// model only when the throw settles (the finger lifts, or a tap's throw
/// ends), so a throw from Dark straight to At anchor is one change, never
/// Under way on the way.
public enum ThreeWayThrow {
    /// The stations' stops, as shares of the shoe's travel, first to last.
    public static let stops: [Double] = [0, 0.5, 1]
    /// The distance between neighbouring stops.
    public static let gap = 0.5
    public static var last: Int { stops.count - 1 }

    /// A station's stop; a station out of range is held to the nearest end.
    public static func stop(_ station: Int) -> Double { stops[min(max(station, 0), last)] }

    /// One drag on the switch. The finger's travel is a share of the shoe's
    /// whole travel (first stop to last), positive toward the last station.
    public struct Drag: Sendable {
        public let start: Int
        /// The station the shoe is held at now.
        public private(set) var station: Int
        /// Which way the last detent was passed: +1 toward the last station,
        /// −1 back, 0 before any. A detent just passed is harder to pass back
        /// (`ThrowSwitch.returnPoint`), so a finger resting on it can't chatter.
        private var lastStep = 0

        public init(from start: Int) {
            let s = min(max(start, 0), ThreeWayThrow.last)
            self.start = s
            station = s
        }

        /// Where the shoe goes, and how many detents it passed this time
        /// (a haptic for each). A fast drag can pass two at once.
        public mutating func move(fingerTravel travel: Double) -> (position: Double, detents: Int) {
            let finger = ThreeWayThrow.stop(start) + travel
            let fresh = ThrowSwitch.breakaway
            let back = 1 - ThrowSwitch.returnPoint
            var passed = 0
            while true {
                let u = (finger - ThreeWayThrow.stop(station)) / ThreeWayThrow.gap
                if station < ThreeWayThrow.last, lastStep == -1 ? u > back : u >= fresh {
                    station += 1
                    lastStep = 1
                    passed += 1
                } else if station > 0, lastStep == 1 ? u < -back : u <= -fresh {
                    station -= 1
                    lastStep = -1
                    passed += 1
                } else {
                    break
                }
            }
            let u = (finger - ThreeWayThrow.stop(station)) / ThreeWayThrow.gap
            // Once over a detent the shoe stays at its stop while the finger
            // drifts back toward it, as `ThrowSwitch` holds it over.
            var lean = lastStep == 1 ? max(0, u) : lastStep == -1 ? min(0, u) : u
            // Pushed against an end stop it barely moves.
            if station == 0 { lean = max(-0.02, lean) }
            if station == ThreeWayThrow.last { lean = min(0.02, lean) }
            return (ThreeWayThrow.stop(station) + lean * ThrowSwitch.give * ThreeWayThrow.gap, passed)
        }
    }

    /// One step of a tap's throw: run `duration` seconds to `position` (an
    /// absolute share of the travel) with `curve`; `detent` is a haptic at its end.
    public struct Step: Hashable, Sendable {
        public var duration: Double
        public var position: Double
        public var curve: ThrowSwitch.Step.Curve
        public var detent: Bool
    }

    /// How long the shoe takes to run through the middle station on a throw
    /// across both gaps, from the first detent to loading the second.
    public static let runThrough = 0.12

    /// A tap's throw from one station to another: each gap as `ThrowSwitch`'s
    /// tap, the first detent's give, the run through, the second detent's
    /// give, the stop and its rebound (none under Reduce Motion). Empty when
    /// `from == to`.
    public static func tapSteps(from: Int, to: Int, calm: Bool) -> [Step] {
        let a = min(max(from, 0), last), b = min(max(to, 0), last)
        guard a != b else { return [] }
        let d: Double = b > a ? 1 : -1
        let base = ThrowSwitch.tapSteps(calm: calm)
        // The last gap's steps after its detent, onto that gap.
        let lastGapFrom = stop(b) - d * gap
        let tail = base.dropFirst().map {
            Step(duration: $0.duration, position: lastGapFrom + d * gap * $0.position, curve: $0.curve, detent: false)
        }
        let first = Step(duration: base[0].duration, position: stop(a) + d * gap * ThrowSwitch.loaded,
                         curve: base[0].curve, detent: true)
        if abs(b - a) == 1 { return [first] + tail }
        // Across both gaps: on through the middle station to load the second detent.
        let middle = Step(duration: runThrough, position: lastGapFrom + d * gap * ThrowSwitch.loaded,
                          curve: .linear, detent: true)
        return [first, middle] + tail
    }
}
