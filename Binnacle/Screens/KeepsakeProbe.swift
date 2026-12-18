import SwiftUI
import BinnacleCore

/// `-screen art-probe` (demo only): what the first CI run reads off the screenshot to settle how
/// SwiftUI hands `keepsake` its colour and its normal map (Keepsake.metal). Laid out to fit on one
/// screen of an SE (375 pt wide), as well as the default phone. The swatches are greys, so a
/// screenshot's colour profile can't move them.
/// 1. Six swatches, left to right:
///    - a constant 0.5 grey out of the shader, the reference: 128 if the destination is
///      gamma-encoded, as `keepsake` and Brass.metal assume; 188 if it's linear (then the other
///      swatches read shifted, and the decode of `color` is wrong);
///    - First Watch's normal map at its flat texel, R, G and B: 128, 128, 255 as stored; 55, 55, 255
///      decoded to linear (`keepsake` reads the same texel and handles both, so this records which
///      one CI got); B below 255 (247, say) means a gamut conversion, and then the fallback is the
///      map's raw bytes passed with `Shader.Argument.data(_:)` and sampled by hand (not built);
///    - the texture's width and height over 4096: 684 px reads 43, the file's own pixels; on a 2x
///      phone, 28 means SwiftUI drew the image at the screen's scale first.
/// 2. First Watch at 150 pt, plain beside the shader forced on under the studio light: the faces
///    must match within a level inside the rim (the forced half carries its shadow at the edge).
/// 3. First Watch at 76 pt, the M class as the logbook draws it, under four fixed lights, two by two,
///    each against the plain piece above (the shader's port on Linux predicts these, and in CI run
///    50196529024 the phone matched it within about 1.5 L*): by day (top left), the light low from the
///    right, the bell's right side much brighter than its left (L* +24 right of left); at dusk (top
///    right), dimmer and bluer, its highlights soft; at night (bottom left), the bell's right side
///    brighter again (+15). At this size the ring's bottom dims more than its top under day and night
///    (on the phone, day: top −1.1, bottom −3.5; night: −0.2, −2.7; the port −2.5, −3.9 and −1.4,
///    −3.1); the "top dims more" this note once gave was the L class's. From 80° up (bottom right), the enamel takes a soft spot of gloss toward the
///    light, up and to the right of the bell, and stays dark by the ring (the port: by the ring about
///    +2 L*, the spot about +15). Before stage 2's enamel exponent (384, was 48) it was an even milky
///    veil out to the ring, the enamel by the ring from (23, 37, 61) to (49, 58, 75) on the phone.
///    The normal map's y read wrong: upside down, the bell's outline repeats, mirrored, as bright
///    edges in the enamel; its sign flipped, the bell's left and right figures go off by 5–10 L*
///    (flipped, the port's bell reads day +17.6 right of left, not +24.4).
/// 4. The officers' insignia at 68 and 38 pt by day: the degree ring's moiré on the SE.
struct KeepsakeProbe: View {
    /// Swatch modes in `keepsakeProbe`, left to right: the reference grey, R, G, B, width, height.
    static let swatchModes: [Float] = [5, 0, 1, 2, 3, 4]
    /// The pair's span: still the L class, and two frames (150 / 0.86 each) fit an SE's width.
    static let pairSpan: CGFloat = 150

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if let art = KeepsakeArt.entry(.pin(.firstWatch)) {
                    let large = art.classes[0]
                    let frame = Self.pairSpan / KeepsakeArt.fill
                    HStack(spacing: 6) {
                        ForEach(Self.swatchModes, id: \.self) { mode in swatch(art, large, mode: mode) }
                    }
                    HStack(spacing: 0) {
                        Image(art.piece(large)).resizable().interpolation(.high)
                            .frame(width: frame, height: frame)
                        ArtPiece(entry: art, size: Self.pairSpan, light: .studio, height: 0, alwaysRelit: true)
                            .frame(width: frame, height: frame)
                    }
                    HStack(spacing: 16) {
                        VStack(spacing: 20) {
                            HStack(spacing: 20) { lit(art, 0); lit(art, 1) }
                            HStack(spacing: 20) { lit(art, 2); lit(art, 3) }
                        }
                        VStack(spacing: 20) {
                            RankInsignia(tier: 9, size: 68, light: Self.lights[0])
                            RankInsignia(tier: 9, size: 38, light: Self.lights[0])
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 16)
        }
        .background(Palette.navyDeep)
    }

    /// Modes 0–2: the flat texel's R, G or B; 3 and 4: the texture's width and height over 4096;
    /// 5: the reference grey.
    private func swatch(_ art: KeepsakeArt.Entry, _ size: KeepsakeArt.SizeClass, mode: Float) -> some View {
        Rectangle().fill(Color.white).frame(width: 48, height: 48)
            .colorEffect(ShaderLibrary.keepsakeProbe(.image(Image(art.normals(size))), .float(mode)))
    }

    private func lit(_ art: KeepsakeArt.Entry, _ i: Int) -> some View {
        ArtPiece(entry: art, size: 76, light: Self.lights[i], height: Relief.Pin.pin)
    }

    /// The art study's three skies (BinnacleCore's `Instrument.compose`, the phone 50° from flat),
    /// and the day's sun 80° up, near the face's normal.
    static let lights: [PinLight] = {
        func light(_ d: Vector3, _ key: RGB, _ intensity: Double, _ soft: Double, _ shadow: Double, _ brass: RGB) -> PinLight {
            var l = PinLight.studio
            l.light = d.normalized; l.keyColor = key; l.keyIntensity = intensity
            l.softness = soft; l.shadowStrength = shadow; l.brassLight = brass
            return l
        }
        let high = 80 * Double.pi / 180
        return [light(Vector3(0.793, 0.506, 0.340), RGB(0.98, 0.94, 0.88), 1.0, 0.10, 0.46, RGB(0.84, 0.84, 0.86)),
                light(Vector3(-0.683, -0.027, 0.730), RGB(0.64, 0.64, 0.88), 0.38, 0.78, 0.62, RGB(0.5, 0.5, 0.5)),
                light(Vector3(0.441, 0.459, 0.771), RGB(0.72, 0.8, 0.96), 0.44, 0.24, 0.68, RGB(0.5, 0.5, 0.56)),
                light(Vector3(0, cos(high), sin(high)), RGB(0.98, 0.94, 0.88), 1.0, 0.10, 0.46, RGB(0.84, 0.84, 0.86))]
    }()
}
