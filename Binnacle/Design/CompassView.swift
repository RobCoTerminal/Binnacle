import SwiftUI
import BinnacleCore

/// The instrument. A lathe-turned brass bezel that tarnishes and greens with
/// use, a dark bowl, an ivory card that floats to north, a turned brass crown
/// over the pivot, and a brass pointer set on the card at the pub's bearing.
/// Walk so the pointer sits under the red lubber line.
///
/// It draws one `Instrument.Pose` and keeps no state of its own: the card's
/// swing, the light and every shadow come from the pose. The printed and
/// engraved parts are separate views with plain stored properties, so a new
/// pose only turns, moves and tints them; their drawing isn't redone each frame.
///
/// With shaders the brass (bezel, crown, pointer and the lubber mark on the
/// bezel) is lit per pixel by `Brass.metal` (docs/metal-spec.md), in the app
/// and on the share cards, since CI's probe (run 50236439048) showed
/// ImageRenderer draws them. Without them it's the painted brass, kept as the
/// cards' fallback (`CardLayout.compassShaders`).
struct CompassView: View {
    var pose: Instrument.Pose
    var isOnCourse: Bool = false
    /// 0 is new brass, 1 is a compass that has seen a lot of harbours.
    var patina: Double
    /// Engraved on the bezel after BINNACLE, and the seed of the brass's
    /// weathering. Nil for a compass that mustn't say whose it is (the
    /// Rendezvous card): BINNACLE alone, with a small engraved star where the
    /// number was, and the weathering seeded as serial 0.
    var serial: Int?
    /// false: no Metal shader effects, the painted brass.
    var usesShaders: Bool = true
    /// A picture for other people (a share card): drawn as anyone would see
    /// it, not as this phone's Increase Contrast and Reduce Transparency
    /// would draw it for its owner (inked letters, an outlined lubber mark, a
    /// clearer crystal).
    var forPicture = false

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparencySetting
    @Environment(\.colorSchemeContrast) private var contrastSetting
    @Environment(\.displayScale) private var displayScale

    /// The phone's settings, or none for a picture (`forPicture`).
    private var reduceTransparency: Bool { reduceTransparencySetting && !forPicture }
    private var increasedContrast: Bool { contrastSetting == .increased && !forPicture }

    /// The glass's radius (and the bowl's) as a fraction of the compass's full width.
    static let glassFraction: CGFloat = 0.43

    /// Heights over the surface below, as fractions of the compass's radius.
    /// See "Heights" in docs/instrument.md.
    private enum Height {
        static let instrument = 0.10
        static let wall = 0.06
        static let card = 0.04
        /// The painted centre cap, drawn only without shaders.
        static let cap = 0.03
        /// The turned crown over the pivot (docs/metal-spec.md §4.2): its top,
        /// the top of its bead and its skirt's foot. Its one cast shadow is
        /// swept from the skirt's disc to the bead's, each at its own height.
        static let crownApex = 0.083
        static let crownBead = 0.053
        static let crownSkirt = 0.021
        static let pointer = 0.018
    }

    var body: some View {
        GeometryReader { proxy in
            let d = min(proxy.size.width, proxy.size.height)
            let r = d / 2
            let glass = d * Self.glassFraction
            // Increase Contrast keeps the engraving and the lubber mark legible
            // whatever the brass is mirroring: the letters in solid ink, the
            // mark outlined.
            let highContrast = increasedContrast
            // A small dial at 2x gets the same ink. Once a device pixel passes
            // 0.0033 R, `brassBezel` fades the letters' cut walls out, and the
            // wax floor alone drops the mask's thinnest strokes: on the iPhone
            // SE's 299 pt dial TRUE read TILE, and on its 265 pt harbour dial
            // the serial 0417 read 6417 (run 49521666926). At the default text
            // size the 17 Pro and Pro Max, at 3x, keep their cut letters.
            let wallsFade = brassPixel(glass: glass) > Self.wallsFadeFrom
            let lit = brassLight(glass: glass)
            ZStack {
                instrumentShadow(d: d)

                if usesShaders {
                    BrassBezel(serial: serial ?? 0, lit: lit, glass: glass, pixel: 1 / max(displayScale, 1), inked: highContrast || wallsFade)
                        .frame(width: d, height: d)
                        .environment(\.bezelNumbered, serial != nil)
                } else {
                    CompassBezel(
                        patina: patina,
                        serial: serial,
                        sheenAngle: pose.sheenAngle,
                        sheenContrast: pose.sheenContrast,
                        lightAngle: pose.lightAngle,
                        facing: pose.facing,
                        onFace: Self.onFace(pose.light),
                        lean: Self.lean(pose.light),
                        brassLight: pose.brassLight
                    )
                    .frame(width: d, height: d)
                }

                underGlass(d: d)

                if usesShaders {
                    LubberPyramid(lit: lit, glass: glass, r: r, outlined: highContrast)
                        .frame(width: r * 0.075, height: r * 0.055)
                        .offset(y: -r * 0.915)
                } else {
                    BezelMark(lightAngle: pose.lightAngle, lean: Self.lean(pose.light))
                        .frame(width: r * 0.075, height: r * 0.055)
                        .offset(y: -r * 0.915)
                        .colorMultiply(Color(rgb: pose.brassLight))
                }

                crystalLayer(d: d)

                rimCatch(d: d)
            }
            .frame(width: d, height: d)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    // MARK: Layers

    /// The whole instrument's shadow on the wool, from its height over it.
    private func instrumentShadow(d: CGFloat) -> some View {
        let r = d / 2
        let fall = pose.shadow(height: Height.instrument).screen(r)
        let darkness = 0.6 * (0.35 + 0.65 * pose.shadowStrength)
        let blur = r * CGFloat(0.05 + 0.06 * pose.softness)
        return Circle()
            .fill(Color.black.opacity(darkness))
            .frame(width: d * 0.96, height: d * 0.96)
            .blur(radius: blur)
            .offset(fall)
            .accessibilityHidden(true)
    }

    /// Everything seen through the glass, clipped to it and, with shaders,
    /// bent by its thick edge. Only the edge bends: the card's face is left alone.
    @ViewBuilder
    private func underGlass(d: CGFloat) -> some View {
        let glass = d * Self.glassFraction
        let content = underGlassContent(d: d)
            .frame(width: glass * 2, height: glass * 2)
            .clipShape(Circle())
            .accessibilityHidden(true)
        if usesShaders {
            let strength: CGFloat = (reduceTransparency || increasedContrast) ? 0 : 0.018
            let reach = glass * strength * 1.2 + 2
            content.layerEffect(
                ShaderLibrary.lens(
                    .float2(glass, glass),
                    .float(glass),
                    .float(strength),
                    .float(0.04)
                ),
                maxSampleOffset: CGSize(width: reach, height: reach),
                isEnabled: strength > 0
            )
        } else {
            content
        }
    }

    private func underGlassContent(d: CGFloat) -> some View {
        let r = d / 2
        let glass = d * Self.glassFraction
        let floorShift = pose.floorShift.screen(glass)
        let cardFall = pose.shadow(height: Height.card).screen(r)
        let shift = pose.cardShift.screen(glass)
        let cardShade = 0.4 * (0.3 + 0.7 * pose.shadowStrength)
        let cardBlur = r * CGFloat(0.015 + 0.03 * pose.softness)
        return ZStack {
            // The bowl's dark wall, so the floor can slide under it without a gap.
            Circle().fill(Color.black)

            CompassBowl()
                .frame(width: glass * 2, height: glass * 2)
                .offset(floorShift)

            // The card's shadow on the bowl floor.
            Circle()
                .fill(Color.black.opacity(cardShade))
                .frame(width: d * 0.80, height: d * 0.80)
                .blur(radius: cardBlur)
                .offset(x: cardFall.width + floorShift.width, y: cardFall.height + floorShift.height)

            if usesShaders {
                // The brass takes the lamp in its own shader, so the lamp's
                // pool goes under it: on the bowl's floor here, and on the
                // card inside the assembly.
                lampLight(d: d)

                brassCardAssembly(d: d)
                    .offset(shift)

                wallShadow(d: d)
            } else {
                cardAssembly(d: d)
                    .offset(shift)

                wallShadow(d: d)

                lampLight(d: d)
            }

            LubberMark(isOnCourse: isOnCourse, light: pose.cardLight)
                .frame(width: max(2, r * 0.02), height: r * 0.16)
                .offset(x: shift.width, y: shift.height - r * 0.79)

            bubbleLayer(d: d)
        }
    }

    /// One device pixel in glass radii, as the brass shaders get it.
    private func brassPixel(glass: CGFloat) -> CGFloat {
        1 / max(displayScale * glass, 1)
    }

    /// Where `brassBezel` starts to fade the engraving's cut walls out, in
    /// glass radii per device pixel (`Brass.metal`; docs/metal-spec.md §8).
    static let wallsFadeFrom: CGFloat = 0.0033

    /// The pose packed for the brass shaders. One device pixel in glass radii
    /// sets their filter widths.
    private func brassLight(glass: CGFloat) -> [Float] {
        pose.brassLight(patina: patina, serial: serial ?? 0, pixel: Double(brassPixel(glass: glass))).map { Float($0) }
    }

    /// With shaders: the card with the brass pointer and crown, which rock
    /// together on the pivot. Only the card takes `cardLight`, and the lamp's
    /// pool lies on the card under the brass; the brass is lit by its own
    /// shaders, lamp included.
    private func brassCardAssembly(d: CGFloat) -> some View {
        let r = d / 2
        let glass = d * Self.glassFraction
        let lit = brassLight(glass: glass)
        let fall = pose.shadow(height: Height.pointer).screen(r)
        let shade = 0.45 * (0.3 + 0.7 * pose.shadowStrength)
        let blur = r * CGFloat(0.012 + 0.02 * pose.softness)
        let rad = Double.pi / 180
        return ZStack {
            CompassCard()
                .frame(width: d * 0.80, height: d * 0.80)
                .rotationEffect(.degrees(pose.card))
                .colorMultiply(Color(rgb: pose.cardLight))

            lampLight(d: d, within: d * 0.40)

            ZStack {
                if let pointer = pose.pointer {
                    BrassPointer(lit: lit, glass: glass, turn: pointer, cardLight: pose.cardLight)
                        .frame(width: d * 0.80, height: d * 0.80)
                        .shadow(color: Color.black.opacity(shade), radius: blur, x: fall.width, y: fall.height)
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.4), value: pose.pointer == nil)

            crownShadow(d: d)

            BrassCrown(lit: lit, glass: glass, card: Vector3(pose.card * rad, pose.cardTilt.x * rad, pose.cardTilt.y * rad))
        }
        .rotation3DEffect(.degrees(-pose.cardTilt.x), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
        .rotation3DEffect(.degrees(pose.cardTilt.y), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
    }

    /// The crown's shadow on the card: the solid swept from its skirt's disc
    /// to its bead's, each moved by the pose's shadow for its own height. A
    /// turned part casts their convex hull, not their union. Crisp and dense
    /// in sun, which is what makes it read as heavy.
    private func crownShadow(d: CGFloat) -> some View {
        let r = d / 2
        let glass = d * Self.glassFraction
        return SweptDiscs(
            from: pose.shadow(height: Height.crownSkirt).screen(r), radius: glass * 0.165,
            to: pose.shadow(height: Height.crownBead).screen(r), toRadius: glass * 0.124
        )
        .fill(Color.black)
        .frame(width: d * 0.80, height: d * 0.80)
        .blur(radius: glass * CGFloat(0.003 + 0.015 * pose.softness))
        .opacity(0.6 * (0.3 + 0.7 * pose.shadowStrength))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Without shaders: the card with the pointer and the pivot cap, which rock
    /// together on the pivot and are lit together.
    private func cardAssembly(d: CGFloat) -> some View {
        let r = d / 2
        let half = (pose.light + pose.eye).normalized
        let capFall = pose.shadow(height: Height.cap).screen(r)
        let capShade = 0.5 * (0.3 + 0.7 * pose.shadowStrength)
        let capBlur = r * CGFloat(0.01 + 0.02 * pose.softness)
        return ZStack {
            CompassCard()
                .frame(width: d * 0.80, height: d * 0.80)
                .rotationEffect(.degrees(pose.card))

            pointerLayer(d: d)

            CenterCap(highlight: half.xy)
                .frame(width: d * 0.13, height: d * 0.13)
                .shadow(color: Color.black.opacity(capShade), radius: capBlur, x: capFall.width, y: capFall.height)
        }
        .colorMultiply(Color(rgb: pose.cardLight))
        .rotation3DEffect(.degrees(-pose.cardTilt.x), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
        .rotation3DEffect(.degrees(pose.cardTilt.y), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
    }

    /// Mounted on the card, so `pose.pointer` already includes the card's turn.
    /// The shadow is added after the turn, so it falls away from the light
    /// whichever way the pointer faces.
    private func pointerLayer(d: CGFloat) -> some View {
        let r = d / 2
        let fall = pose.shadow(height: Height.pointer).screen(r)
        let shade = 0.45 * (0.3 + 0.7 * pose.shadowStrength)
        let blur = r * CGFloat(0.012 + 0.02 * pose.softness)
        return ZStack {
            if let pointer = pose.pointer {
                PubPointer(bevel: Self.bevel(light: pose.light, pointer: pointer))
                    .frame(width: d * 0.80, height: d * 0.80)
                    .rotationEffect(.degrees(pointer))
                    .shadow(color: Color.black.opacity(shade), radius: blur, x: fall.width, y: fall.height)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.4), value: pose.pointer == nil)
    }

    /// The bezel's wall shades a crescent of the bowl on the light's side: the
    /// glass's circle less the same circle moved by the wall's shadow.
    private func wallShadow(d: CGFloat) -> some View {
        let r = d / 2
        let glass = d * Self.glassFraction
        let fall = pose.shadow(height: Height.wall).screen(r)
        let blur = r * CGFloat(0.01 + 0.05 * pose.softness)
        return ZStack {
            // Wider than the glass, so the blur doesn't lift the shadow at the rim.
            Circle()
                .fill(Color.black)
                .frame(width: glass * 2.6, height: glass * 2.6)
            Circle()
                .fill(Color.black)
                .frame(width: glass * 2, height: glass * 2)
                .offset(fall)
                .blendMode(.destinationOut)
        }
        .compositingGroup()
        .blur(radius: blur)
        .opacity(0.32 * pose.shadowStrength)
        .frame(width: glass * 2, height: glass * 2)
        .allowsHitTesting(false)
    }

    /// Once the sun is down, the binnacle lamp at ten o'clock warms the near
    /// side of the card and leaves the far side a little darker. It lights
    /// the circle of radius `within` round the centre, the whole bowl unless
    /// told otherwise; the pool itself stays put whatever circle it lights.
    @ViewBuilder
    private func lampLight(d: CGFloat, within: CGFloat? = nil) -> some View {
        let glass = d * Self.glassFraction
        let radius = max(within ?? glass, 1)
        if pose.lamp > 0.001 {
            // Fractions of the glass's radius, as fractions of this circle's.
            let near = Lighting.lampDirection.xy * (0.75 * Double(glass / radius))
            let far = near * -1
            let lamp = Lighting.lampColor
            ZStack {
                Circle()
                    .fill(RadialGradient(
                        colors: [Color(rgb: lamp, opacity: 0.28 * pose.lamp), Color(rgb: lamp, opacity: 0)],
                        center: near.unitPoint,
                        startRadius: 0,
                        endRadius: glass * 1.1
                    ))
                    .blendMode(.screen)
                Circle()
                    .fill(RadialGradient(
                        colors: [Color.black.opacity(0.16 * pose.lamp), Color.black.opacity(0)],
                        center: far.unitPoint,
                        startRadius: 0,
                        endRadius: glass * 1.2
                    ))
                    .blendMode(.multiply)
            }
            .frame(width: radius * 2, height: radius * 2)
            .allowsHitTesting(false)
        }
    }

    /// The air bubble, which rides to the highest point under the dome.
    @ViewBuilder
    private func bubbleLayer(d: CGFloat) -> some View {
        let glass = d * Self.glassFraction
        if pose.bubbleRadius > 0 {
            GlassBubble(radius: max(1, glass * CGFloat(pose.bubbleRadius)), light: pose.light.xy * Self.onFace(pose.light))
                .offset(pose.bubble.screen(glass))
        }
    }

    /// The crystal over the bowl. With shaders it's the Metal dome, which
    /// reflects the sky and shows the key light where it faces halfway between
    /// the light and your eye. Without them (the cards' fallback,
    /// `CardLayout.compassShaders`) it's the painted glass with the pose's
    /// glint laid on.
    @ViewBuilder
    private func crystalLayer(d: CGFloat) -> some View {
        let glass = d * Self.glassFraction
        if usesShaders {
            Rectangle()
                .fill(Color.white)
                .frame(width: glass * 2, height: glass * 2)
                .colorEffect(crystalShader(glass: glass))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        } else {
            // The same tight core and faint halo as the Metal crystal, so the
            // painted glint matches the live one.
            let halo = max(1, glass * CGFloat(pose.glintSize))
            let core = max(1, glass * 0.035)
            let at = pose.glint.screen(glass)
            ZStack {
                CompassGlass()
                Circle()
                    .fill(RadialGradient(
                        colors: [Color.white.opacity(0.08 * pose.glintStrength), Color.white.opacity(0)],
                        center: .center,
                        startRadius: 0,
                        endRadius: halo
                    ))
                    .frame(width: halo * 2, height: halo * 2)
                    .offset(at)
                Circle()
                    .fill(RadialGradient(
                        colors: [Color.white.opacity(min(1, 1.6 * pose.glintStrength)), Color.white.opacity(0)],
                        center: .center,
                        startRadius: 0,
                        endRadius: core
                    ))
                    .frame(width: core * 2, height: core * 2)
                    .offset(at)
            }
            .frame(width: glass * 2, height: glass * 2)
            .clipShape(Circle())
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// The arguments match `crystal` in Materials.metal one for one.
    private func crystalShader(glass: CGFloat) -> Shader {
        let light = pose.light
        let eye = pose.eye
        let up = pose.up
        let curvature: Double = 1 / Instrument.Tuning.standard.domeRatio
        let sky = Color(rgb: pose.ambient * 1.35 + pose.keyColor * (0.18 * pose.keyIntensity))
        let ground = Color(rgb: pose.ambient * 0.2)
        // Reduce Transparency and Increase Contrast both thin the crystal's veil
        // and soften its glint, so the card reads through it.
        let clarity: Double = (reduceTransparency || increasedContrast) ? 0.35 : 1
        return ShaderLibrary.crystal(
            .float2(glass, glass),
            .float(glass),
            .float(curvature),
            .float3(light.x, light.y, light.z),
            .float3(eye.x, eye.y, eye.z),
            .float3(up.x, up.y, up.z),
            .color(Color(rgb: pose.keyColor)),
            .float(pose.keyIntensity),
            .float(pose.softness),
            .color(sky),
            .color(ground),
            .float(clarity)
        )
    }

    /// A low sun or the moon misses the dome's face and catches its edge as a
    /// short bright arc on the light's side.
    @ViewBuilder
    private func rimCatch(d: CGFloat) -> some View {
        let glass = d * Self.glassFraction
        let width = max(1.2, glass * 0.014)
        if pose.rimCatch > 0.002 {
            ZStack {
                GlassRimArc(span: 50, lineWidth: width)
                    .opacity(0.5)
                GlassRimArc(span: 24, lineWidth: width)
            }
            .frame(width: glass * 2, height: glass * 2)
            .rotationEffect(.degrees(pose.rimAngle))
            .colorMultiply(Color(rgb: pose.keyColor))
            .blur(radius: max(0.4, glass * 0.005))
            .opacity(0.55 * pose.rimCatch)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    // MARK: Light

    /// How much of the key light reaches the face, 0…1: none from behind the
    /// glass, all of it once the light is a little above the face. The same
    /// rule the core uses for the glint.
    static func onFace(_ light: Vector3) -> Double {
        smoothstep(-0.05, 0.15, light.z)
    }

    /// How far the light leans off straight overhead, 0…1, and only while it
    /// reaches the face. Anything drawn toward the light fades out as the
    /// light comes overhead, where its direction on the screen stops meaning
    /// anything and would flick about, and when it goes behind the glass.
    static func lean(_ light: Vector3) -> Double {
        smoothstep(0.02, 0.25, light.xy.length) * onFace(light)
    }

    /// Which of the pointer's two facets faces the light: the sine of the angle
    /// from the blade to the light on screen, −1 with the light on its left to
    /// 1 on its right, fading to 0 as the light comes overhead and both facets
    /// catch it alike, or goes behind the glass. Stepped by 0.05, so the blade
    /// is redrawn every few degrees of turn, not every frame.
    static func bevel(light: Vector3, pointer: Double) -> Double {
        let across = light.xy
        let length = across.length
        guard length > 1e-6 else { return 0 }
        let a = pointer * .pi / 180
        // The blade's right-hand side, device space (y up).
        let right = Vector2(cos(a), -sin(a))
        let side = across.dot(right) / length * smoothstep(0.05, 0.35, length) * onFace(light)
        let stepped = (side * 20).rounded() / 20
        return stepped == 0 ? 0 : stepped
    }
}

/// The live compass: reads the driver from the environment, so only it redraws
/// per frame. A tap anywhere on the glass knocks it, like tapping a barometer;
/// a double tap takes a fresh bearing.
struct LiveCompass: View {
    var isOnCourse: Bool
    var patina: Double
    var serial: Int
    var onDoubleTap: () -> Void = {}

    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?

    /// Without a driver (previews), the card rests at north under the studio light.
    private static let resting = Instrument.Pose.still(card: 0, pointer: nil)

    var body: some View {
        let driver = instrument
        let pose = driver?.pose ?? Self.resting
        GeometryReader { proxy in
            let glass = min(proxy.size.width, proxy.size.height) * CompassView.glassFraction
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            CompassView(pose: pose, isOnCourse: isOnCourse, patina: patina, serial: serial)
                .frame(width: proxy.size.width, height: proxy.size.height)
                .contentShape(Circle())
                // The double tap goes on first, inside, so it takes precedence;
                // the knock is added outside it as a simultaneous gesture, so
                // every tap knocks at once and a double tap still retakes the
                // bearing (knocking twice on the way, like any two taps).
                .onTapGesture(count: 2, perform: onDoubleTap)
                .simultaneousGesture(
                    SpatialTapGesture().onEnded { tap in
                        guard let driver, glass > 0 else { return }
                        // Device space: from the centre, y up, in fractions of the glass's radius.
                        let x = Double((tap.location.x - center.x) / glass)
                        let y = Double((center.y - tap.location.y) / glass)
                        driver.knock(at: Vector2(x, y))
                    }
                )
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// MARK: - Bezel

/// The painted ring, for pictures drawn without shaders (the share cards'
/// fallback, `CardLayout.compassShaders`); with shaders it's `BrassBezel`. The bow-tie sheen turns to face the light, the
/// broad fall of light follows it round, and the whole ring takes the light's
/// colour and strength. The lathe rings, the engraving and the verdigris are
/// fixed to the metal and aren't redrawn for a new light.
struct CompassBezel: View {
    var patina: Double
    /// Nil: BINNACLE alone on the bezel (`CompassView.serial`).
    var serial: Int?
    /// The bow-tie's axis, degrees clockwise from three o'clock, and how sharp it is (0…1).
    var sheenAngle: Double
    var sheenContrast: Double
    /// Where the light comes from on screen, degrees clockwise from three o'clock.
    var lightAngle: Double
    /// How squarely the light falls on the face, 0…1.
    var facing: Double
    /// How much of the key light reaches the face, 0…1 (`CompassView.onFace`).
    var onFace: Double
    /// How far the light leans off overhead, 0…1 (`CompassView.lean`).
    var lean: Double
    var brassLight: RGB

    var body: some View {
        GeometryReader { proxy in
            let r = min(proxy.size.width, proxy.size.height) / 2
            let outer = max(1, r * 0.012)
            let inner = max(1, r * 0.014)
            ZStack {
                Circle().fill(Palette.brass)
                BezelSheen()
                    .rotationEffect(.degrees(sheenAngle))
                    .opacity(0.25 + 0.75 * sheenContrast * onFace)
                // Light from overhead lights the spun face evenly.
                Circle()
                    .fill(Palette.brassLight)
                    .opacity(0.22 * (1 - sheenContrast) * facing)
                BezelFalloff()
                    .rotationEffect(.degrees(lightAngle))
                    .opacity((1 - 0.5 * facing) * lean)
                LatheRings()
                BezelEngraving(radius: r * 0.93, fontSize: max(5, r * 0.05), serial: serial ?? 0)
                    .environment(\.bezelNumbered, serial != nil)
                PatinaLayer(level: patina, seed: UInt64(max(0, serial ?? 0)))

                // The outer lip faces the light; the step down into the bowl faces away from it.
                Circle().strokeBorder(Palette.brass, lineWidth: outer)
                BezelEdge(lineWidth: outer, litTowardLight: true)
                    .rotationEffect(.degrees(lightAngle))
                    .opacity(lean)
                ZStack {
                    Circle().strokeBorder(Palette.brass, lineWidth: inner)
                    BezelEdge(lineWidth: inner, litTowardLight: false)
                        .rotationEffect(.degrees(lightAngle))
                        .opacity(lean)
                }
                .frame(width: r * 1.72 + inner * 2, height: r * 1.72 + inner * 2)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .colorMultiply(Color(rgb: brassLight))
        }
        .accessibilityHidden(true)
    }
}

/// Spun brass: the light catches the lathe's grooves in a bow-tie. Its bright
/// lobes are at three and nine o'clock until it's turned to the light.
private struct BezelSheen: View {
    var body: some View {
        Circle().fill(Brass.spun)
    }
}

/// The broad fall of light across the bezel, bright at three o'clock until
/// it's turned to the light. As long as the old diagonal, so it reads the same.
private struct BezelFalloff: View {
    var body: some View {
        Circle().fill(LinearGradient(
            colors: [Color.black.opacity(0.38), .clear, Color.white.opacity(0.24)],
            startPoint: UnitPoint(x: 0.5 - 0.7071, y: 0.5),
            endPoint: UnitPoint(x: 0.5 + 0.7071, y: 0.5)
        ))
    }
}

/// A turned edge of the bezel, drawn with the light at three o'clock.
private struct BezelEdge: View {
    var lineWidth: CGFloat
    /// true when the edge is brightest on the light's side.
    var litTowardLight: Bool

    var body: some View {
        let colors = litTowardLight ? [Palette.brassDeep, Palette.brassLight] : [Palette.brassLight, Palette.brassDeep]
        Circle().strokeBorder(
            LinearGradient(
                colors: colors,
                startPoint: UnitPoint(x: 0.5 - 0.7071, y: 0.5),
                endPoint: UnitPoint(x: 0.5 + 0.7071, y: 0.5)
            ),
            lineWidth: lineWidth
        )
    }
}

/// Concentric tool marks from the lathe.
struct LatheRings: View {
    var body: some View {
        Canvas { context, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = min(size.width, size.height) / 2
            var light = Path(), dark = Path()
            var rho = r * 0.86
            var flip = false
            while rho < r {
                let ring = Path(ellipseIn: CGRect(x: c.x - rho, y: c.y - rho, width: rho * 2, height: rho * 2))
                if flip { light.addPath(ring) } else { dark.addPath(ring) }
                flip.toggle()
                rho += 1.1
            }
            context.stroke(light, with: .color(.white.opacity(0.07)), lineWidth: 0.5)
            context.stroke(dark, with: .color(.black.opacity(0.08)), lineWidth: 0.5)
        }
        .allowsHitTesting(false)
    }
}

struct BezelEngraving: View {
    var radius: CGFloat
    var fontSize: CGFloat
    var serial: Int
    var style: ArcText.Style = .engraved

    @Environment(\.bezelInscribed) private var inscribed
    @Environment(\.bezelNumbered) private var numbered

    static let bottomLine = "TRUE BEARING TO THE NEAREST PINT"

    var body: some View {
        let top = "BINNACLE  ·  No. " + String(format: "%04d", serial)
        ZStack {
            if inscribed && Self.fits(top: top.count, bottom: Self.bottomLine.count, radius: radius, fontSize: fontSize) {
                if numbered {
                    ArcText(text: top, radius: radius, fontSize: fontSize, placement: .top, style: style).equatable()
                } else {
                    // BINNACLE and the dot where they always sit, and a small
                    // engraved star at the middle of where the number was, so
                    // the top of the bezel stays balanced (docs/cards.md,
                    // critique item 18). Claude's default, the owner's to change.
                    ArcText(text: top, radius: radius, fontSize: fontSize, placement: .top, style: style, visible: 11).equatable()
                    ArcStar(radius: radius, fontSize: fontSize, at: Double(top.count - 1) - 3.5, count: top.count, style: style)
                }
                ArcText(text: Self.bottomLine, radius: radius, fontSize: fontSize, placement: .bottom, style: style).equatable()
            }
        }
        .accessibilityHidden(true)
    }

    /// Whether the two lines fit round the bezel with at least `gap` degrees between the
    /// centres of their end letters on each side (about 4.5° less of plain brass between the
    /// letters' ink). The words never set smaller than 5 pt (the callers' floor, where the
    /// shader's cut walls still read), so on a small dial they would run round into each
    /// other: under about 82 pt across (the AX5 arrival's 49 pt dial in run 50236439048) the
    /// bezel is left plain instead. The gap is Claude's default.
    static func fits(top: Int, bottom: Int, radius: CGFloat, fontSize: CGFloat, gap: Double = 15) -> Bool {
        let step = Double(fontSize * 0.86 / max(radius, 1)) * 180 / .pi
        let spans = step * Double(max(top - 1, 0)) + step * Double(max(bottom - 1, 0))
        return (360 - spans) / 2 >= gap
    }
}

/// A small eight-pointed star cut into the bezel's top among the letters, in
/// the engraving's own fill and lip (`ArcText.Style`), so the shader bezel's
/// mask and Increase Contrast's ink cut it as they cut the letters.
struct ArcStar: View {
    var radius: CGFloat
    var fontSize: CGFloat
    /// Its place, in letters along the top line of `count` letters (0 the first).
    var at: Double
    var count: Int
    var style: ArcText.Style = .engraved

    var body: some View {
        let theta = ArcText.angle(of: at, count: count, radius: radius, fontSize: fontSize)
        // A little taller than the capitals (Charter's stand 0.67 em), as a
        // star among letters is cut: at 0.78 em with hairline points only its
        // core showed, a speck on the Rendezvous cards (run 50236439048).
        let side = fontSize * 0.95
        StarShape()
            .fill(style.fill)
            .shadow(color: style.lip, radius: 0, x: 0, y: 0.6)
            .frame(width: side, height: side)
            // Centred on the capitals' middle, as the letters' frames nearly are.
            .offset(y: -fontSize * 0.02)
            .rotationEffect(.degrees(theta))
            .offset(x: radius * CGFloat(sin(theta * .pi / 180)), y: -radius * CGFloat(cos(theta * .pi / 180)))
    }

    /// Four long points on the compass's axes and four short ones between,
    /// as a compass rose is drawn, with a waist wide enough that the points
    /// survive the bezel's cut (the mask's walls and its wax floor).
    private struct StarShape: Shape {
        func path(in rect: CGRect) -> Path {
            let c = CGPoint(x: rect.midX, y: rect.midY)
            let long = min(rect.width, rect.height) / 2, short = long * 0.56, waist = long * 0.30
            var path = Path()
            for i in 0..<16 {
                let a = Double(i) * .pi / 8 - .pi / 2
                let r = i % 4 == 0 ? long : i % 2 == 0 ? short : waist
                let p = CGPoint(x: c.x + r * CGFloat(cos(a)), y: c.y + r * CGFloat(sin(a)))
                if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            path.closeSubpath()
            return path
        }
    }
}

private struct BezelInscribedKey: EnvironmentKey {
    static let defaultValue = true
}

private struct BezelNumberedKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    /// Whether the bezel carries its words. Off only for the app icon's
    /// shots (`IconStudio`), where the ends of "TRUE BEARING TO THE NEAREST
    /// PINT" would show as fragments in the icon's lower corners. Every
    /// layer that draws the words (the engraving, its mask and its ink)
    /// reads this, so the brass is left plain and whole.
    var bezelInscribed: Bool {
        get { self[BezelInscribedKey.self] }
        set { self[BezelInscribedKey.self] = newValue }
    }

    /// Whether the bezel's top carries the compass's serial after BINNACLE.
    /// Off for a compass with no serial (`CompassView.serial` nil, the
    /// Rendezvous card), set by `CompassView` round the bezel, so every layer
    /// that draws the words (the painted engraving, the shader bezel's mask
    /// and its ink) leaves the number off alike.
    var bezelNumbered: Bool {
        get { self[BezelNumberedKey.self] }
        set { self[BezelNumberedKey.self] = newValue }
    }
}

/// Letters set one by one around a circle, reading left to right on top and bottom, drawn
/// in one `Canvas`: a canvas's letters are pixels, not views, so the bezel's 53 letters are
/// neither 53 views to lay out nor 53 elements for the accessibility tree (run 50236439048's
/// audit found and judged each one, inside the hidden bezel). Equatable, so a redrawn
/// compass leaves the canvas alone while its words are the same.
struct ArcText: View, Equatable {
    enum Placement { case top, bottom }

    /// How the letters are drawn.
    enum Style {
        /// The painted bezel's cut letters, with a lit lip below.
        case engraved
        /// Plain white, no shadow: the mask `brassBezel` reads the cuts from.
        case mask
        /// Solid engraving ink, laid over the shader bezel under Increase Contrast.
        case ink

        var fill: Color {
            switch self {
            case .engraved: Palette.brassDeep.opacity(0.82)
            case .mask: Color.white
            case .ink: Palette.engraving
            }
        }

        /// The lit lip below a cut, on the painted bezel only.
        var lip: Color { self == .engraved ? Palette.brassLight.opacity(0.7) : Color.clear }
    }

    var text: String
    var radius: CGFloat
    var fontSize: CGFloat
    var placement: Placement
    var style: Style = .engraved
    /// Draws only the first this many letters, each where it sits in the whole
    /// line, so a shortened line keeps its letters' places. Nil: all of them.
    var visible: Int? = nil

    /// Where letter `index` of a line of `count` centres, degrees along the arc
    /// from its middle (`ArcText`'s spacing).
    static func angle(of index: Double, count: Int, radius: CGFloat, fontSize: CGFloat) -> Double {
        let step = Double(fontSize * 0.86 / max(radius, 1)) * 180 / .pi
        return -step * Double(max(count - 1, 0)) / 2 + step * index
    }

    var body: some View {
        let glyphs = Array(text)
        let count = glyphs.count
        let shown = glyphs.indices.prefix(visible ?? count)
        // Charter, as in design/instrument.html: its sturdy hairlines stay
        // wider than the brass shader's cut walls, where New York's thin
        // ones turned into lit walls and broke letters (R read as K).
        // Fixed size: the engraving is part of the object, not text that
        // follows Dynamic Type.
        let font = Font.custom("Charter-Bold", fixedSize: fontSize)
        let fill = style.fill
        // As `.shadow(color: lip, radius: 0, y: 0.6)` on the letter drew it:
        // the lip takes the letter's own opacity, 0.82, as a shadow does.
        let lip = style == .engraved ? Palette.brassLight.opacity(0.7 * 0.82) : nil
        let r = radius, placement = placement, size = fontSize
        Canvas { context, canvas in
            let centre = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
            for i in shown {
                let along = Self.angle(of: Double(i), count: count, radius: r, fontSize: size)
                // Degrees clockwise from the top, and the letter's own turn:
                // the bottom line reads left to right, upright.
                let theta = placement == .top ? along : 180 - along
                let turn = placement == .top ? theta : theta - 180
                // Each letter's middle on the circle, turned to face out,
                // as a letter's frame was centred and turned there before.
                var letter = context
                letter.translateBy(
                    x: centre.x + r * CGFloat(sin(theta * .pi / 180)),
                    y: centre.y - r * CGFloat(cos(theta * .pi / 180))
                )
                letter.rotate(by: .degrees(turn))
                let glyph = Text(String(glyphs[i])).font(font)
                if let lip {
                    letter.draw(glyph.foregroundStyle(lip), at: CGPoint(x: 0, y: 0.6), anchor: .center)
                }
                letter.draw(glyph.foregroundStyle(fill), at: .zero, anchor: .center)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Verdigris that gathers where water would: the joint with the glass and
/// the outer lip. Seeded by the compass's serial, so each one weathers its own way.
struct PatinaLayer: View {
    var level: Double
    var seed: UInt64

    var body: some View {
        Canvas { context, size in
            guard level > 0.01 else { return }
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = min(size.width, size.height) / 2

            var ring = Path()
            ring.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            ring.addEllipse(in: CGRect(x: c.x - r * 0.86, y: c.y - r * 0.86, width: r * 1.72, height: r * 1.72))
            context.clip(to: ring, style: FillStyle(eoFill: true))

            var rng = SeededRandom(seed: seed)
            var soft = context
            soft.addFilter(.blur(radius: r * 0.012))

            func spot(_ theta: Double, _ rho: Double, _ radius: CGFloat, _ color: Color, in g: inout GraphicsContext) {
                let x = c.x + CGFloat(cos(theta) * rho) * r
                let y = c.y + CGFloat(sin(theta) * rho) * r
                g.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius * 0.7, width: radius * 2, height: radius * 1.4)), with: .color(color))
            }

            // Pale washes, heavier toward the bottom where damp would sit.
            for _ in 0..<Int(16 * level) {
                let theta = Double.pi * (0.15 + 0.7 * rng.unit()) // lower half, y-down
                let rho = 0.87 + 0.12 * rng.unit()
                spot(theta, rho, r * (0.05 + 0.06 * rng.unit()), Palette.verdigris.opacity(0.14 * level), in: &soft)
            }

            // Crusts along the two edges.
            for _ in 0..<Int(340 * level) {
                let theta = rng.unit() * 2 * .pi
                let rho = rng.unit() < 0.55 ? 0.86 + 0.05 * pow(rng.unit(), 1.6) : 1.0 - 0.06 * pow(rng.unit(), 1.6)
                let tone = rng.unit() < 0.6 ? Palette.verdigris : Palette.verdigrisLight
                let alpha = (0.25 + 0.45 * rng.unit()) * (0.55 + 0.45 * level)
                spot(theta, rho, r * (0.008 + 0.035 * pow(rng.unit(), 2)), tone.opacity(alpha), in: &soft)
            }

            // Dark tarnish freckles.
            var crisp = context
            for _ in 0..<Int(160 * level) {
                let theta = rng.unit() * 2 * .pi
                let rho = 0.86 + 0.14 * rng.unit()
                spot(theta, rho, r * 0.004 + 0.3, Palette.brassDeep.opacity(0.35), in: &crisp)
            }
        }
        .allowsHitTesting(false)
    }
}

/// The painted brass triangle on the bezel over the lubber line, bright on
/// the light's side; with shaders it's `LubberPyramid`. With the light
/// overhead it's evenly lit.
private struct BezelMark: View {
    /// Where the light comes from on screen, degrees clockwise from three o'clock.
    var lightAngle: Double
    /// How far the light leans off overhead, 0…1 (`CompassView.lean`).
    var lean: Double

    var body: some View {
        ZStack {
            DownTriangle().fill(Palette.brass)
            DownTriangle()
                .fill(Brass.edge(toward: lightAngle))
                .opacity(lean)
        }
        .overlay(DownTriangle().stroke(Palette.brassDeep.opacity(0.7), lineWidth: 0.6))
        .accessibilityHidden(true)
    }
}

// MARK: - Bowl, card, pointer

struct CompassBowl: View {
    var body: some View {
        ZStack {
            Circle().fill(EllipticalGradient(colors: [Palette.navy, Palette.navyDeep, .black], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5))
            Circle()
                .strokeBorder(Color.black.opacity(0.75), lineWidth: 7)
                .blur(radius: 5)
                .clipShape(Circle())
        }
    }
}

/// The ivory card: degree ticks, numerals every thirty, a sixteen-point rose
/// with its north point in signal red.
struct CompassCard: View {
    var body: some View {
        Canvas { context, size in
            let r = min(size.width, size.height) / 2
            context.translateBy(x: size.width / 2, y: size.height / 2)
            let base = context

            func circle(_ radius: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2))
            }

            context.fill(circle(r), with: .radialGradient(
                Gradient(colors: [Palette.ivory, Palette.ivory, Palette.ivoryShade]),
                center: .zero, startRadius: 0, endRadius: r
            ))

            let ink = GraphicsContext.Shading.color(Palette.ink)
            context.stroke(circle(r * 0.975), with: ink, lineWidth: r * 0.008)
            context.stroke(circle(r * 0.875), with: ink, lineWidth: r * 0.005)
            context.stroke(circle(r * 0.69), with: .color(Palette.ink.opacity(0.5)), lineWidth: r * 0.004)

            var fine = Path(), medium = Path(), heavy = Path()
            for degree in stride(from: 0, to: 360, by: 2) {
                let a = Double(degree) * .pi / 180
                let length: CGFloat = degree % 30 == 0 ? 0.09 : (degree % 10 == 0 ? 0.065 : 0.035)
                let outer = r * 0.975, inner = r * (0.975 - length)
                let s = CGFloat(sin(a)), k = CGFloat(-cos(a))
                var tick = Path()
                tick.move(to: CGPoint(x: s * inner, y: k * inner))
                tick.addLine(to: CGPoint(x: s * outer, y: k * outer))
                if degree % 30 == 0 { heavy.addPath(tick) } else if degree % 10 == 0 { medium.addPath(tick) } else { fine.addPath(tick) }
            }
            context.stroke(fine, with: ink, lineWidth: r * 0.004)
            context.stroke(medium, with: ink, lineWidth: r * 0.007)
            context.stroke(heavy, with: ink, lineWidth: r * 0.011)

            for degree in stride(from: 30, to: 360, by: 30) where degree % 90 != 0 {
                var g = base
                g.rotate(by: .degrees(Double(degree)))
                g.draw(
                    Text("\(degree)").font(TypeRole.cardNumerals(size: r * 0.068).font(bolder: false)).foregroundStyle(Palette.ink),
                    at: CGPoint(x: 0, y: -r * 0.80),
                    anchor: .center
                )
            }

            func point(_ degree: Double, length: CGFloat, width: CGFloat, dark: Color) {
                var g = base
                g.rotate(by: .degrees(degree))
                var left = Path()
                left.move(to: .zero)
                left.addLine(to: CGPoint(x: 0, y: -length))
                left.addLine(to: CGPoint(x: -width, y: -width))
                left.closeSubpath()
                var right = Path()
                right.move(to: .zero)
                right.addLine(to: CGPoint(x: 0, y: -length))
                right.addLine(to: CGPoint(x: width, y: -width))
                right.closeSubpath()
                g.fill(left, with: .color(dark))
                g.fill(right, with: .color(Palette.ivory))
                g.stroke(right, with: .color(dark), lineWidth: max(0.5, r * 0.004))
            }

            // The rose is printed in warm umber, a step quieter than the
            // brass pointer, which is the thing you actually follow.
            for i in stride(from: 1, to: 16, by: 2) {
                point(Double(i) * 22.5, length: r * 0.34, width: r * 0.04, dark: Palette.roseLight)
            }
            for i in 0..<4 {
                point(45 + Double(i) * 90, length: r * 0.46, width: r * 0.065, dark: Palette.roseLight)
            }
            for i in 0..<4 {
                point(Double(i) * 90, length: r * 0.60, width: r * 0.085, dark: i == 0 ? Palette.signal : Palette.rose)
            }

            for (degree, letter) in [(0, "N"), (90, "E"), (180, "S"), (270, "W")] {
                var g = base
                g.rotate(by: .degrees(Double(degree)))
                g.draw(
                    Text(letter)
                        .font(TypeRole.cardPoints(size: r * 0.13).font(bolder: false))
                        .foregroundStyle(degree == 0 ? Palette.signal : Palette.ink),
                    at: CGPoint(x: 0, y: -r * 0.775),
                    anchor: .center
                )
            }

            context.fill(circle(r * 0.05), with: .color(Palette.ivory))
            context.stroke(circle(r * 0.05), with: ink, lineWidth: r * 0.006)
        }
        .accessibilityHidden(true)
    }
}

/// A slender brass pointer with a navy inlay and an open eye at the tail,
/// painted for pictures drawn without shaders; with them it's `BrassPointer`.
/// The blade is ground into two facets, and the one turned to the light is bright.
struct PubPointer: View {
    /// −1 lights the left facet, 1 the right, 0 both alike (`CompassView.bevel`).
    var bevel: Double = -1

    var body: some View {
        Canvas { context, size in
            let r = min(size.width, size.height) / 2
            context.translateBy(x: size.width / 2, y: size.height / 2)
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * r, y: y * r) }

            var left = Path()
            left.move(to: p(0, -0.93))
            left.addLine(to: p(-0.07, -0.16))
            left.addLine(to: p(-0.042, 0.15))
            left.addLine(to: p(0, 0.15))
            left.closeSubpath()

            var right = Path()
            right.move(to: p(0, -0.93))
            right.addLine(to: p(0.07, -0.16))
            right.addLine(to: p(0.042, 0.15))
            right.addLine(to: p(0, 0.15))
            right.closeSubpath()

            var eye = Path()
            eye.addEllipse(in: CGRect(x: -0.075 * r, y: 0.135 * r, width: 0.15 * r, height: 0.15 * r))
            eye.addEllipse(in: CGRect(x: -0.038 * r, y: 0.172 * r, width: 0.076 * r, height: 0.076 * r))

            let edge = GraphicsContext.Shading.color(Palette.brassDeep)
            let hairline = max(0.7, r * 0.007)

            // The eye is a ring lit evenly all round, and its bright side swings
            // across toward the light as much as the blade's facets do.
            let ring = FillStyle(eoFill: true)
            let even = Gradient(colors: [Palette.brass, Palette.brassLight, Palette.brass])
            context.fill(eye, with: .radialGradient(even, center: p(0, 0.21), startRadius: 0.038 * r, endRadius: 0.075 * r), style: ring)
            if bevel != 0 {
                var side = context
                side.opacity = abs(bevel)
                let toward: CGFloat = bevel > 0 ? 1 : -1
                let across = Gradient(colors: [Palette.brassLight, Palette.brassDark])
                side.fill(eye, with: .linearGradient(across, startPoint: p(0.075 * toward, 0.21), endPoint: p(-0.075 * toward, 0.21)), style: ring)
            }
            context.stroke(eye, with: edge, lineWidth: hairline)

            // Each facet runs from its outer edge to the ridge: dark brass in
            // shade, bright brass where it faces the light, blended by `bevel`.
            let shade = Gradient(colors: [Palette.brassDark, Palette.brass])
            let shine = Gradient(colors: [Palette.brassLight, Palette.brass])
            var lit = context
            context.fill(left, with: .linearGradient(shade, startPoint: p(-0.07, 0), endPoint: p(0, 0)))
            lit.opacity = (1 - bevel) / 2
            lit.fill(left, with: .linearGradient(shine, startPoint: p(-0.07, 0), endPoint: p(0, 0)))
            context.fill(right, with: .linearGradient(shade, startPoint: p(0.07, 0), endPoint: p(0, 0)))
            lit.opacity = (1 + bevel) / 2
            lit.fill(right, with: .linearGradient(shine, startPoint: p(0.07, 0), endPoint: p(0, 0)))

            var outline = left
            outline.addPath(right)
            context.stroke(outline, with: edge, lineWidth: hairline)

            var inlay = Path()
            inlay.move(to: p(0, -0.80))
            inlay.addLine(to: p(-0.026, -0.34))
            inlay.addLine(to: p(0, -0.27))
            inlay.addLine(to: p(0.026, -0.34))
            inlay.closeSubpath()
            context.fill(inlay, with: .color(Palette.navy))
        }
        .accessibilityHidden(true)
    }
}

/// The painted brass cap over the pivot, drawn without shaders; with them
/// it's `BrassCrown`. Its highlight sits where the dome faces halfway between
/// the light and your eye.
struct CenterCap: View {
    /// That halfway direction's lean, device space (y up): zero with the light
    /// straight behind your eye.
    var highlight = Vector2(-0.24, 0.3)

    var body: some View {
        GeometryReader { proxy in
            let radius = min(proxy.size.width, proxy.size.height) / 2
            let center = UnitPoint(x: CGFloat(0.5 + 0.6 * highlight.x), y: CGFloat(0.5 - 0.6 * highlight.y))
            Circle()
                .fill(EllipticalGradient(colors: [Palette.brassLight, Palette.brass, Palette.brassDark], center: center, startRadiusFraction: 0, endRadiusFraction: 0.75))
                .overlay(Circle().strokeBorder(Palette.brassDeep.opacity(0.7), lineWidth: 0.8))
                .overlay(
                    Circle()
                        .fill(Color.white.opacity(0.55))
                        .frame(width: 4, height: 4)
                        .blur(radius: 1)
                        .offset(highlight.screen(radius * 0.55))
                )
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .accessibilityHidden(true)
    }
}

/// The fixed mark that shows which way you're facing, on the bowl at the
/// card's level. Turns from red to lit brass when the pointer sits under it.
struct LubberMark: View {
    var isOnCourse: Bool
    /// The light on the card. The red line takes it; lit brass glows on its own.
    var light: RGB = .white

    var body: some View {
        Capsule()
            .fill(isOnCourse ? Palette.brassLight : Palette.signal)
            .colorMultiply(isOnCourse ? Color.white : Color(rgb: light))
            .shadow(color: isOnCourse ? Palette.brassLight.opacity(0.95) : .clear, radius: isOnCourse ? 7 : 0)
            .animation(.easeInOut(duration: 0.25), value: isOnCourse)
            .accessibilityHidden(true)
    }
}

struct DownTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Glass

/// An air bubble under the dome, seen from above: clear in the middle, a bright
/// rim, a faint dark edge on the side away from the light where it bends the
/// light away, and a point of the light itself on the near side.
private struct GlassBubble: View {
    var radius: CGFloat
    /// Toward the key light, device space (y up), any length.
    var light: Vector2

    var body: some View {
        let lean = min(1, light.length / 0.25)
        let toward = light.length > 1e-6 ? light.normalized : Vector2(0, 1)
        let spot = max(1, radius * 0.4)
        ZStack {
            Circle().strokeBorder(
                LinearGradient(
                    colors: [Color.black.opacity(0), Color.black.opacity(0), Color.black.opacity(0.3 * lean)],
                    startPoint: toward.unitPoint,
                    endPoint: (toward * -1).unitPoint
                ),
                lineWidth: max(0.8, radius * 0.34)
            )
            Circle().strokeBorder(Color.white.opacity(0.5), lineWidth: max(0.6, radius * 0.16))
            Circle()
                .fill(Color.white.opacity(0.4 + 0.5 * lean))
                .frame(width: spot, height: spot)
                .blur(radius: spot * 0.2)
                .offset((toward * lean).screen(radius * 0.45))
        }
        .frame(width: radius * 2, height: radius * 2)
        .allowsHitTesting(false)
    }
}

/// A short arc of light on the glass's edge, centred on three o'clock. The
/// caller turns it to where the light catches.
private struct GlassRimArc: View {
    /// Degrees of arc.
    var span: Double
    var lineWidth: CGFloat

    var body: some View {
        Circle()
            .trim(from: 0, to: CGFloat(span / 360))
            .stroke(Color.white, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            .rotationEffect(.degrees(-span / 2))
            .padding(lineWidth)
    }
}

/// The painted glass, for pictures drawn without shaders: a soft sheen and
/// two thin reflections, lit from the upper left like `Lighting.studio`.
struct CompassGlass: View {
    var body: some View {
        ZStack {
            Circle().fill(EllipticalGradient(
                colors: [Color.white.opacity(0.14), Color.white.opacity(0.03), .clear],
                center: UnitPoint(x: 0.3, y: 0.22),
                startRadiusFraction: 0,
                endRadiusFraction: 0.62
            ))
            Circle()
                .trim(from: 0.56, to: 0.74)
                .stroke(Color.white.opacity(0.38), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                .padding(6)
                .blur(radius: 0.6)
            Circle()
                .trim(from: 0.06, to: 0.15)
                .stroke(Color.white.opacity(0.12), style: StrokeStyle(lineWidth: 1, lineCap: .round))
                .padding(9)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#Preview("Compass") {
    ZStack {
        WoolBackground()
        CompassView(pose: .still(card: -20, pointer: 28), patina: 0.45, serial: 417)
            .padding(28)
    }
}

#Preview("Live, no driver") {
    ZStack {
        WoolBackground()
        LiveCompass(isOnCourse: true, patina: 0.8, serial: 12)
            .padding(28)
    }
}
