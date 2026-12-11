import Foundation

/// Where the sun and moon stand for an observer, from the standard
/// low-precision almanac formulas. They're good to well under a degree for the
/// sun and about a degree for the moon, which is plenty to light a compass.
public enum Sky {
    public struct Position: Hashable, Sendable {
        /// Degrees clockwise from true north.
        public var azimuth: Double
        /// Degrees above the horizon; negative below it.
        public var altitude: Double

        public init(azimuth: Double, altitude: Double) {
            self.azimuth = azimuth
            self.altitude = altitude
        }

        /// Unit vector toward it, world space (east, north, up).
        public var direction: Vector3 {
            let az = azimuth * .pi / 180, alt = altitude * .pi / 180
            return Vector3(cos(alt) * sin(az), cos(alt) * cos(az), sin(alt))
        }
    }

    public static func sun(at date: Date, coordinate: Coordinate) -> Position {
        let d = days(since2000: date)
        return horizontal(sunCoordinates(d), days: d, coordinate: coordinate)
    }

    public static func moon(at date: Date, coordinate: Coordinate) -> Position {
        let d = days(since2000: date)
        return horizontal(moonCoordinates(d), days: d, coordinate: coordinate)
    }

    /// The lit fraction of the moon's disc: 0 at new moon, 1 at full.
    public static func moonIllumination(at date: Date) -> Double {
        let d = days(since2000: date)
        let s = sunCoordinates(d), m = moonCoordinates(d)
        let cosPhi = sin(s.declination) * sin(m.declination)
            + cos(s.declination) * cos(m.declination) * cos(s.rightAscension - m.rightAscension)
        let phi = acos(clamp(cosPhi, -1, 1))
        let inc = atan2(s.distance * sin(phi), m.distance - s.distance * cos(phi))
        return (1 + cos(inc)) / 2
    }

    // MARK: Almanac

    private static let rad = Double.pi / 180
    /// Obliquity of the ecliptic.
    private static let obliquity = 23.4397 * rad

    private struct Equatorial {
        var rightAscension: Double
        var declination: Double
        /// Kilometres.
        var distance: Double
    }

    /// Days since the J2000 epoch (2000-01-01 12:00 TT, near enough UTC here).
    private static func days(since2000 date: Date) -> Double {
        date.timeIntervalSince1970 / 86_400 - 0.5 + 2_440_588 - 2_451_545
    }

    private static func rightAscension(_ l: Double, _ b: Double) -> Double {
        atan2(sin(l) * cos(obliquity) - tan(b) * sin(obliquity), cos(l))
    }

    private static func declination(_ l: Double, _ b: Double) -> Double {
        asin(sin(b) * cos(obliquity) + cos(b) * sin(obliquity) * sin(l))
    }

    private static func siderealTime(_ d: Double, westLongitude lw: Double) -> Double {
        rad * (280.16 + 360.985_623_5 * d) - lw
    }

    private static func sunCoordinates(_ d: Double) -> Equatorial {
        let m = rad * (357.5291 + 0.985_600_28 * d) // mean anomaly
        let centre = rad * (1.9148 * sin(m) + 0.02 * sin(2 * m) + 0.0003 * sin(3 * m))
        let l = m + centre + rad * 102.9372 + .pi // ecliptic longitude, via the perihelion
        return Equatorial(rightAscension: rightAscension(l, 0), declination: declination(l, 0), distance: 149_598_000)
    }

    private static func moonCoordinates(_ d: Double) -> Equatorial {
        let meanLongitude = rad * (218.316 + 13.176_396 * d)
        let meanAnomaly = rad * (134.963 + 13.064_993 * d)
        let meanDistance = rad * (93.272 + 13.229_350 * d)
        let l = meanLongitude + rad * 6.289 * sin(meanAnomaly)
        let b = rad * 5.128 * sin(meanDistance)
        let distance = 385_001 - 20_905 * cos(meanAnomaly)
        return Equatorial(rightAscension: rightAscension(l, b), declination: declination(l, b), distance: distance)
    }

    private static func horizontal(_ e: Equatorial, days d: Double, coordinate c: Coordinate) -> Position {
        let lw = rad * -c.longitude
        let phi = rad * c.latitude
        let hourAngle = siderealTime(d, westLongitude: lw) - e.rightAscension
        let altitude = asin(sin(phi) * sin(e.declination) + cos(phi) * cos(e.declination) * cos(hourAngle))
        // Measured from south, positive toward the west; turned into a compass bearing.
        let fromSouth = atan2(sin(hourAngle), cos(hourAngle) * sin(phi) - tan(e.declination) * cos(phi))
        return Position(azimuth: Geo.normalize(fromSouth / rad + 180), altitude: altitude / rad)
    }
}
