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

    /// How far the moon stands east of the sun along the ecliptic, in degrees
    /// 0 ..< 360: 0 at new moon, 90 at first quarter, 180 full, 270 last quarter.
    public static func moonElongation(at date: Date) -> Double {
        let d = days(since2000: date)
        return Geo.normalize((moonLongitude(d) - sunLongitude(d)) / rad)
    }

    /// The sun's ecliptic longitude of date, degrees 0 ..< 360: 270 at the
    /// December solstice, 90 at the June one.
    public static func sunLongitude(at date: Date) -> Double {
        Geo.normalize(sunLongitude(days(since2000: date)) / rad)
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

    /// Greenwich mean sidereal time less the west longitude: the local
    /// sidereal time, radians (Meeus, eq. 12.4, in days).
    private static func siderealTime(_ d: Double, westLongitude lw: Double) -> Double {
        rad * (280.460_618_37 + 360.985_647_366_29 * d) - lw
    }

    /// The sun's ecliptic longitude, radians: its mean longitude of date and
    /// the equation of the centre (Meeus, ch. 25). Of date, like the moon's
    /// and the sidereal time, so the three agree; measured from the fixed
    /// J2000 equinox, as these were before, everything ran half a degree late
    /// by 2026, two minutes on a moonrise.
    private static func sunLongitude(_ d: Double) -> Double {
        let m = rad * (357.529_11 + 0.985_600_28 * d) // mean anomaly
        let centre = 1.914_602 * sin(m) + 0.019_993 * sin(2 * m) + 0.000_289 * sin(3 * m)
        return rad * (280.466_46 + 0.985_647_36 * d + centre)
    }

    /// The moon's ecliptic longitude and latitude (radians) and distance
    /// (kilometres), from Meeus's mean elements and the largest periodic terms
    /// of his tables 47.A and 47.B (Astronomical Algorithms, 2nd ed., ch. 47):
    /// good to about a fifth of a degree, where the equation of the centre
    /// alone was off by up to two degrees, which put moonrise a quarter of an
    /// hour out.
    private static func moonEcliptic(_ d: Double) -> (longitude: Double, latitude: Double, distance: Double) {
        let meanLongitude = 218.316_447_7 + 13.176_396_48 * d
        let elongation = rad * (297.850_192_1 + 12.190_749_12 * d) // D
        let sunAnomaly = rad * (357.529_109_2 + 0.985_600_28 * d) // M
        let anomaly = rad * (134.963_396_4 + 13.064_992_95 * d) // M′
        let argument = rad * (93.272_095_0 + 13.229_350_24 * d) // F
        let (dd, m, mm, f) = (elongation, sunAnomaly, anomaly, argument)
        let longitude = meanLongitude
            + 6.288_774 * sin(mm)
            + 1.274_027 * sin(2 * dd - mm) // evection
            + 0.658_314 * sin(2 * dd) // variation
            + 0.213_618 * sin(2 * mm)
            - 0.185_116 * sin(m) // annual equation
            - 0.114_332 * sin(2 * f)
            + 0.058_793 * sin(2 * dd - 2 * mm)
            + 0.057_066 * sin(2 * dd - m - mm)
            + 0.053_322 * sin(2 * dd + mm)
            + 0.045_758 * sin(2 * dd - m)
            - 0.040_923 * sin(m - mm)
            - 0.034_720 * sin(dd) // parallactic inequality
            - 0.030_383 * sin(m + mm)
        let latitude = 5.128_122 * sin(f)
            + 0.280_602 * sin(mm + f)
            + 0.277_693 * sin(mm - f)
            + 0.173_237 * sin(2 * dd - f)
            + 0.055_413 * sin(2 * dd - mm + f)
            + 0.046_271 * sin(2 * dd - mm - f)
            + 0.032_573 * sin(2 * dd + f)
            + 0.017_198 * sin(2 * mm + f)
        let distance = 385_000.56
            - 20_905.355 * cos(mm)
            - 3_699.111 * cos(2 * dd - mm)
            - 2_955.968 * cos(2 * dd)
            - 569.925 * cos(2 * mm)
        return (rad * longitude, rad * latitude, distance)
    }

    private static func moonLongitude(_ d: Double) -> Double { moonEcliptic(d).longitude }

    private static func sunCoordinates(_ d: Double) -> Equatorial {
        let l = sunLongitude(d)
        return Equatorial(rightAscension: rightAscension(l, 0), declination: declination(l, 0), distance: 149_598_000)
    }

    private static func moonCoordinates(_ d: Double) -> Equatorial {
        let (l, b, distance) = moonEcliptic(d)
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
