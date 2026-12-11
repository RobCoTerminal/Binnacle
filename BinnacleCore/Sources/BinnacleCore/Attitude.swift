import Foundation

/// How the phone sits in the world: world up, north and east, each written in
/// device space. Built from Core Motion's gravity vector and a true heading, so
/// a light fixed in the world can be turned into a light on the screen.
public struct DeviceAttitude: Hashable, Sendable {
    /// World up, device space, unit length.
    public let up: Vector3
    /// True north along the ground, device space, unit length.
    public let north: Vector3
    /// East along the ground, device space, unit length.
    public let east: Vector3

    /// - Parameters:
    ///   - gravity: Core Motion's gravity in device space, any length. It points
    ///     down, so a phone lying face-up reads (0, 0, -1).
    ///   - heading: The way the phone faces, in degrees clockwise from true north.
    public init(gravity: Vector3, heading: Double) {
        var up = (-gravity).normalized
        if up.length < 0.5 { up = .up }

        // "Facing" is the top edge laid flat along the ground. Adding the back of
        // the phone (−z) keeps it defined from lying flat to standing upright,
        // since the two agree for any lean toward or away from you.
        func flatten(_ v: Vector3) -> Vector3 { v - up * v.dot(up) }
        var forward = flatten(Vector3(0, 1, 0)) + flatten(Vector3(0, 0, -1))
        if forward.length < 1e-6 { forward = flatten(Vector3(0, 1, 0)) }
        if forward.length < 1e-6 { forward = flatten(Vector3(1, 0, 0)).cross(up) }
        forward = forward.normalized
        let right = forward.cross(up)

        let r = heading * .pi / 180
        self.up = up
        self.north = forward * cos(r) - right * sin(r)
        self.east = forward * sin(r) + right * cos(r)
    }

    /// Lying face-up on a table.
    public static func flat(heading: Double) -> DeviceAttitude {
        DeviceAttitude(gravity: Vector3(0, 0, -1), heading: heading)
    }

    /// A world direction (east, north, up) in device space.
    public func toDevice(_ world: Vector3) -> Vector3 {
        east * world.x + north * world.y + up * world.z
    }

    /// A device-space direction in world space (east, north, up).
    public func toWorld(_ device: Vector3) -> Vector3 {
        Vector3(device.dot(east), device.dot(north), device.dot(up))
    }

    /// How far the screen leans from lying face-up, in degrees: 0 flat, 90 upright.
    public var tilt: Double { acos(clamp(up.z, -1, 1)) * 180 / .pi }
}
