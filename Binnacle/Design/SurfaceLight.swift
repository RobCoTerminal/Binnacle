import SwiftUI
import BinnacleCore

extension Color {
    /// A light level or tint from the core as a colour. Channels are held to 0…1.
    init(rgb: RGB, opacity: Double = 1) {
        let c = rgb.clamped(0, 1)
        self.init(.sRGB, red: c.r, green: c.g, blue: c.b, opacity: opacity)
    }
}

extension Vector2 {
    /// A device-space offset (y up) as a screen offset in points (y down).
    func screen(_ scale: CGFloat) -> CGSize {
        CGSize(width: CGFloat(x) * scale, height: CGFloat(-y) * scale)
    }

    /// A device-space position (y up), in fractions of a radius, as a unit point
    /// in a square frame whose centre is the origin.
    var unitPoint: UnitPoint {
        UnitPoint(x: 0.5 + x / 2, y: 0.5 - y / 2)
    }
}

/// How the flat things around the compass (the nameplate, the wool, the
/// buttons) are lit: the instrument's own light, without its moving parts.
struct SurfaceLight: Equatable {
    /// Toward the key light, device space (y up), unit length.
    var light: Vector3
    var keyColor: RGB
    var keyIntensity: Double
    var ambient: RGB
    var lamp: Double
    var softness: Double
    var shadowStrength: Double
    /// Multiply brass by this.
    var brassLight: RGB

    init(pose: Instrument.Pose) {
        light = pose.light
        keyColor = pose.keyColor
        keyIntensity = pose.keyIntensity
        ambient = pose.ambient
        lamp = pose.lamp
        softness = pose.softness
        shadowStrength = pose.shadowStrength
        brassLight = pose.brassLight
    }

    /// The fixed upper-left light used for still pictures and previews.
    static let studio = SurfaceLight(pose: .still(card: 0, pointer: nil))

    /// The direction the light comes from on screen, in degrees clockwise from three o'clock.
    var lightAngle: Double { -atan2(light.y, light.x) * 180 / .pi }

    /// How squarely the light falls on a flat face: 1 straight on, 0 grazing or behind.
    var facing: Double { max(0, light.z) }

    /// Where the shadow of something `height` above a surface falls, device
    /// space, in the same units as `height`. The same rule as the instrument's.
    func shadow(height: Double) -> Vector2 {
        (light.xy * (-height / max(light.z, 0.3))).clamped(to: 2.5 * height)
    }

    /// Part of the way toward `other`.
    func mixed(toward other: SurfaceLight, _ t: Double) -> SurfaceLight {
        let t = min(1, max(0, t))
        func lerp(_ a: Double, _ b: Double) -> Double { a + (b - a) * t }
        var next = self
        let blended = light * (1 - t) + other.light * t
        next.light = blended.length > 1e-6 ? blended.normalized : other.light
        next.keyColor = RGB.mix(keyColor, other.keyColor, t)
        next.keyIntensity = lerp(keyIntensity, other.keyIntensity)
        next.ambient = RGB.mix(ambient, other.ambient, t)
        next.lamp = lerp(lamp, other.lamp)
        next.softness = lerp(softness, other.softness)
        next.shadowStrength = lerp(shadowStrength, other.shadowStrength)
        next.brassLight = RGB.mix(brassLight, other.brassLight, t)
        return next
    }

    /// True when the change would show on a large flat surface.
    func isVisiblyDifferent(from o: SurfaceLight) -> Bool {
        func far(_ a: Double, _ b: Double) -> Bool { abs(a - b) > 0.004 }
        func far(_ a: RGB, _ b: RGB) -> Bool { far(a.r, b.r) || far(a.g, b.g) || far(a.b, b.b) }
        return (light - o.light).length > 0.004
            || far(keyColor, o.keyColor) || far(keyIntensity, o.keyIntensity)
            || far(ambient, o.ambient) || far(lamp, o.lamp)
            || far(softness, o.softness) || far(shadowStrength, o.shadowStrength)
            || far(brassLight, o.brassLight)
    }
}
