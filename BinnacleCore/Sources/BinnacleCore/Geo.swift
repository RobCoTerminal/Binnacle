import Foundation

/// A point on the Earth in degrees. Kept separate from CoreLocation so the
/// core builds anywhere.
public struct Coordinate: Codable, Hashable, Sendable {
    public var latitude: Double
    public var longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

public enum Geo {
    /// Mean Earth radius in metres.
    public static let earthRadius = 6_371_008.8

    /// Great-circle distance in metres (haversine).
    public static func distance(from a: Coordinate, to b: Coordinate) -> Double {
        let lat1 = radians(a.latitude), lat2 = radians(b.latitude)
        let dLat = lat2 - lat1
        let dLon = radians(b.longitude - a.longitude)
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * earthRadius * asin(min(1, sqrt(h)))
    }

    /// Initial true bearing from `a` to `b`, in degrees, 0 ..< 360.
    public static func bearing(from a: Coordinate, to b: Coordinate) -> Double {
        let lat1 = radians(a.latitude), lat2 = radians(b.latitude)
        let dLon = radians(b.longitude - a.longitude)
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        return normalize(degrees(atan2(y, x)))
    }

    /// Wraps any angle into 0 ..< 360.
    public static func normalize(_ degrees: Double) -> Double {
        guard degrees.isFinite else { return 0 }
        let r = degrees.truncatingRemainder(dividingBy: 360)
        let wrapped = r < 0 ? r + 360 : r
        return wrapped >= 360 ? 0 : wrapped
    }

    /// The shortest signed turn from `a` to `b`, in -180 ..< 180.
    /// Works when `a` is an unwrapped angle outside 0 ..< 360.
    public static func signedDelta(from a: Double, to b: Double) -> Double {
        let d = normalize(b - a)
        return d >= 180 ? d - 360 : d
    }

    /// The compass quarter a bearing falls in: 0 north, 1 east, 2 south, 3 west.
    public static func quarter(of bearing: Double) -> Int {
        Int(normalize(bearing + 45) / 90) % 4
    }

    @inlinable static func radians(_ d: Double) -> Double { d * .pi / 180 }
    @inlinable static func degrees(_ r: Double) -> Double { r * 180 / .pi }
}

/// Turns a stream of compass angles into one continuous angle, so an animated
/// needle swings the short way from 359° to 1° instead of spinning backwards.
public struct AngleUnwrapper: Sendable {
    public private(set) var value: Double?

    public init() {}

    @discardableResult
    public mutating func feed(_ degrees: Double) -> Double {
        guard let current = value else {
            let start = Geo.normalize(degrees)
            value = start
            return start
        }
        let next = current + Geo.signedDelta(from: current, to: degrees)
        value = next
        return next
    }

    public mutating func reset() { value = nil }
}

/// Deterministic random numbers, so each compass keeps the same patina
/// pattern every time it is drawn.
public struct SeededRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// A value in 0 ..< 1.
    public mutating func unit() -> Double {
        Double(next() >> 11) / Double(1 << 53)
    }
}
