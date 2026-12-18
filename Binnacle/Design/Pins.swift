import SwiftUI
import BinnacleCore

// Pins are die-struck gilt brass with champlevé enamel: the enamel fired into
// recessed cells and polished, the emblem standing proud of it in polished
// metal. Every highlight and shadow on them is a readout of the room light,
// as on the wool and the buttons: in the app `instrument.room`, on cards and
// in previews the studio light. The generated set (KeepsakeArt.swift) is
// relit per pixel by `keepsake` in Keepsake.metal; on its enamel, oxidised
// brass and wax a little of the painted gloss stays, scaled by the light,
// not moved. Scapa Flow, a missing piece and `-art code` are struck here in
// code, where nothing is painted on. Heights are in `Relief.Pin`; the
// construction is in docs/instrument.md ("Keepsakes").

// MARK: - Light

/// The room light as a pin reads it: its direction rounded to 2° and its
/// levels to 0.02, so a case of pins redraws only when the change would show
/// on a pin.
struct PinLight: Equatable, Sendable {
    /// Toward the key light, device space (y up), unit length.
    var light: Vector3
    var keyColor: RGB
    var keyIntensity: Double
    var softness: Double
    var shadowStrength: Double
    /// Multiply brass by this (`Relief.tint`).
    var brassLight: RGB
    /// What lights paper: the compass card's rule, never below 62 %.
    var paperLight: RGB

    init(_ surface: SurfaceLight) {
        let azimuth = Self.step(atan2(surface.light.y, surface.light.x) * 180 / .pi, 2) * .pi / 180
        let elevation = Self.step(asin(min(1, max(-1, surface.light.z))) * 180 / .pi, 2) * .pi / 180
        light = Vector3(cos(elevation) * cos(azimuth), cos(elevation) * sin(azimuth), sin(elevation))
        keyColor = Self.step(surface.keyColor)
        keyIntensity = Self.step(surface.keyIntensity, 0.02)
        softness = Self.step(surface.softness, 0.02)
        shadowStrength = Self.step(surface.shadowStrength, 0.02)
        brassLight = Self.step(surface.brassLight)
        let key = surface.keyColor * (surface.keyIntensity * max(0, surface.light.z))
        let lamp = Lighting.lampColor * (surface.lamp * max(0, Lighting.lampDirection.z))
        paperLight = Self.step((surface.ambient + key + lamp).clamped(0.62, 1.15))
    }

    /// The studio light, for cards and previews.
    static let studio = PinLight(.studio)

    /// The light in the frame of a pin turned `degrees` about the screen's
    /// upright axis: `L′ = (Lx cos θ − Lz sin θ, Ly, Lx sin θ + Lz cos θ)`. As
    /// the pin turns in the hand, its bevel's light, the relief's walls and
    /// the enamel's gloss sweep across it.
    func turned(_ degrees: Double) -> PinLight {
        let a = degrees * .pi / 180
        var next = self
        next.light = Vector3(light.x * cos(a) - light.z * sin(a), light.y, light.x * sin(a) + light.z * cos(a))
        return next
    }

    /// How far the light leans off the face: 0 straight overhead.
    var lean: Double { light.xy.length }

    /// How much brighter the side toward the light is than the far side:
    /// none straight overhead, full from 0.45 off. `PlateEdge`'s rule.
    var contrast: Double { smoothstep(0.05, 0.45, lean) }

    /// Toward the light on screen (y down), unit length. Straight overhead it
    /// reads as from the top of the screen, as `Engraved.lip` settles.
    var toward: (dx: CGFloat, dy: CGFloat) {
        let xy = light.xy
        guard xy.length > 1e-3 else { return (0, -1) }
        let n = xy.normalized
        return (CGFloat(n.x), CGFloat(-n.y))
    }

    /// The light's direction on screen, degrees clockwise from three o'clock, for `Brass.edge(toward:)`.
    var lightAngle: Double { -atan2(light.y, light.x) * 180 / .pi }

    /// Where the shadow of something `height` above a surface falls, on screen
    /// (y down), in the same units as `height`: `SurfaceLight.shadow(height:)`.
    func shadow(height: Double) -> CGSize {
        (light.xy * (-height / max(light.z, 0.3))).clamped(to: 2.5 * height).screen(1)
    }

    /// How dark a shadow on the wool is: `BrassPlate`'s rule.
    var shadowOpacity: Double { 0.55 * (0.35 + 0.65 * shadowStrength) }

    /// What brass is multiplied by: `Relief.tint`.
    var tint: Color { Color(rgb: brassLight.clamped(0.9, 1.15)) }

    private static func step(_ value: Double, _ size: Double) -> Double { (value / size).rounded() * size }
    private static func step(_ c: RGB) -> RGB { RGB(step(c.r, 0.02), step(c.g, 0.02), step(c.b, 0.02)) }
}

/// Keepsakes in the app read the driver's slow room light, like `LitWool`;
/// without a driver (previews), the studio light. Only this view reads the
/// light, so a change redraws the keepsake and not the screen around it.
struct RoomLit<Content: View>: View {
    @ViewBuilder var content: (PinLight) -> Content

    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?

    var body: some View {
        content(PinLight(instrument?.room ?? .studio))
    }
}

/// A pin in the room's light.
struct LitPin: View {
    let badge: BadgeID
    var size: CGFloat

    var body: some View {
        RoomLit { PinView(badge: badge, size: size, light: $0).equatable() }
    }
}

// MARK: - Styles

/// How each pin is struck: its form, enamel, finish, emblem and ribbon.
struct PinStyle {
    enum Form { case roundel, shield, lozenge, star }

    /// Polished gilt relief, or darkened (oxidised) brass on pale enamel,
    /// which keeps the emblem metal rather than print.
    enum Finish { case gilt, oxidised }

    let form: Form
    let enamel: Color
    var finish: Finish = .gilt
    let emblem: Emblem
    /// Stripes left to right as seen, in millimetres of a 32 mm ribbon.
    let ribbon: [(Color, Double)]

    var shape: AnyShape {
        switch form {
        case .roundel: AnyShape(Circle())
        case .shield: AnyShape(ShieldShape())
        case .lozenge: AnyShape(LozengeShape())
        case .star: AnyShape(CompassStarShape())
        }
    }

    func outline(in rect: CGRect) -> Path {
        switch form {
        case .roundel: Path(ellipseIn: rect)
        case .shield: ShieldShape().path(in: rect)
        case .lozenge: LozengeShape().path(in: rect)
        case .star: CompassStarShape().path(in: rect)
        }
    }

    /// Where the emblem's 100-unit box sits, as fractions of the pin's width:
    /// its size, and how far below the centre (negative: above).
    var emblemBox: (size: CGFloat, drop: CGFloat) {
        switch form {
        case .roundel: (0.58, 0)
        case .shield: (0.52, -0.03)
        case .lozenge: (0.46, 0)
        case .star: (0.42, 0)
        }
    }
}

extension BadgeID {
    var pin: PinStyle {
        let navy = Palette.navy, ivory = Palette.ivory, brass = Palette.brass
        let green = Palette.bottleGreen, oxblood = Palette.oxblood, saltire = Palette.saltire, ice = Palette.ice
        switch self {
        case .firstWatch:
            return PinStyle(form: .roundel, enamel: Palette.navyLift, emblem: .firstWatch, ribbon: [(navy, 12), (ivory, 8), (navy, 12)])
        case .chartedWaters:
            return PinStyle(form: .shield, enamel: green, emblem: .chartedWaters, ribbon: [(green, 7), (ivory, 3), (green, 12), (ivory, 3), (green, 7)])
        case .oldHand:
            return PinStyle(form: .shield, enamel: navy, emblem: .oldHand, ribbon: [(navy, 7), (brass, 3), (navy, 12), (brass, 3), (navy, 7)])
        case .shoreLeave:
            return PinStyle(form: .roundel, enamel: oxblood, emblem: .shoreLeave, ribbon: [(oxblood, 12), (ivory, 8), (oxblood, 12)])
        case .overland:
            return PinStyle(form: .lozenge, enamel: Palette.slate, emblem: .overland, ribbon: [(Palette.slate, 13), (oxblood, 6), (Palette.slate, 13)])
        case .boxingTheCompass:
            return PinStyle(form: .star, enamel: ivory, finish: .oxidised, emblem: .boxingTheCompass,
                            ribbon: [(Palette.ink, 6), (ivory, 6), (Palette.signal, 8), (ivory, 6), (Palette.ink, 6)])
        case .allWeathers:
            // Winter, spring, summer, autumn.
            return PinStyle(form: .roundel, enamel: Palette.storm, emblem: .allWeathers, ribbon: [(ice, 8), (green, 8), (brass, 8), (oxblood, 8)])
        case .courtesyFlag:
            return PinStyle(form: .roundel, enamel: green, emblem: .courtesyFlag, ribbon: [(saltire, 11), (brass, 10), (green, 11)])
        case .northernWaters:
            return PinStyle(form: .shield, enamel: saltire, emblem: .northernWaters, ribbon: [(saltire, 12), (ivory, 8), (saltire, 12)])
        case .scapaFlow:
            return PinStyle(form: .lozenge, enamel: saltire, emblem: .scapaFlow, ribbon: [(navy, 6), (saltire, 6), (ivory, 8), (saltire, 6), (navy, 6)])
        case .sixtyNorth:
            return PinStyle(form: .star, enamel: navy, emblem: .sixtyNorth, ribbon: [(navy, 12), (ice, 8), (navy, 12)])
        case .arcticCircle:
            return PinStyle(form: .roundel, enamel: ice, finish: .oxidised, emblem: .arcticCircle, ribbon: [(ice, 12), (saltire, 8), (ice, 12)])
        }
    }
}

// MARK: - The pin

/// An enamel pin: the generated piece where the catalog has one, relit;
/// otherwise struck in code (gilt body, polished bevel, enamel in its cell, a
/// raised cloison, the key light's gloss in the glass, and the emblem in
/// relief). Equatable on what it draws, so a case of pins redraws only when
/// the rounded light changes.
struct PinView: View, Equatable {
    let badge: BadgeID
    var size: CGFloat = 80
    var light: PinLight = .studio
    /// Over the wool, as a fraction of the pin's width.
    var height: Double = Relief.Pin.pin

    @Environment(\.colorSchemeContrast) private var contrast

    nonisolated static func == (a: PinView, b: PinView) -> Bool {
        a.badge == b.badge && a.size == b.size && a.light == b.light && a.height == b.height
    }

    var body: some View {
        if let art = KeepsakeArt.entry(.pin(badge)) {
            ArtPiece(entry: art, size: size, light: light, height: height)
        } else {
            struck
        }
    }

    /// The code-drawn pin: Scapa Flow's, and the fallback for the rest. Under
    /// the studio light the cards' grain lies over its metal, its rim and its
    /// raised emblem, not its enamel, so its flat gradients read as a struck,
    /// cast surface beside the generated pieces' (docs/cards.md, critique item
    /// 7). Not on the enamel, which is glass-smooth on the generated pieces:
    /// over it, at 0.35, the grain made Scapa Flow read as sanded card in run
    /// 50236439048 beside the generated Overland. The
    /// studio light is the cards', and also a pin's in the app wherever
    /// `RoomLit` finds no instrument driver (previews, and any screen not
    /// given one), so the grain shows there too. The grain is masked to the
    /// pin's metal first (rim, emblem and cloison line, not the enamel) and blended last: a blend mode inside the mask
    /// may be drawn in a layer of its own, isolated from the pin, and the
    /// overlay would then lay a flat grey veil over it instead of graining
    /// it. Claude's default, the owner's to change.
    private var struck: some View {
        let style = badge.pin
        let increased = contrast == .increased
        return ZStack {
            DropShadow(shape: style.shape, size: size, height: height, light: light)
            Canvas { context, canvas in
                Strike.pin(style, in: CGRect(origin: .zero, size: canvas), light: light, context: context, increaseContrast: increased)
            }
            .colorMultiply(light.tint)
            .overlay {
                if light == .studio {
                    CardGrain()
                        .mask {
                            ZStack {
                                PinMetal(style: style).fill(style: FillStyle(eoFill: true))
                                PinEmblemMetal(style: style).fill()
                                PinCloisonMetal(style: style, light: light)
                            }
                        }
                        .opacity(Self.studioGrain)
                        .blendMode(.overlay)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    /// The grain's opacity over a code-drawn pin's metal under the studio
    /// light: 0.22 (0.35 before) brings the metal's fine texture to about the
    /// generated Overland's, by run 50236439048's measure (about 2.4 grey
    /// levels against the ungrained 1.8).
    static let studioGrain = 0.22
}

/// A struck pin's metal round its enamel: its outline less its field
/// (`Strike.field`), filled even-odd. The emblem raised on the field is
/// metal too (`PinEmblemMetal`).
private struct PinMetal: Shape {
    let style: PinStyle

    func path(in rect: CGRect) -> Path {
        var path = style.outline(in: rect)
        path.addPath(Strike.field(style, in: rect))
        return path
    }
}

/// The emblem raised on a struck pin's field, where `Strike.pin` strikes it.
private struct PinEmblemMetal: Shape {
    let style: PinStyle

    func path(in rect: CGRect) -> Path {
        style.emblem.path(in: Strike.emblemBox(style, in: rect))
    }
}

/// The raised gilt line inside a struck pin's field, drawn as `Strike.pin`
/// draws it (`Strike.strokeCloison`): its dark and lit strokes, each offset
/// along the light, clipped to the field. Metal, so grained with the rim and
/// the emblem (it was left smooth with the enamel in run 50274972688). In run
/// 50366107284 this was one path, the two stroked paths' union intersected
/// with the field, filled, and the grain lay over the whole field: the path
/// filled all of it, for a reason not established. Drawing the strokes as
/// the pin does uses no path arithmetic.
private struct PinCloisonMetal: View {
    let style: PinStyle
    let light: PinLight

    var body: some View {
        Canvas { context, canvas in
            let rect = CGRect(origin: .zero, size: canvas)
            guard let cloison = Strike.cloison(style, in: rect) else { return }
            Strike.strokeCloison(cloison, field: Strike.field(style, in: rect), light: light, context: context,
                                 dark: .color(.black), lit: .color(.black))
        }
    }
}

/// The seal on sealed orders, which are opened when they're earned: the
/// generated rose seal where the catalog has it, its rose raised; otherwise,
/// in code, red wax, its dome lit from the light's side, pressed with the
/// binnacle.
struct WaxSeal: View {
    var size: CGFloat = 64
    var light: PinLight = .studio
    /// Over the paper, as a fraction of its width; a card passes its own lift.
    var height: Double = Relief.Pin.seal

    var body: some View {
        if let art = KeepsakeArt.entry(.seal) {
            ArtPiece(entry: art, size: size, light: light, height: height)
        } else {
            ZStack {
                DropShadow(shape: AnyShape(WaxSealShape()), size: size, height: height, light: light)
                Canvas { context, canvas in
                    Strike.seal(in: CGRect(origin: .zero, size: canvas), light: light, context: context)
                }
            }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
        }
    }
}

/// A pin not yet earned: its form pressed into the wool, with no ghost of the
/// emblem, so earning it is the first time it's seen.
struct EmptyPinPlace: View {
    let badge: BadgeID
    var size: CGFloat = 76
    var light: PinLight = .studio

    var body: some View {
        Canvas { context, canvas in
            let rect = CGRect(origin: .zero, size: canvas)
            let place = badge.pin.outline(in: rect)
            context.fill(place, with: .color(Color(.sRGB, red: 4 / 255, green: 8 / 255, blue: 14 / 255, opacity: 0.30)))
            Strike.recess(place, unit: rect.width, depth: Relief.Pin.emptyPlace, hairline: Palette.brassLight.opacity(0.12), light: light, context: context)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// A pin's back, seen as it turns over on the award sheet: plain gilt, named
/// round its rim as a medal is, with the pin's name over the serial.
struct PinReverse: View {
    let badge: BadgeID
    var size: CGFloat
    var serial: Int
    var light: PinLight = .studio

    var body: some View {
        let style = badge.pin
        let title = BadgeCatalog.definition(badge).title.uppercased()
        let number = KeepsakeCopy.serial(serial).uppercased()
        ZStack {
            DropShadow(shape: style.shape, size: size, height: Relief.Pin.lifting, light: light)
            Canvas { context, canvas in
                let rect = CGRect(origin: .zero, size: canvas)
                let s = rect.width
                let outline = style.outline(in: rect)
                Strike.gilt(outline, in: rect, light: light, context: context)
                Strike.bevel(outline, in: rect, width: 0.03 * s, light: light, context: context)
                // A turned ring, and the names struck round inside it.
                let ring = Path(ellipseIn: rect.insetBy(dx: 0.16 * s, dy: 0.16 * s))
                Strike.recess(ring, unit: s, depth: 0.004, hairline: Palette.brassLight.opacity(0.5), light: light, context: context)
                Strike.arc(title, radius: 0.27 * s, top: true, size: 0.058 * s, in: rect, light: light, context: context)
                Strike.arc(number, radius: 0.27 * s, top: false, size: 0.05 * s, in: rect, light: light, context: context)
            }
            .colorMultiply(light.tint)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// A keepsake's shadow on the wool: its outline in black, offset by the
/// light's shadow at `height` × its width and blurred by the light's softness.
/// Under the studio light, the ambient shadow below it too (`PinLight.ambient`).
struct DropShadow: View {
    let shape: AnyShape
    var size: CGFloat
    var height: Double
    var light: PinLight

    var body: some View {
        let fall = light.shadow(height: height)
        ZStack {
            if let ambient = light.ambient(height: height, frame: size / KeepsakeArt.fill) {
                shape
                    .fill(Color.black.opacity(ambient.opacity))
                    .offset(ambient.offset)
                    .blur(radius: ambient.blur)
            }
            shape
                .fill(Color.black.opacity(light.shadowOpacity))
                .offset(x: fall.width * size, y: fall.height * size)
                .blur(radius: (0.02 + 0.03 * light.softness) * size)
        }
    }
}

extension PinLight {
    /// Under the studio light (the cards' light), a broad, faint second shadow
    /// below the key's, as a lit studio throws: the design's ambient pass,
    /// offset 0.067 of the piece's frame (the design's 0.03, 0.06), blurred
    /// 0.035 of it, at 0.45 of the key's darkness, each × the piece's lift
    /// (`height` over a pin's, `Relief.Pin.pin`), and falling the key's way
    /// so one light casts both (docs/cards.md, critique item 4). The
    /// design's CSS blur of 0.07 is taken as twice SwiftUI's radius, a
    /// Gaussian's standard deviation: unverified until CI's cards show it.
    /// Nil under any room light, and for a piece lying flat (`height` 0, the
    /// probe's identity check): nothing changes in the app. Claude's default,
    /// the owner's to change.
    func ambient(height: Double, frame: CGFloat) -> (offset: CGSize, blur: CGFloat, opacity: Double)? {
        guard self == .studio, height > 0 else { return nil }
        let fall = shadow(height: height)
        let length = (fall.width * fall.width + fall.height * fall.height).squareRoot()
        guard length > 0 else { return nil }
        let lift = height / Relief.Pin.pin
        let reach = 0.067 * frame * lift
        return (CGSize(width: fall.width / length * reach, height: fall.height / length * reach), 0.035 * frame * lift, 0.45 * shadowOpacity)
    }
}

// MARK: - Striking

/// The drawing behind every struck keepsake, in a `Canvas`.
enum Strike {
    /// The code-drawn gilt: the body, the bevel, the cloison, the star's rays, the reverse's
    /// letters and (`Metal.gilt`) the relief. Graded on 18 December 2026, stage 2 of the generated
    /// art, onto the generated set's gilt, which it sits beside (Scapa Flow, the pin's back in the
    /// reveal, every piece drawn in code as the fallback): one factor per channel in linear light,
    /// (0.774, 0.717, 0.782), on every light colour it had, fitted so Scapa Flow's median gilt in CI
    /// run 50196529024's specimens shot lands on the set's (L*a*b* 61.2/2.5/30.1, predicted to go
    /// to about 54.9/5.3/26.4, the set's 55.0/4.8/25.2). The dark ends (brassDeep) are kept. Claude's
    /// default, the owner's to change; design/art/README.md ("Into the app") has the fit.
    enum Gilt {
        /// The body, lit end to far end (`Strike.gilt`); were #E2C98F, #C6A468, #9F7A46.
        static let body = [Color(hex: 0xCAAD80), Color(hex: 0xB18D5D), Color(hex: 0x8D683E)]
        /// The bevel's polish and the star's rays' middle; was `Palette.brass` (#B89458).
        static let polish: UInt32 = 0xA47F4E
        /// The bevel's and the cloison's lit edge and the rays' brightest; was `Palette.brassLight` (#EAD59D).
        static let shine: UInt32 = 0xD1B88C
    }

    /// The relief's colours for each finish.
    struct Metal {
        var face: [Color]
        var lit: Color
        var dark: Color

        /// Graded with `Gilt`: the face was #DEC58C to #9F7E49, the lit walls #F4E4B4.
        static let gilt = Metal(face: [Color(hex: 0xC6AA7D), Color(hex: 0x8D6C41)], lit: Color(hex: 0xDAC5A1), dark: Palette.brassDeep)
        static let oxidised = Metal(face: [Color(hex: 0x4F391E), Color(hex: 0x2C2216)], lit: Palette.brass, dark: Color(hex: 0x0E0C0A))
    }

    /// The raised gilt line inside a struck pin's field: its path, the width of each of its
    /// two strokes (the dark and the lit), and how far each is offset from the path. nil on
    /// the star, which has none, and where the pin is drawn under 40 pt, too small for it.
    static func cloison(_ style: PinStyle, in rect: CGRect) -> (line: Path, width: CGFloat, offset: CGFloat)? {
        let s = rect.width
        guard style.form != .star, s >= 40 else { return nil }
        return (style.outline(in: rect.insetBy(dx: 0.13 * s, dy: 0.13 * s)), max(0.5, 0.011 * s), 0.003 * s)
    }

    /// Strokes the cloison inside the field, clipped to it: the dark stroke offset away
    /// from the light, the lit one toward it. `pin` draws the line with this, and the
    /// studio grain's mask (`PinCloisonMetal`) covers it with the same strokes in black.
    static func strokeCloison(_ cloison: (line: Path, width: CGFloat, offset: CGFloat), field: Path, light: PinLight,
                              context: GraphicsContext, dark: GraphicsContext.Shading, lit: GraphicsContext.Shading) {
        let t = light.toward, n = cloison.offset, w = cloison.width
        var line = context
        line.clip(to: field)
        line.stroke(cloison.line.offsetBy(dx: -t.dx * n, dy: -t.dy * n), with: dark, lineWidth: w)
        line.stroke(cloison.line.offsetBy(dx: t.dx * n, dy: t.dy * n), with: lit, lineWidth: w)
    }

    /// The square the emblem is struck in: `PinStyle.emblemBox` on the pin's centre.
    static func emblemBox(_ style: PinStyle, in rect: CGRect) -> CGRect {
        let place = style.emblemBox
        let side = place.size * rect.width
        return CGRect(x: rect.midX - side / 2, y: rect.midY + place.drop * rect.width - side / 2, width: side, height: side)
    }

    /// The pin's enamel field: the star's disc in its medallion, or the
    /// outline inset 0.085 of the width.
    static func field(_ style: PinStyle, in rect: CGRect) -> Path {
        let s = rect.width
        if style.form == .star {
            let r = 0.84 * 0.67 * s / 2
            return Path(ellipseIn: CGRect(x: rect.midX - r, y: rect.midY - r, width: 2 * r, height: 2 * r))
        }
        return style.outline(in: rect.insetBy(dx: 0.085 * s, dy: 0.085 * s))
    }

    static func pin(_ style: PinStyle, in rect: CGRect, light: PinLight, context: GraphicsContext, increaseContrast: Bool) {
        let s = rect.width
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let detailed = s >= 40
        let field: Path
        if style.form == .star {
            facets(centre: centre, radius: s / 2, light: light, context: context)
            context.stroke(style.outline(in: rect), with: .color(Palette.brassDeep.opacity(0.6)), lineWidth: max(0.5, 0.006 * s))
            // The medallion on the rays, with its own bevel and shadow, holds the enamel.
            let medallion = CGRect(x: centre.x - 0.335 * s, y: centre.y - 0.335 * s, width: 0.67 * s, height: 0.67 * s)
            let disc = Path(ellipseIn: medallion)
            let fall = light.shadow(height: Relief.Pin.medallion)
            context.drawLayer { layer in
                layer.addFilter(.blur(radius: 0.012 * s))
                layer.fill(disc.offsetBy(dx: fall.width * s, dy: fall.height * s), with: .color(.black.opacity(light.shadowOpacity)))
            }
            gilt(disc, in: medallion, light: light, context: context)
            bevel(disc, in: medallion, width: 0.022 * s, light: light, context: context)
            let r = 0.84 * medallion.width / 2
            let enamel = CGRect(x: centre.x - r, y: centre.y - r, width: 2 * r, height: 2 * r)
            field = Self.field(style, in: rect)
            context.fill(field, with: .color(style.enamel))
            recess(field, unit: s, depth: Relief.Pin.cell, hairline: Palette.brassLight.opacity(0.35), light: light, context: context)
            if detailed { gloss(field, in: enamel, light: light, context: context) }
        } else {
            let outline = style.outline(in: rect)
            gilt(outline, in: rect, light: light, context: context)
            bevel(outline, in: rect, width: 0.03 * s, light: light, context: context)
            let enamel = rect.insetBy(dx: 0.085 * s, dy: 0.085 * s)
            field = Self.field(style, in: rect)
            context.fill(field, with: .color(style.enamel))
            recess(field, unit: s, depth: Relief.Pin.cell, hairline: Palette.brassLight.opacity(0.35), light: light, context: context)
            if detailed {
                // A raised gilt line inside the field: dark away from the light, lit toward it.
                if let cloison = Self.cloison(style, in: rect) {
                    strokeCloison(cloison, field: field, light: light, context: context,
                                  dark: .color(.black.opacity(0.45)), lit: .color(Color(hex: Gilt.shine).opacity(0.85)))
                }
                gloss(field, in: enamel, light: light, context: context)
            }
        }
        if increaseContrast {
            context.stroke(field, with: .color(Palette.brassDeep), lineWidth: max(0.6, 0.01 * s))
        }
        let box = emblemBox(style, in: rect)
        relief(style.emblem.path(in: box), box: box, unit: s, metal: style.finish == .gilt ? .gilt : .oxidised,
               light: light, context: context, outline: increaseContrast ? 0.012 * s : nil)
    }

    /// Gilt brass, brighter on the side toward the light.
    static func gilt(_ path: Path, in rect: CGRect, light: PinLight, context: GraphicsContext) {
        let (start, end) = along(light, rect)
        context.fill(path, with: .linearGradient(
            Gradient(stops: [
                .init(color: Gilt.body[0], location: 0),
                .init(color: Gilt.body[1], location: 0.45),
                .init(color: Gilt.body[2], location: 1),
            ]),
            startPoint: start, endPoint: end))
    }

    /// The polished edge, `width` wide inside the outline: `PlateEdge`'s rule.
    static func bevel(_ path: Path, in rect: CGRect, width: CGFloat, light: PinLight, context: GraphicsContext) {
        var edge = context
        edge.clip(to: path)
        edge.stroke(path, with: .color(Color(hex: Gilt.polish)), lineWidth: 2 * width)
        let (start, end) = along(light, rect)
        edge.opacity = light.contrast
        edge.stroke(path, with: .linearGradient(Gradient(colors: [Color(hex: Gilt.shine), Palette.brassDeep]), startPoint: start, endPoint: end), lineWidth: 2 * width)
    }

    /// A recess `depth` × `unit` deep: the wall on the light's side shades the
    /// floor beside it, and the far wall catches a hairline. `EngravedSlot`'s rule.
    static func recess(_ path: Path, unit: CGFloat, depth: Double, hairline: Color?, light: PinLight, context: GraphicsContext) {
        let fall = light.shadow(height: depth)
        let reach = CGFloat((fall.width * fall.width + fall.height * fall.height).squareRoot()) * unit
        var shade = context
        shade.clip(to: path)
        shade.translateBy(x: fall.width * unit, y: fall.height * unit)
        shade.addFilter(.blur(radius: 0.004 * unit))
        shade.stroke(path, with: .color(.black.opacity(0.5 * (0.35 + 0.65 * light.shadowStrength))), lineWidth: max(1, reach * 2.2))
        if let hairline {
            let t = light.toward
            var far = context
            far.clip(to: path)
            far.translateBy(x: -t.dx * 0.6, y: -t.dy * 0.6)
            far.stroke(path, with: .color(hairline), lineWidth: 0.8)
        }
    }

    /// The key light's reflection in fired glass: a soft spot where the
    /// slightly domed field faces halfway between the light and the eye. It
    /// needs the light in front of the pin.
    static func gloss(_ field: Path, in rect: CGRect, light: PinLight, context: GraphicsContext) {
        let strength = 0.20 * light.keyIntensity * smoothstep(-0.05, 0.25, light.light.z)
        guard strength > 0.002 else { return }
        let s = rect.width, t = light.toward, k = CGFloat(light.lean) * 0.22 * s
        let spot = CGPoint(x: rect.midX + t.dx * k, y: rect.midY + t.dy * k)
        let key = Color(rgb: light.keyColor)
        var glass = context
        glass.clip(to: field)
        glass.fill(Path(rect.insetBy(dx: -s, dy: -s)), with: .radialGradient(
            Gradient(colors: [key.opacity(strength), key.opacity(0)]), center: spot, startRadius: 0, endRadius: 0.34 * s))
    }

    /// Struck relief standing proud of what's under it: its shadow, its face
    /// lit along the light, the walls facing the light caught by it and the
    /// far walls dark. A wall is the emblem minus itself shifted a little, so
    /// only the edges whose neighbour toward (or away from) the light is
    /// outside the shape remain. Under a light straight overhead the walls
    /// still show, evenly faint.
    static func relief(_ emblem: Path, box: CGRect, unit: CGFloat, metal: Metal, light: PinLight, context: GraphicsContext, outline: CGFloat? = nil) {
        let fall = light.shadow(height: Relief.Pin.emblem)
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: 0.006 * box.width))
            layer.fill(emblem.offsetBy(dx: fall.width * unit, dy: fall.height * unit), with: .color(.black.opacity(light.shadowOpacity)))
        }
        let (start, end) = along(light, box)
        context.fill(emblem, with: .linearGradient(Gradient(colors: metal.face), startPoint: start, endPoint: end))
        walls(emblem, box: box, lit: metal.lit, dark: metal.dark, recessed: false, light: light, context: context)
        if let outline {
            context.stroke(emblem, with: .color(Palette.engraving), lineWidth: outline)
        }
    }

    /// The walls of relief (`recessed` false) or of an impression (true, as
    /// the seal's binnacle is pressed): in a hollow the wall on the light's
    /// side is in shade and the far wall is lit, the reverse of relief.
    static func walls(_ shape: Path, box: CGRect, lit: Color, dark: Color, recessed: Bool, light: PinLight, context: GraphicsContext) {
        let t = light.toward
        let d = max(0.4, 0.012 * box.width)
        // Lit: what's left of the shape after the shape moved `toLit` is cut away.
        let toLit = recessed ? 1.4 * d : -d
        let toDark = recessed ? -1.6 * d : d
        var wall = context
        wall.opacity = 0.25 + 0.75 * light.contrast
        wall.drawLayer { layer in
            layer.fill(shape, with: .color(lit))
            layer.blendMode = .destinationOut
            layer.fill(shape.offsetBy(dx: t.dx * toLit, dy: t.dy * toLit), with: .color(.black))
        }
        wall.drawLayer { layer in
            layer.fill(shape, with: .color(dark))
            layer.blendMode = .destinationOut
            layer.fill(shape.offsetBy(dx: t.dx * toDark, dy: t.dy * toDark), with: .color(.black))
        }
    }

    /// A star pin's rays, each two flat facets either side of its ridge,
    /// tilted 28° off the face, each as bright as it faces the light.
    static func facets(centre c: CGPoint, radius: CGFloat, light: PinLight, context: GraphicsContext) {
        let points = CompassStarShape.points(centre: c, radius: radius)
        let tilt = 28 * Double.pi / 180
        for k in stride(from: 0, to: 16, by: 2) {
            let tip = points[k]
            for side in [-1, 1] {
                let neighbour = points[(k + side + 16) % 16]
                let rx = Double(tip.x - c.x), ry = Double(tip.y - c.y)
                let length = (rx * rx + ry * ry).squareRoot()
                var nx = -ry / length, ny = rx / length
                if Double(neighbour.x - c.x) * nx + Double(neighbour.y - c.y) * ny < 0 { nx = -nx; ny = -ny }
                // The facet's normal, device space (y up).
                let normal = Vector3(nx * sin(tilt), -ny * sin(tilt), cos(tilt))
                let lit = max(0, normal.x * light.light.x + normal.y * light.light.y + normal.z * light.light.z)
                let b = min(1, 0.18 + 0.95 * lit * (0.55 + 0.45 * light.keyIntensity))
                let colour = b > 0.55 ? blend(Gilt.polish, Gilt.shine, (b - 0.55) / 0.45) : blend(0x3D2B16, Gilt.polish, b / 0.55)
                var facet = Path()
                facet.move(to: c)
                facet.addLine(to: tip)
                facet.addLine(to: neighbour)
                facet.closeSubpath()
                context.fill(facet, with: .color(colour))
            }
        }
    }

    /// Red wax with its dome lit from the light's side, pressed flat in the
    /// middle, the binnacle sunk into the floor.
    static func seal(in rect: CGRect, light: PinLight, context: GraphicsContext) {
        let s = rect.width
        let t = light.toward, k = CGFloat(light.lean) * 0.3 * s / 2
        let highlight = CGPoint(x: rect.midX + t.dx * k, y: rect.midY + t.dy * k)
        context.fill(WaxSealShape().path(in: rect), with: .radialGradient(
            Gradient(stops: [
                .init(color: Color(hex: 0xA8352D), location: 0),
                .init(color: Palette.wax, location: 0.5),
                .init(color: Color(hex: 0x4A0E0C), location: 1),
            ]),
            center: highlight, startRadius: 0, endRadius: 0.55 * s))
        let r = 0.34 * s
        let floor = Path(ellipseIn: CGRect(x: rect.midX - r, y: rect.midY - r, width: 2 * r, height: 2 * r))
        context.fill(floor, with: .color(Color(hex: 0x741714)))
        recess(floor, unit: s, depth: 0.012, hairline: Color(.sRGB, red: 1, green: 170 / 255, blue: 150 / 255, opacity: 0.16), light: light, context: context)
        let side = 0.56 * s
        let box = CGRect(x: rect.midX - side / 2, y: rect.midY - side / 2, width: side, height: side)
        let matrix = Emblem.sealMatrix.path(in: box)
        context.fill(matrix, with: .color(Color(hex: 0x5A100E)))
        walls(matrix, box: box,
              lit: Color(.sRGB, red: 1, green: 170 / 255, blue: 150 / 255, opacity: 0.55),
              dark: Color(.sRGB, red: 10 / 255, green: 0, blue: 0, opacity: 0.75),
              recessed: true, light: light, context: context)
    }

    /// Caps struck round a circle, over the top (reading clockwise) or along
    /// the bottom (reading left to right, tops toward the centre).
    static func arc(_ text: String, radius: CGFloat, top: Bool, size: CGFloat, in rect: CGRect, light: PinLight, context: GraphicsContext) {
        let font = Font.system(size: size, weight: .semibold).width(.expanded)
        let tracking = 0.12 * size
        let letters = text.map { String($0) }
        let widths = letters.map { context.resolve(Text($0).font(font)).measure(in: CGSize(width: 200, height: 200)).width + tracking }
        let total = widths.reduce(0, +) - tracking
        let t = light.toward
        var along = -total / 2
        for (letter, width) in zip(letters, widths) {
            let middle = along + (width - tracking) / 2
            along += width
            let swing = Double(middle / radius)
            let angle = top ? swing : .pi - swing
            var c = context
            c.translateBy(x: rect.midX + radius * CGFloat(sin(angle)), y: rect.midY - radius * CGFloat(cos(angle)))
            c.rotate(by: .radians(top ? angle : angle - .pi))
            // Raised letters: dark away from the light, a lit edge toward it.
            c.draw(Text(letter).font(font).foregroundStyle(Palette.brassDeep.opacity(0.7)), at: CGPoint(x: -t.dx * 0.6, y: -t.dy * 0.6))
            c.draw(Text(letter).font(font).foregroundStyle(Metal.gilt.lit), at: CGPoint(x: t.dx * 0.35, y: t.dy * 0.35))
            c.draw(Text(letter).font(font).foregroundStyle(Gilt.body[1]), at: .zero)
        }
    }

    /// The two ends of a gradient across `rect` along the light: lit end first.
    private static func along(_ light: PinLight, _ rect: CGRect) -> (CGPoint, CGPoint) {
        let t = light.toward, h = rect.width / 2
        return (CGPoint(x: rect.midX + t.dx * h, y: rect.midY + t.dy * h),
                CGPoint(x: rect.midX - t.dx * h, y: rect.midY - t.dy * h))
    }
}

/// Part of the way from one sRGB colour to another.
func blend(_ a: UInt32, _ b: UInt32, _ t: Double) -> Color {
    func channel(_ c: UInt32, _ shift: UInt32) -> Double { Double((c >> shift) & 0xFF) / 255 }
    let t = min(1, max(0, t))
    func mix(_ shift: UInt32) -> Double { channel(a, shift) + (channel(b, shift) - channel(a, shift)) * t }
    return Color(.sRGB, red: mix(16), green: mix(8), blue: mix(0), opacity: 1)
}

#Preview("Pins") {
    ZStack {
        WoolBackground()
        ScrollView {
            VStack(spacing: 24) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 20) {
                    ForEach(BadgeID.allCases) { PinView(badge: $0, size: 70) }
                }
                HStack(spacing: 20) {
                    WaxSeal(size: 62)
                    EmptyPinPlace(badge: .oldHand, size: 70)
                    RankInsignia(tier: 4, size: 62)
                    RankInsignia(tier: 9, size: 62)
                }
                PinReverse(badge: .scapaFlow, size: 196, serial: 417)
                RibbonRack(badges: BadgeID.allCases, ribbonWidth: 40)
            }
            .padding()
        }
    }
}
