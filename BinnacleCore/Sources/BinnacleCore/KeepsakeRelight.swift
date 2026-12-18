import Foundation

/// How the generated keepsakes (design/art/) take the room's light: the CPU side of `keepsake` in
/// Binnacle/Design/Keepsake.metal. The pieces were painted under one light; every light is turned
/// about the face's normal by the fixed angle that takes the studio light's azimuth onto the painted
/// one (26°, clockwise), each keeping its height. So under the studio light the shader gives back
/// each piece exactly as approved, and away from it the painted light moves with the room's, a
/// steady 26° clockwise of it. design/art/README.md has the model; docs/instrument.md ("Keepsakes").
public enum KeepsakeRelight {
    /// The azimuth the set was painted in, degrees clockwise from up, measured on the fourteen
    /// masters (SD 6.6°). They measured its height as 40°; the shader and catalog.py's gilt fit take
    /// it at the studio light's own height (44°), so the turn can be about the face's normal alone.
    public static let paintedAzimuth = 346.0

    /// One light as a keepsake reads it: what `PinLight` carries.
    public struct Light: Equatable, Sendable {
        public var direction: Vector3
        public var keyColor: RGB
        public var keyIntensity: Double
        public var softness: Double
        public var shadowStrength: Double
        public var brassLight: RGB

        public init(direction: Vector3, keyColor: RGB, keyIntensity: Double, softness: Double, shadowStrength: Double, brassLight: RGB) {
            self.direction = direction
            self.keyColor = keyColor
            self.keyIntensity = keyIntensity
            self.softness = softness
            self.shadowStrength = shadowStrength
            self.brassLight = brassLight
        }
    }

    /// The turn about the face's normal that takes `a`'s azimuth onto `b`'s: every light keeps its
    /// height, and an overhead light stays overhead. Device space, y up; rows of the matrix.
    public static func azimuthTurn(from a: Vector3, to b: Vector3) -> (Vector3, Vector3, Vector3) {
        let d = atan2(b.y, b.x) - atan2(a.y, a.x)
        let c = cos(d), s = sin(d)
        return (Vector3(c, -s, 0), Vector3(s, c, 0), Vector3(0, 0, 1))
    }

    /// `v` in the frame the set was painted in: turned as `pack` turns every light, by the angle that
    /// takes `studio`'s azimuth onto `paintedAzimuth`. Also for what's drawn in code on a generated
    /// piece (the insignia's studs), so its highlights sit with the piece's.
    public static func inPaintedFrame(_ v: Vector3, studio: Vector3) -> Vector3 {
        let a = paintedAzimuth * .pi / 180
        let m = azimuthTurn(from: studio, to: Vector3(sin(a), cos(a), 0))
        return Vector3(m.0.dot(v), m.1.dot(v), m.2.dot(v)).normalized
    }

    /// The 23 values `keepsake` reads, in its order. `studio` is the light the cards use
    /// (`PinLight.studio`): its azimuth is the one turned onto `paintedAzimuth`. `giltFit` is the
    /// piece's a.rgb, b.rgb from the catalog; `walls` is how dark Increase Contrast takes the line
    /// where enamel meets metal (0 off; stage 1 darkened the relief's walls, hence the name). The
    /// tint is held at 1 or below, as `Color(rgb:)` holds every code-drawn pin's and the studs': a
    /// generated piece is never lit brighter than approved (Claude's default).
    public static func pack(room: Light, studio: Light, giltFit: [Double], wax: Bool, walls: Double) -> [Float] {
        let r = inPaintedFrame(room.direction, studio: studio.direction)
        let s = inPaintedFrame(studio.direction, studio: studio.direction)
        // Ratios of equal numbers are exactly 1, so the studio light packs to exact neutrals.
        func ratio(_ a: Double, _ b: Double) -> Double { b > 1e-9 ? a / b : 1 }
        let strength = ratio(room.keyIntensity, studio.keyIntensity)
        let kf = RGB(strength * ratio(room.keyColor.r, studio.keyColor.r),
                     strength * ratio(room.keyColor.g, studio.keyColor.g),
                     strength * ratio(room.keyColor.b, studio.keyColor.b))
        let shadowRule = ratio(0.35 + 0.65 * room.shadowStrength, 0.35 + 0.65 * studio.shadowStrength)
        let rt = room.brassLight.clamped(0.9, 1.15), st = studio.brassLight.clamped(0.9, 1.15)
        let fit = giltFit.count == 6 ? giltFit : Array(repeating: 0, count: 6)
        let values: [Double] = [r.x, r.y, r.z, s.x, s.y, s.z, room.softness, studio.softness,
                                kf.r, kf.g, kf.b, shadowRule,
                                min(1, ratio(rt.r, st.r)), min(1, ratio(rt.g, st.g)), min(1, ratio(rt.b, st.b)), walls]
            + fit + [wax ? 1 : 0]
        return values.map(Float.init)
    }
}
