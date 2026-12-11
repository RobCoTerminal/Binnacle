import Foundation

extension Instrument.Pose {
    /// The pose as the brass shaders read it (`brass::unpack` in
    /// `Binnacle/Design/Brass.metal`, `unpackLit` in `design/instrument.html`):
    /// 24 values, colours linear. `docs/metal-spec.md` §3.1 lists them.
    ///
    /// - Parameters:
    ///   - patina: 0 new brass … 1 old.
    ///   - serial: the compass's serial number. Each serial weathers its own
    ///     way; the seed is fixed per compass and never animated.
    ///   - pixel: one device pixel in glass radii, 1 / (displayScale × R in points).
    ///     It sets the shaders' filter widths.
    public func brassLight(patina: Double, serial: Int, pixel: Double) -> [Double] {
        let k = keyColor * keyIntensity
        let lampDir = Lighting.lampDirection
        // What the card would get without its legibility floor. The ratio is
        // the eye adaptation the card already has, taken as a scale on linear
        // light. The card itself is drawn with colorMultiply, which scales its
        // sRGB-encoded colour, so away from cardLight 1 the brass is exposed
        // brighter than the card (docs/metal-spec.md §13).
        let onCard = ambient + keyColor * (keyIntensity * max(0, light.z))
            + Lighting.lampColor * (lamp * max(0, lampDir.z))
        let exposure = cardLight.luma / max(onCard.luma, 0.05)
        // What the card shows, for its reflections in the brass: ivory #ECE3CE
        // under the card's light, decoded to linear.
        func linear(_ x: Double) -> Double { x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
        let ivory = RGB(0xEC / 255.0, 0xE3 / 255.0, 0xCE / 255.0)
        let card = RGB(
            linear(min(1, ivory.r * cardLight.r)),
            linear(min(1, ivory.g * cardLight.g)),
            linear(min(1, ivory.b * cardLight.b))
        )
        let seed = (Double(max(0, serial)) * 0.6180339887).truncatingRemainder(dividingBy: 1) * 64
        return [
            light.x, light.y, light.z,
            eye.x, eye.y, eye.z,
            up.x, up.y, up.z,
            k.r, k.g, k.b,
            ambient.r, ambient.g, ambient.b,
            lamp, softness, exposure,
            card.r, card.g, card.b,
            patina, seed, pixel,
        ]
    }
}
