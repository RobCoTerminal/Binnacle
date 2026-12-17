import Foundation

/// The almanac the widgets read: the moon's phase, and when the sun and moon
/// cross the horizon, worked out from `Sky`'s positions: within a minute of
/// the US Naval Observatory's tables for both, at Edinburgh, Lerwick,
/// Greenwich and Sydney (`AlmanacTests`).
public enum Almanac {
    public enum Body: Sendable { case sun, moon }
    public enum Crossing: Sendable { case rise, set }

    // MARK: The moon's phase

    public enum Phase: String, CaseIterable, Sendable {
        case new, waxingCrescent, firstQuarter, waxingGibbous, full, waningGibbous, lastQuarter, waningCrescent

        public var name: String {
            switch self {
            case .new: "New moon"
            case .waxingCrescent: "Waxing crescent"
            case .firstQuarter: "First quarter"
            case .waxingGibbous: "Waxing gibbous"
            case .full: "Full moon"
            case .waningGibbous: "Waning gibbous"
            case .lastQuarter: "Last quarter"
            case .waningCrescent: "Waning crescent"
            }
        }

        public var isWaxing: Bool { [.waxingCrescent, .firstQuarter, .waxingGibbous].contains(self) }
    }

    public struct Moon: Hashable, Sendable {
        /// The lit fraction of the disc, 0 at new moon, 1 at full.
        public var illumination: Double
        /// How far the moon has gone round from the sun along the ecliptic,
        /// in degrees: 0 new, 90 first quarter, 180 full, 270 last quarter.
        public var elongation: Double
        public var phase: Phase
        public var isWaxing: Bool { elongation < 180 }
    }

    /// The four principal phases are instants. As the almanacs name them, a
    /// day carries one only within about twelve hours of it (the moon gains
    /// about 12.2° a day on the sun); the days between are crescent or gibbous.
    static let principalWindow = 6.1

    public static func moon(at date: Date) -> Moon {
        let e = Sky.moonElongation(at: date)
        return Moon(illumination: Sky.moonIllumination(at: date), elongation: e, phase: phase(elongation: e))
    }

    static func phase(elongation e: Double) -> Phase {
        func near(_ target: Double) -> Bool {
            abs(Geo.normalize(e - target + 180) - 180) < principalWindow
        }
        if near(0) { return .new }
        if near(90) { return .firstQuarter }
        if near(180) { return .full }
        if near(270) { return .lastQuarter }
        switch e {
        case ..<90: return .waxingCrescent
        case ..<180: return .waxingGibbous
        case ..<270: return .waningGibbous
        default: return .waningCrescent
        }
    }

    /// Which way the moon's lit edge faces as it hangs in the sky at
    /// `coordinate`: degrees clockwise from straight up, as you look at it.
    /// The lit edge faces the sun, so this is the direction from the moon to
    /// the sun across the sky (the great circle between them, starting
    /// upward-and-right for an evening crescent in the north). Below the
    /// horizon, it's still the true tilt, as the moon will hang once up.
    public static func brightLimb(at date: Date, coordinate: Coordinate) -> Double {
        let moon = Sky.moon(at: date, coordinate: coordinate), sun = Sky.sun(at: date, coordinate: coordinate)
        // Altitude as latitude, azimuth as longitude: up is north on this sphere,
        // and increasing azimuth is to the right of someone facing the moon.
        return Geo.bearing(from: Coordinate(latitude: moon.altitude, longitude: moon.azimuth),
                           to: Coordinate(latitude: sun.altitude, longitude: sun.azimuth))
    }

    // MARK: Rising and setting

    /// The altitude at which a body is taken to rise or set, as the almanacs
    /// take it (Meeus, Astronomical Algorithms, ch. 15): the sun's upper limb
    /// on the horizon through standard refraction, −0°50′; the moon's centre
    /// at 0.7275 of its parallax less refraction, about +0.125° at its mean
    /// distance, since `Sky`'s moon is seen from the Earth's centre.
    static func horizon(_ body: Body) -> Double {
        switch body {
        case .sun: -0.833
        case .moon: 0.125
        }
    }

    /// The next time after `date`, within `hours`, that `body` rises or sets
    /// at `coordinate`; nil if it doesn't (past the Arctic Circle the sun can
    /// stay up or down for days, and about once a month the moon skips a rise
    /// or a set on a calendar day).
    public static func next(_ crossing: Crossing, of body: Body, after date: Date,
                            at coordinate: Coordinate, within hours: Double = 26) -> Date? {
        next(crossing, of: body, through: horizon(body), after: date, at: coordinate, within: hours)
    }

    /// The next time `body`'s altitude passes `altitude` going up (`rise`) or
    /// down (`set`): sampled every ten minutes, then halved down to a few
    /// seconds. A grazing pass between two samples is missed, which only
    /// happens within a few days of a polar day or night.
    static func next(_ crossing: Crossing, of body: Body, through altitude: Double, after date: Date,
                     at coordinate: Coordinate, within hours: Double) -> Date? {
        func height(_ t: Date) -> Double { position(body, at: t, coordinate: coordinate).altitude - altitude }
        let step: TimeInterval = 600
        var t0 = date, h0 = height(t0)
        let end = date.addingTimeInterval(hours * 3600)
        while t0 < end {
            let t1 = min(t0.addingTimeInterval(step), end)
            let h1 = height(t1)
            let found = crossing == .rise ? (h0 < 0 && h1 >= 0) : (h0 >= 0 && h1 < 0)
            if found {
                var lo = t0, hi = t1, hLo = h0
                while hi.timeIntervalSince(lo) > 5 {
                    let mid = lo.addingTimeInterval(hi.timeIntervalSince(lo) / 2)
                    let hMid = height(mid)
                    if (hMid < 0) == (hLo < 0) { lo = mid; hLo = hMid } else { hi = mid }
                }
                return lo.addingTimeInterval(hi.timeIntervalSince(lo) / 2)
            }
            t0 = t1; h0 = h1
        }
        return nil
    }

    static func position(_ body: Body, at date: Date, coordinate: Coordinate) -> Sky.Position {
        body == .sun ? Sky.sun(at: date, coordinate: coordinate) : Sky.moon(at: date, coordinate: coordinate)
    }

    // MARK: The day's events

    public struct Event: Hashable, Sendable {
        public enum Kind: String, CaseIterable, Sendable {
            case dawn, sunrise, sunset, dusk, moonrise, moonset

            public var name: String {
                switch self {
                case .dawn: "Dawn"
                case .sunrise: "Sunrise"
                case .sunset: "Sunset"
                case .dusk: "Dusk"
                case .moonrise: "Moonrise"
                case .moonset: "Moonset"
                }
            }

            var body: Body { self == .moonrise || self == .moonset ? .moon : .sun }
            var crossing: Crossing { [.dawn, .sunrise, .moonrise].contains(self) ? .rise : .set }
            /// Dawn and dusk are civil twilight's ends, the sun 6° down: the
            /// binnacle lamp is fully lit by dusk (`Lighting`).
            var altitude: Double { self == .dawn || self == .dusk ? -6 : horizon(body) }
        }

        public var kind: Kind
        public var date: Date
        /// The body's true bearing at the moment, degrees; nil for dawn and
        /// dusk, when the sun is below the horizon and no one takes a bearing.
        public var azimuth: Double?
    }

    /// Every event from `start` to `end`, in order.
    public static func events(from start: Date, to end: Date, at coordinate: Coordinate,
                              kinds: [Event.Kind] = Event.Kind.allCases) -> [Event] {
        var found: [Event] = []
        for kind in kinds {
            var from = start
            while from < end, let date = next(kind.crossing, of: kind.body, through: kind.altitude, after: from,
                                              at: coordinate, within: end.timeIntervalSince(from) / 3600) {
                let bearing = kind == .dawn || kind == .dusk ? nil : position(kind.body, at: date, coordinate: coordinate).azimuth
                found.append(Event(kind: kind, date: date, azimuth: bearing))
                from = date.addingTimeInterval(60)
            }
        }
        return found.sorted { $0.date < $1.date }
    }

    // MARK: The next principal phase

    /// The next new moon, first quarter, full moon or last quarter after
    /// `date`, and when: the moon's elongation passing 0°, 90°, 180° or 270°,
    /// within about ten minutes of the Observatory's instants (the moon's
    /// longitude here is good to about a tenth of a degree, and it gains half
    /// a degree an hour on the sun). Good for naming the day.
    public static func nextPrincipalPhase(after date: Date) -> (phase: Phase, date: Date) {
        let e0 = Sky.moonElongation(at: date)
        let target = (floor(e0 / 90) + 1) * 90
        let phases: [Phase] = [.new, .firstQuarter, .full, .lastQuarter]
        // The moon gains about 12.2° a day; step a day at a time, then halve.
        func gained(_ t: Date) -> Double {
            let e = Sky.moonElongation(at: t)
            return e < e0 - 1 ? e + 360 : e // past 360° wraps to 0°
        }
        var lo = date, hi = date
        repeat { lo = hi; hi = hi.addingTimeInterval(86_400) } while gained(hi) < target
        while hi.timeIntervalSince(lo) > 30 {
            let mid = lo.addingTimeInterval(hi.timeIntervalSince(lo) / 2)
            if gained(mid) < target { lo = mid } else { hi = mid }
        }
        return (phases[Int(target / 90) % 4], hi)
    }

    /// Whether `body` is above its almanac horizon.
    public static func isUp(_ body: Body, at date: Date, coordinate: Coordinate) -> Bool {
        position(body, at: date, coordinate: coordinate).altitude >= horizon(body)
    }
}
