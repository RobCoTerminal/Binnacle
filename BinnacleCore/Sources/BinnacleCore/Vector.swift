import Foundation

/// A point or direction in the plane of the screen, in device space:
/// x toward the right edge, y toward the top edge.
public struct Vector2: Hashable, Sendable {
    public var x: Double
    public var y: Double

    public init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }

    public static let zero = Vector2(0, 0)

    public var length: Double { (x * x + y * y).squareRoot() }

    public static func + (a: Vector2, b: Vector2) -> Vector2 { Vector2(a.x + b.x, a.y + b.y) }
    public static func - (a: Vector2, b: Vector2) -> Vector2 { Vector2(a.x - b.x, a.y - b.y) }
    public static func * (a: Vector2, k: Double) -> Vector2 { Vector2(a.x * k, a.y * k) }
    public static func * (k: Double, a: Vector2) -> Vector2 { Vector2(a.x * k, a.y * k) }
    public static func += (a: inout Vector2, b: Vector2) { a = a + b }
    public static func -= (a: inout Vector2, b: Vector2) { a = a - b }

    public func dot(_ o: Vector2) -> Double { x * o.x + y * o.y }

    /// The same direction, at most `limit` long.
    public func clamped(to limit: Double) -> Vector2 {
        let l = length
        return l > limit && l > 0 ? self * (limit / l) : self
    }

    /// Unit length, or zero if there's no direction to keep.
    public var normalized: Vector2 {
        let l = length
        return l > 1e-12 ? self * (1 / l) : .zero
    }
}

/// A direction in space. In device space the axes are Core Motion's: x toward
/// the right edge of the screen, y toward its top edge, z out of the glass
/// toward your eye. In world space they are east, north and up.
public struct Vector3: Hashable, Sendable {
    public var x: Double
    public var y: Double
    public var z: Double

    public init(_ x: Double, _ y: Double, _ z: Double) {
        self.x = x
        self.y = y
        self.z = z
    }

    public static let zero = Vector3(0, 0, 0)
    public static let up = Vector3(0, 0, 1)

    public var length: Double { (x * x + y * y + z * z).squareRoot() }
    public var xy: Vector2 { Vector2(x, y) }

    public static func + (a: Vector3, b: Vector3) -> Vector3 { Vector3(a.x + b.x, a.y + b.y, a.z + b.z) }
    public static func - (a: Vector3, b: Vector3) -> Vector3 { Vector3(a.x - b.x, a.y - b.y, a.z - b.z) }
    public static func * (a: Vector3, k: Double) -> Vector3 { Vector3(a.x * k, a.y * k, a.z * k) }
    public static func * (k: Double, a: Vector3) -> Vector3 { Vector3(a.x * k, a.y * k, a.z * k) }
    public static prefix func - (a: Vector3) -> Vector3 { Vector3(-a.x, -a.y, -a.z) }

    public func dot(_ o: Vector3) -> Double { x * o.x + y * o.y + z * o.z }

    public func cross(_ o: Vector3) -> Vector3 {
        Vector3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x)
    }

    /// Unit length, or zero if there's no direction to keep.
    public var normalized: Vector3 {
        let l = length
        return l > 1e-12 ? self * (1 / l) : .zero
    }
}

/// Hermite smoothstep: 0 at or below `edge0`, 1 at or above `edge1`.
@inlinable
public func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
    guard edge1 != edge0 else { return x < edge0 ? 0 : 1 }
    let t = min(1, max(0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3 - 2 * t)
}

@inlinable
func clamp(_ x: Double, _ lower: Double, _ upper: Double) -> Double {
    min(upper, max(lower, x))
}
