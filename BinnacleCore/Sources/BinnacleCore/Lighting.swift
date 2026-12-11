import Foundation

/// A colour as red, green and blue strengths, 0…1 each (sums can run over 1).
public struct RGB: Hashable, Sendable {
    public var r: Double
    public var g: Double
    public var b: Double

    public init(_ r: Double, _ g: Double, _ b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    public static let black = RGB(0, 0, 0)
    public static let white = RGB(1, 1, 1)

    public static func + (a: RGB, b: RGB) -> RGB { RGB(a.r + b.r, a.g + b.g, a.b + b.b) }
    public static func * (c: RGB, k: Double) -> RGB { RGB(c.r * k, c.g * k, c.b * k) }

    public static func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB {
        let t = clamp(t, 0, 1)
        return RGB(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t)
    }

    /// Perceived brightness (Rec. 709 weights).
    public var luma: Double { 0.2126 * r + 0.7152 * g + 0.0722 * b }

    /// Each channel held to `lower ... upper`.
    public func clamped(_ lower: Double, _ upper: Double) -> RGB {
        RGB(clamp(r, lower, upper), clamp(g, lower, upper), clamp(b, lower, upper))
    }
}

/// The light the compass sits in, worked out from the real sky over you: the
/// sun by day, its afterglow at dusk, the moon at night, and once it's dark,
/// the binnacle's own lamp. The sky's lights are summed into one key light
/// (a direction, a colour, a strength), plus a fill from everywhere and the lamp.
public struct Lighting: Hashable, Sendable {
    public enum Phase: String, Hashable, Sendable {
        case day, lowSun, twilight, night
    }

    /// Toward the key light, world space (east, north, up), unit length.
    public var key: Vector3
    public var keyColor: RGB
    /// 0…1.
    public var keyIntensity: Double
    /// How spread out the key light is: 0 a point like the sun, 1 the whole sky.
    public var softness: Double
    /// Light from everywhere at once, already scaled by its strength.
    public var ambient: RGB
    /// The binnacle lamp, 0 out … 1 lit. It's fixed to the instrument, not the world.
    public var lamp: Double
    public var phase: Phase
    /// The sun's altitude in degrees, for anything that fades with dusk.
    public var sunAltitude: Double

    public init(key: Vector3, keyColor: RGB, keyIntensity: Double, softness: Double, ambient: RGB, lamp: Double, phase: Phase, sunAltitude: Double) {
        self.key = key.normalized
        self.keyColor = keyColor
        self.keyIntensity = keyIntensity
        self.softness = softness
        self.ambient = ambient
        self.lamp = lamp
        self.phase = phase
        self.sunAltitude = sunAltitude
    }

    /// The lamp sits in the binnacle's hood at ten o'clock, above the card.
    /// Device space, unit length.
    public static let lampDirection = Vector3(-0.55, 0.62, 0.56).normalized
    /// A small oil or filament lamp, about 2,200 K.
    public static let lampColor = RGB(1.0, 0.71, 0.42)

    /// A fixed light from the upper left, for still pictures (share cards,
    /// onboarding) and anywhere the sky isn't known. Pair it with a phone
    /// lying flat and facing north, which makes world and device space agree.
    public static let studio = Lighting(
        key: Vector3(-0.45, 0.55, 0.70),
        keyColor: RGB(1.0, 0.95, 0.87),
        keyIntensity: 0.85,
        softness: 0.35,
        ambient: RGB(0.30, 0.31, 0.34),
        lamp: 0,
        phase: .day,
        sunAltitude: 45
    )

    public static func sky(at date: Date, coordinate: Coordinate) -> Lighting {
        let sun = Sky.sun(at: date, coordinate: coordinate)
        let h = sun.altitude

        struct Source { var direction: Vector3; var color: RGB; var strength: Double; var softness: Double }
        var sources: [Source] = []

        // The sun: from its first limb at the horizon to full strength by 15°,
        // reddened through more air the lower it is.
        let sunStrength = smoothstep(-1.5, 2, h) * (0.45 + 0.55 * smoothstep(2, 15, h))
        let low = RGB.mix(RGB(1.0, 0.56, 0.30), RGB(1.0, 0.80, 0.56), smoothstep(0, 6, h))
        let sunColor = RGB.mix(low, RGB(1.0, 0.96, 0.90), smoothstep(6, 22, h))
        sources.append(Source(direction: sun.direction, color: sunColor, strength: sunStrength, softness: 0.05))

        // Afterglow: a broad, cool light low on the sun's side of the sky, from
        // just before sunset to the end of nautical twilight.
        let glow = smoothstep(-10, -3, h) * (1 - smoothstep(-0.5, 6, h)) * 0.30
        let glowDirection = Sky.Position(azimuth: sun.azimuth, altitude: 16).direction
        sources.append(Source(direction: glowDirection, color: RGB(0.64, 0.62, 0.88), strength: glow, softness: 0.8))

        // The moon, once the day has gone; the fuller, the brighter.
        let moon = Sky.moon(at: date, coordinate: coordinate)
        let lit = Sky.moonIllumination(at: date)
        let moonStrength = (1 - smoothstep(-8, 0, h)) * smoothstep(-1, 8, moon.altitude) * (0.06 + 0.30 * lit)
        sources.append(Source(direction: moon.direction, color: RGB(0.76, 0.83, 0.98), strength: moonStrength, softness: 0.1))

        // The night sky's own faint glow from overhead, so brass never goes black.
        sources.append(Source(direction: .up, color: RGB(0.56, 0.63, 0.82), strength: 0.07, softness: 1))

        var direction = Vector3.zero, color = RGB.black, softness = 0.0, total = 0.0
        for s in sources {
            direction = direction + s.direction * s.strength
            color = color + s.color * s.strength
            softness += s.softness * s.strength
            total += s.strength
        }
        let key = direction.length > 1e-6 ? direction.normalized : .up

        let dayness = smoothstep(-6, 10, h)
        let phase: Phase = h >= 12 ? .day : (h >= -1 ? .lowSun : (h >= -6 ? .twilight : .night))
        return Lighting(
            key: key,
            keyColor: color * (1 / total),
            keyIntensity: min(1, total),
            softness: softness / total,
            ambient: RGB.mix(RGB(0.09, 0.11, 0.16), RGB(0.32, 0.34, 0.38), dayness),
            lamp: 1 - smoothstep(-6, 3, h),
            phase: phase,
            sunAltitude: h
        )
    }

    /// Part of the way toward `other`, for gentle changes of light. The key
    /// direction is blended and re-normalised.
    public func mixed(with other: Lighting, _ t: Double) -> Lighting {
        let t = clamp(t, 0, 1)
        func lerp(_ a: Double, _ b: Double) -> Double { a + (b - a) * t }
        var blended = key * (1 - t) + other.key * t
        if blended.length < 1e-6 { blended = .up }
        return Lighting(
            key: blended,
            keyColor: RGB.mix(keyColor, other.keyColor, t),
            keyIntensity: lerp(keyIntensity, other.keyIntensity),
            softness: lerp(softness, other.softness),
            ambient: RGB.mix(ambient, other.ambient, t),
            lamp: lerp(lamp, other.lamp),
            phase: t < 0.5 ? phase : other.phase,
            sunAltitude: lerp(sunAltitude, other.sunAltitude)
        )
    }
}
