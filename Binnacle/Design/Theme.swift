import SwiftUI
import BinnacleCore

/// Navy wool, North Sea grey, brass and its verdigris. One accent, used sparingly.
enum Palette {
    static let navyDeep = Color(hex: 0x070D16)
    static let navy = Color(hex: 0x111C2E)
    static let navyLift = Color(hex: 0x1A273C)
    static let seaGrey = Color(hex: 0x8A949E)
    static let mist = Color(hex: 0xD1D5D9)
    static let ivory = Color(hex: 0xECE3CE)
    static let ivoryShade = Color(hex: 0xD6C9AE)
    static let ink = Color(hex: 0x1A1917)
    static let rose = Color(hex: 0x3B362E)
    static let roseLight = Color(hex: 0x6A6256)
    static let brassLight = Color(hex: 0xEAD59D)
    static let brass = Color(hex: 0xB89458)
    static let brassDark = Color(hex: 0x71542E)
    static let brassDeep = Color(hex: 0x3D2B16)
    /// Engraved lettering on brass: darker than `brassDeep`, so it keeps 4.5:1
    /// on the plate's darkest band when the plate is dimmed at night.
    static let engraving = Color(hex: 0x24190B)
    static let verdigris = Color(hex: 0x529581)
    static let verdigrisLight = Color(hex: 0x80B7A3)
    static let signal = Color(hex: 0xB23B2E)
    /// Signal red lightened for small text on the wool: 5:1 on navy, where
    /// `signal` itself is about 2.9:1. For words; marks and the card keep `signal`.
    static let signalText = Color(hex: 0xE06A5B)
    static let wax = Color(hex: 0x811C19)

    // Enamels for the pins
    static let oxblood = Color(hex: 0x5E1A1A)
    static let bottleGreen = Color(hex: 0x1E4636)
    static let saltire = Color(hex: 0x1D4F91)
    static let slate = Color(hex: 0x4A5560)
    static let ice = Color(hex: 0xCFE2EC)
    /// All Weathers' enamel: a storm grey dark enough that gilt on it reads (4.05:1).
    static let storm = Color(hex: 0x2F3B45)
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

enum Brass {
    /// Spun brass: the light catches the lathe rings at two angles.
    static let spun = AngularGradient(
        colors: [
            Palette.brassLight, Palette.brass, Palette.brassDark, Palette.brass,
            Palette.brassLight, Palette.brass, Palette.brassDark, Palette.brass,
            Palette.brassLight,
        ],
        center: .center
    )

    /// A plate's face, lit from above.
    static let plate = LinearGradient(
        colors: [Color(hex: 0xDCC28A), Color(hex: 0xC6A468), Color(hex: 0xB08D57), Color(hex: 0xC2A06A)],
        startPoint: .top,
        endPoint: .bottom
    )

    static let rim = LinearGradient(
        colors: [Palette.brassLight, Palette.brass, Palette.brassDark],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let edgeLit = LinearGradient(colors: [Palette.brassLight, Palette.brassDeep], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let edgeShaded = LinearGradient(colors: [Palette.brassDeep, Palette.brassLight], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let glyph = LinearGradient(colors: [Palette.brassLight, Palette.brass], startPoint: .top, endPoint: .bottom)

    /// Struck relief's face, lit from `angle` as `edge(toward:)` is: polished
    /// gilt, brighter on the side toward the light. Pins, the rank's anchor and
    /// the lettering on a pin's reverse.
    static func relief(toward angle: Double) -> LinearGradient {
        let a = angle * Double.pi / 180
        let dx = CGFloat(0.5 * cos(a))
        let dy = CGFloat(0.5 * sin(a))
        return LinearGradient(
            colors: [Color(hex: 0xDEC58C), Color(hex: 0x9F7E49)],   // brassLight→brass 25 %, brass→brassDark 35 %
            startPoint: UnitPoint(x: 0.5 + dx, y: 0.5 + dy),
            endPoint: UnitPoint(x: 0.5 - dx, y: 0.5 - dy)
        )
    }

    /// An edge lit from `angle` (degrees clockwise from three o'clock on screen,
    /// as `SurfaceLight.lightAngle` gives it): bright on the light's side, in
    /// shadow on the far side.
    static func edge(toward angle: Double) -> LinearGradient {
        let a = angle * Double.pi / 180
        let dx = CGFloat(0.5 * cos(a))
        let dy = CGFloat(0.5 * sin(a))
        return LinearGradient(
            colors: [Palette.brassLight, Palette.brassDeep],
            startPoint: UnitPoint(x: 0.5 + dx, y: 0.5 + dy),
            endPoint: UnitPoint(x: 0.5 - dx, y: 0.5 - dy)
        )
    }
}

// MARK: - Type

struct CapsLabel: ViewModifier {
    var style: Font.TextStyle

    func body(content: Content) -> some View {
        content
            .font(.system(style, weight: .semibold).width(.expanded))
            .tracking(1.4)
            .textCase(.uppercase)
            // Engraved labels are secondary; past AX1 they crowd out what they label.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

/// Text cut into brass: dark in the groove, and a hairline of light where the
/// groove's far wall faces the light. That wall is on the side away from the
/// light, so the hairline sits along the shadow's direction. It takes the
/// brass's own light and fades as the light falls lower across the plate.
/// With the light overhead it settles just below the letters.
struct Engraved: ViewModifier {
    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?

    func body(content: Content) -> some View {
        let light = instrument?.plate ?? .studio
        let lip = Self.lip(light)
        content
            .foregroundStyle(Palette.engraving)
            .shadow(color: Color(rgb: light.brassLight, opacity: 0.38 * light.facing), radius: 0, x: lip.width, y: lip.height)
    }

    /// The hairline's offset on screen, 0.8 pt away from the light.
    static func lip(_ light: SurfaceLight) -> CGSize {
        let away = light.shadow(height: 1)
        let lean = smoothstep(0.05, 0.3, away.length)
        let direction = (away.normalized * lean + Vector2(0, -1) * (1 - lean)).normalized
        return direction.screen(0.8)
    }
}

/// Lays its one subview, a centred paragraph, out at the narrowest width that
/// needs no more lines than the widest would: lines of even length, and no
/// last line left with one word. Citations and the paper's body.
struct Balanced: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let text = subviews.first else { return .zero }
        let width = Self.width(for: text, within: proposal.width)
        let size = text.sizeThatFits(ProposedViewSize(width: width, height: nil))
        // Take the whole width offered, so the paragraph stays centred in it.
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        return CGSize(width: offered ?? size.width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let text = subviews.first else { return }
        let width = Self.width(for: text, within: bounds.width)
        text.place(at: CGPoint(x: bounds.midX, y: bounds.minY), anchor: .top, proposal: ProposedViewSize(width: width, height: nil))
    }

    /// The narrowest width at which the paragraph is no taller than at the
    /// widest: a few measurements, halving the range each time.
    private static func width(for text: LayoutSubview, within available: CGFloat?) -> CGFloat {
        let widest = available.flatMap { $0.isFinite ? $0 : nil } ?? text.sizeThatFits(.unspecified).width
        let height = text.sizeThatFits(ProposedViewSize(width: widest, height: nil)).height
        var low = widest * 0.4, high = widest
        for _ in 0..<10 {
            let middle = (low + high) / 2
            if text.sizeThatFits(ProposedViewSize(width: middle, height: nil)).height <= height + 0.5 {
                high = middle
            } else {
                low = middle
            }
        }
        return high.rounded(.up)
    }
}

extension View {
    func capsLabel(_ style: Font.TextStyle = .caption2) -> some View { modifier(CapsLabel(style: style)) }
    func engraved() -> some View { modifier(Engraved()) }
}

// MARK: - Surfaces

/// Navy wool: a deep vignette with the faintest twill, in the room's light.
/// The bright middle leans a little toward the key light, and the whole cloth
/// lifts or dims a few percent with the light from everywhere. The cloth's own
/// colours are scaled rather than greyed, so at night it stays navy. `lift`
/// scales them further: the board's cloth is lifted 6 % off the room's.
struct WoolBackground: View {
    var fillsScreen = true
    var room: SurfaceLight = .studio
    var lift: Double = 1

    var body: some View {
        let level = Self.level(in: room) * lift
        let lean = Self.lean(in: room)
        ZStack {
            RadialGradient(
                colors: Self.cloth.map { Color(rgb: $0 * level) },
                center: UnitPoint(x: CGFloat(0.5 + lean.x), y: CGFloat(0.36 - lean.y)),
                startRadius: 10,
                endRadius: 720
            )
            WoolTwill()
        }
        .allowsHitTesting(false)
        .ignoresSafeArea(edges: fillsScreen ? .all : [])
    }

    /// `Palette.navyLift`, `navy` and `navyDeep`, centre to edge, as light
    /// levels the room can scale.
    private static let cloth = [
        RGB(0x1A / 255, 0x27 / 255, 0x3C / 255),
        RGB(0x11 / 255, 0x1C / 255, 0x2E / 255),
        RGB(0x07 / 255, 0x0D / 255, 0x16 / 255),
    ]

    /// 1 under the studio light, a few percent darker under a night sky and a
    /// touch brighter by day.
    private static func level(in room: SurfaceLight) -> Double {
        let change = 0.3 * (room.ambient.luma - SurfaceLight.studio.ambient.luma)
        return min(1.05, max(0.93, 1 + change))
    }

    /// How far the bright middle leans toward the light: device space (y up),
    /// fractions of the screen, never more than 6 %. A faint key light hardly
    /// moves it.
    private static func lean(in room: SurfaceLight) -> Vector2 {
        room.light.xy.clamped(to: 1) * (0.06 * min(1, max(0, room.keyIntensity)))
    }
}

/// The twill on its own, with nothing to change, so a new light doesn't redraw it.
private struct WoolTwill: View {
    var body: some View {
        Canvas { context, size in
            var twill = Path()
            var x = -size.height
            while x < size.width {
                twill.move(to: CGPoint(x: x, y: 0))
                twill.addLine(to: CGPoint(x: x + size.height, y: size.height))
                x += 3
            }
            context.stroke(twill, with: .color(.white.opacity(0.017)), lineWidth: 0.5)
        }
    }
}

/// The wool in the driver's slow room light. Without a driver (previews,
/// still pictures) it takes the studio light.
struct LitWool: View {
    var fillsScreen: Bool

    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?

    init(fillsScreen: Bool = true) {
        self.fillsScreen = fillsScreen
    }

    var body: some View {
        WoolBackground(fillsScreen: fillsScreen, room: instrument?.room ?? .studio)
    }
}

/// Fine horizontal brushing for plates.
struct BrushedLines: View {
    var body: some View {
        Canvas { context, size in
            var light = Path(), dark = Path()
            var y: CGFloat = 0
            var flip = false
            while y < size.height {
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y))
                line.addLine(to: CGPoint(x: size.width, y: y))
                if flip { light.addPath(line) } else { dark.addPath(line) }
                flip.toggle()
                y += 1.4
            }
            context.stroke(light, with: .color(.white.opacity(0.07)), lineWidth: 0.5)
            context.stroke(dark, with: .color(.black.opacity(0.05)), lineWidth: 0.5)
        }
        .allowsHitTesting(false)
    }
}

/// The flat brass around the compass: how far it stands off the wool, and how
/// dark it may get. Heights are fractions of `scale` points, about the
/// compass's own radius, so a plate's shadow falls the same way and as far as
/// the compass's would at that height.
enum Relief {
    static let scale: CGFloat = 180
    /// The nameplate's height is the one in "Heights" in docs/instrument.md.
    static let plate = 0.05
    static let button = 0.033
    static let pressedButton = 0.012
    static let screw = 0.003
    /// The switchboard's cloth over the room's, a switch's shoe over its
    /// slot's floor, and how deep the slot is cut.
    static let board = 0.02
    static let shoe = 0.02
    static let slotDepth = 0.012

    /// Keepsakes aren't at the compass's scale: their heights are fractions of
    /// the pin's (or the seal's) own width, the second table under "Heights" in
    /// docs/instrument.md.
    enum Pin {
        /// The pin over the wool; the reveal lifts it from `lifting`.
        static let pin = 0.04
        static let lifting = 0.01
        /// A star pin's medallion over its rays.
        static let medallion = 0.012
        /// The emblem over the enamel.
        static let emblem = 0.02
        /// The cloison over the enamel.
        static let cloison = 0.006
        /// The enamel's cell, below the gilt.
        static let cell = 0.008
        /// The seal over the wool or the paper.
        static let seal = 0.03
        /// An empty place, pressed into the wool.
        static let emptyPlace = 0.03
        /// A ribbon over the wool, as a fraction of its width.
        static let ribbon = 0.02
    }

    /// What to multiply flat brass by. The nameplate and the buttons carry
    /// engraved text, so like the card they're never lit below a floor that
    /// keeps it readable at night; the bezel, which carries none, can go darker.
    static func tint(_ light: SurfaceLight) -> Color {
        Color(rgb: light.brassLight.clamped(0.9, 1.15))
    }
}

struct ScrewHead: View {
    var slotAngle: Double
    var size: CGFloat = 9
    var light: SurfaceLight = .studio

    var body: some View {
        // The domed head's highlight sits on the side facing the light.
        let toward = light.light.xy.clamped(to: 1)
        let highlight = UnitPoint(x: CGFloat(0.5 + 0.3 * toward.x), y: CGFloat(0.5 - 0.3 * toward.y))
        let shadow = light.shadow(height: Relief.screw).screen(Relief.scale)
        Circle()
            .fill(EllipticalGradient(colors: [Palette.brassLight, Palette.brass, Palette.brassDark], center: highlight, startRadiusFraction: 0, endRadiusFraction: 0.7))
            .overlay(Circle().strokeBorder(Palette.brassDeep.opacity(0.6), lineWidth: 0.6))
            .overlay(
                Capsule()
                    .fill(Palette.brassDeep.opacity(0.75))
                    .frame(width: size * 0.78, height: max(1, size * 0.13))
                    .rotationEffect(.degrees(slotAngle))
            )
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(0.46 * (0.35 + 0.65 * light.shadowStrength)), radius: 0.5, x: shadow.width, y: shadow.height)
    }
}

/// A brass edge lit by `light`: bright where it faces the light, dark
/// opposite, and lit all round when the light is straight overhead.
struct PlateEdge<EdgeShape: InsettableShape>: View {
    var shape: EdgeShape
    var light: SurfaceLight
    var lineWidth: CGFloat = 1.2

    var body: some View {
        let contrast = smoothstep(0.05, 0.45, light.light.xy.length)
        ZStack {
            shape.strokeBorder(Palette.brass, lineWidth: lineWidth)
            shape.strokeBorder(Brass.edge(toward: light.lightAngle), lineWidth: lineWidth)
                .opacity(contrast)
        }
    }
}

/// A screwed-on brass nameplate, in the same light as the compass. Brushing
/// across the grain spreads a highlight along it, so the plate shows a soft
/// upright band of light on the light's side, fading as the light moves off
/// toward its edge. The edge facing the light catches it, and the shadow falls
/// on the wool the way the compass's does.
struct BrassPlate: View {
    var cornerRadius: CGFloat = 18
    var light: SurfaceLight = .studio

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let shadow = light.shadow(height: Relief.plate).screen(Relief.scale)
        shape
            .fill(Brass.plate)
            .overlay(BrushedLines().clipShape(shape))
            .overlay(Self.sheen(light).clipShape(shape))
            .overlay(shape.inset(by: 7).stroke(Palette.brassDark.opacity(0.55), lineWidth: 0.8))
            .overlay(shape.inset(by: 7.8).stroke(Palette.brassLight.opacity(0.45), lineWidth: 0.5))
            .overlay(PlateEdge(shape: shape, light: light))
            .overlay(alignment: .topLeading) { ScrewHead(slotAngle: 35, light: light).padding(12) }
            .overlay(alignment: .topTrailing) { ScrewHead(slotAngle: -20, light: light).padding(12) }
            .overlay(alignment: .bottomLeading) { ScrewHead(slotAngle: 80, light: light).padding(12) }
            .overlay(alignment: .bottomTrailing) { ScrewHead(slotAngle: 10, light: light).padding(12) }
            .colorMultiply(Relief.tint(light))
            .shadow(
                color: .black.opacity(0.66 * (0.35 + 0.65 * light.shadowStrength)),
                radius: CGFloat(10 + 12 * light.softness),
                x: shadow.width,
                y: shadow.height
            )
    }

    /// The band of light across the brushing, in the key light's colour. It
    /// slides toward the light and needs the light in front of the plate.
    static func sheen(_ light: SurfaceLight) -> LinearGradient {
        let across = min(1, max(-1, light.light.x))
        let centre = 0.5 + 0.4 * across
        let strength = max(0, light.keyIntensity) * (1 - abs(across)) * smoothstep(-0.05, 0.25, light.light.z)
        return LinearGradient(
            colors: [
                Color(rgb: light.keyColor, opacity: 0),
                Color(rgb: light.keyColor, opacity: 0.3 * strength),
                Color(rgb: light.keyColor, opacity: 0),
            ],
            startPoint: UnitPoint(x: CGFloat(centre - 0.22), y: 0.5),
            endPoint: UnitPoint(x: CGFloat(centre + 0.22), y: 0.5)
        )
    }
}

/// The nameplate in the compass's own light, so its sheen and shadow move with
/// the instrument's. The driver republishes that light only when it visibly
/// changes, so the plate isn't redrawn for every frame. Without a driver, the
/// studio light.
struct LitPlate: View {
    var cornerRadius: CGFloat

    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?

    init(cornerRadius: CGFloat = 18) {
        self.cornerRadius = cornerRadius
    }

    var body: some View {
        BrassPlate(cornerRadius: cornerRadius, light: light)
    }

    private var light: SurfaceLight {
        guard let instrument else { return .studio }
        return instrument.plate
    }
}

// MARK: - Buttons

struct BrassButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        BrassButtonBody(configuration: configuration)
    }

    /// A brass push button in the room's light. Pressed, it sinks toward the
    /// wool: it moves down, its shadow shortens and tightens, it darkens a
    /// little, and a light tap is felt as it goes down.
    private struct BrassButtonBody: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var isEnabled
        @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?
        @AppStorage(DefaultsKey.haptics) private var hapticsOn = true

        var body: some View {
            let pressed = configuration.isPressed
            let light = instrument?.room ?? .studio
            let height = pressed ? Relief.pressedButton : Relief.button
            let shadow = light.shadow(height: height).screen(Relief.scale)
            let blur = pressed ? 2.5 + 3 * light.softness : 6 + 8 * light.softness
            let darkness = (pressed ? 0.7 : 0.6) * (0.35 + 0.65 * light.shadowStrength)
            let feel = hapticsOn
            configuration.label
                .font(.system(.headline, design: .serif, weight: .semibold))
                // A label that wraps at large sizes stays centred in the capsule.
                .multilineTextAlignment(.center)
                .engraved()
                .padding(.horizontal, 24)
                .padding(.vertical, 15)
                .frame(maxWidth: .infinity)
                .background(
                    Capsule()
                        .fill(Brass.plate)
                        .overlay(BrushedLines().clipShape(Capsule()))
                        .overlay(Capsule().inset(by: 4).stroke(Palette.brassDark.opacity(0.5), lineWidth: 0.7))
                        .overlay(PlateEdge(shape: Capsule(), light: light))
                        .colorMultiply(Relief.tint(light))
                )
                .brightness(pressed ? -0.06 : 0)
                .offset(y: pressed ? 1.5 : 0)
                .saturation(isEnabled ? 1 : 0.15)
                .opacity(isEnabled ? 1 : 0.45)
                .shadow(color: .black.opacity(darkness), radius: CGFloat(blur), x: shadow.width, y: shadow.height)
                .animation(.easeOut(duration: 0.14), value: pressed)
                .sensoryFeedback(.impact(weight: .light), trigger: pressed, condition: { _, isDown in isDown && feel })
        }
    }
}

/// A quieter button: brass hairline on navy.
struct GhostButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .serif, weight: .regular))
            .multilineTextAlignment(.center)
            .foregroundStyle(Palette.brassLight)
            .padding(.horizontal, 20)
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity)
            .background(Capsule().strokeBorder(Palette.brass.opacity(0.6), lineWidth: 0.9))
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

// MARK: - The switchboard's brass

/// A switch's shoe: a flat brass block that slides in its slot, the same
/// brass as the nameplate and the push buttons, in the room's light. Its lit
/// edge faces the light and its shadow lies on the slot's floor away from it.
/// Three engraved grip lines.
struct BrassShoe: View {
    static let size = CGSize(width: 88, height: 26)

    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let light = instrument?.room ?? .studio
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        let shadow = light.shadow(height: Relief.shoe).screen(Relief.scale)
        ZStack {
            shape
                .fill(Brass.plate)
                .overlay(BrushedLines().clipShape(shape))
                .overlay(BrassPlate.sheen(light).clipShape(shape))
                .overlay(PlateEdge(shape: shape, light: light, lineWidth: 1))
                .overlay {
                    if contrast == .increased {
                        shape.inset(by: 1.5).stroke(Palette.engraving, lineWidth: 1)
                    }
                }
                .colorMultiply(Relief.tint(light))
                .shadow(
                    color: .black.opacity(0.6 * (0.35 + 0.65 * light.shadowStrength)),
                    radius: 2.5,
                    x: shadow.width,
                    y: shadow.height
                )
            HStack(spacing: 3.8) {
                ForEach(0..<3, id: \.self) { _ in
                    Rectangle().frame(width: 1.2, height: 12)
                }
            }
            .engraved()
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .accessibilityHidden(true)
    }
}

/// The slot a switch's shoe runs in, cut 0.012 r into the board: a dark
/// floor, a brass hairline round it, and a centre mark where the detent gives
/// way. The walls on the light's side shade the floor beside them; the far
/// walls catch a hairline of light.
struct EngravedSlot: View {
    static let height: CGFloat = 30

    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let light = instrument?.room ?? .studio
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        // How far the near walls' shadow reaches across the floor, and which way.
        let reach = CGFloat(light.shadow(height: Relief.slotDepth).length) * Relief.scale
        let away = Engraved.lip(light)   // 0.8 pt, away from the light
        let unit = CGSize(width: away.width / 0.8, height: away.height / 0.8)
        let wall = max(0.6, reach)
        shape
            .fill(Color(hex: 0x0A111D))
            .overlay(
                shape
                    .stroke(Color.black.opacity(0.55), lineWidth: wall)
                    .offset(x: unit.width * wall, y: unit.height * wall)
                    .blur(radius: 0.6)
                    .clipShape(shape)
            )
            .overlay(
                shape
                    .stroke(Palette.brassLight.opacity(0.10), lineWidth: 1)
                    .offset(x: -unit.width, y: -unit.height)
                    .clipShape(shape)
            )
            .overlay(alignment: .top) { centreMark }
            .overlay(alignment: .bottom) { centreMark }
            .overlay(shape.strokeBorder(Palette.brass.opacity(contrast == .increased ? 1 : 0.38), lineWidth: 0.8))
            .frame(height: Self.height)
            .accessibilityHidden(true)
    }

    private var centreMark: some View {
        Rectangle()
            .fill(Palette.brass.opacity(contrast == .increased ? 0.8 : 0.38))
            .frame(width: 0.8, height: 6)
    }
}

/// The board's top edge: a brass hairline, bright where it faces the light
/// and brass deep opposite, as `PlateEdge` lights an edge.
struct BrassHairline: View {
    var light: SurfaceLight

    var body: some View {
        let contrast = smoothstep(0.05, 0.45, light.light.xy.length)
        ZStack {
            Rectangle().fill(Palette.brass)
            Rectangle().fill(Brass.edge(toward: light.lightAngle)).opacity(contrast)
        }
        .frame(height: 0.8)
        .accessibilityHidden(true)
    }
}

struct SectionTitle: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        // The words take the width they need and the rule takes what's left,
        // so a heading wraps only when it's wider than the row.
        HStack(spacing: 12) {
            Text(text).capsLabel(.caption).foregroundStyle(Palette.brass)
                .layoutPriority(1)
            Rectangle().fill(Palette.brass.opacity(0.25))
                .frame(height: 0.7)
                .frame(minWidth: 24)
        }
    }
}

// MARK: - Chrome

/// The floating header buttons share one Liquid Glass container on iOS 26 and
/// later, so their glass is rendered together. Earlier, just the buttons.
struct ChromeGlassGroup<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer { content }
        } else {
            content
        }
    }
}

enum ChromeShape {
    case circle, capsule
}

/// System glass for a floating header button, untinted. Before iOS 26 the
/// round button keeps its brass hairline ring and the capsule has nothing behind it.
private struct ChromeGlass: ViewModifier {
    var shape: ChromeShape

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.interactive(), in: shape == .circle ? AnyShape(Circle()) : AnyShape(Capsule()))
        } else {
            content.background {
                if shape == .circle {
                    Circle().strokeBorder(Palette.brass.opacity(0.45), lineWidth: 0.8)
                }
            }
        }
    }
}

extension View {
    func chromeGlass(_ shape: ChromeShape) -> some View { modifier(ChromeGlass(shape: shape)) }
}
