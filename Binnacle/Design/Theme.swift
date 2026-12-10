import SwiftUI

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
    static let verdigris = Color(hex: 0x529581)
    static let verdigrisLight = Color(hex: 0x80B7A3)
    static let signal = Color(hex: 0xB23B2E)
    static let wax = Color(hex: 0x811C19)

    // Enamels for the pins
    static let oxblood = Color(hex: 0x5E1A1A)
    static let bottleGreen = Color(hex: 0x1E4636)
    static let saltire = Color(hex: 0x1D4F91)
    static let slate = Color(hex: 0x4A5560)
    static let ice = Color(hex: 0xCFE2EC)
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

/// Text cut into brass: dark in the groove, a hairline of light on the lower lip.
struct Engraved: ViewModifier {
    func body(content: Content) -> some View {
        content
            .foregroundStyle(Palette.brassDeep)
            .shadow(color: Color.white.opacity(0.38), radius: 0, x: 0, y: 0.8)
    }
}

extension View {
    func capsLabel(_ style: Font.TextStyle = .caption2) -> some View { modifier(CapsLabel(style: style)) }
    func engraved() -> some View { modifier(Engraved()) }
}

// MARK: - Surfaces

/// Navy wool: a deep vignette with the faintest twill.
struct WoolBackground: View {
    var fillsScreen = true

    var body: some View {
        ZStack {
            RadialGradient(
                colors: [Palette.navyLift, Palette.navy, Palette.navyDeep],
                center: UnitPoint(x: 0.5, y: 0.36),
                startRadius: 10,
                endRadius: 720
            )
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
        .allowsHitTesting(false)
        .ignoresSafeArea(edges: fillsScreen ? .all : [])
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

struct ScrewHead: View {
    var slotAngle: Double
    var size: CGFloat = 9

    var body: some View {
        Circle()
            .fill(EllipticalGradient(colors: [Palette.brassLight, Palette.brass, Palette.brassDark], center: UnitPoint(x: 0.35, y: 0.3), startRadiusFraction: 0, endRadiusFraction: 0.7))
            .overlay(Circle().strokeBorder(Palette.brassDeep.opacity(0.6), lineWidth: 0.6))
            .overlay(
                Capsule()
                    .fill(Palette.brassDeep.opacity(0.75))
                    .frame(width: size * 0.78, height: max(1, size * 0.13))
                    .rotationEffect(.degrees(slotAngle))
            )
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(0.35), radius: 0.5, y: 0.5)
    }
}

/// A screwed-on brass nameplate.
struct BrassPlate: View {
    var cornerRadius: CGFloat = 18

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        shape
            .fill(Brass.plate)
            .overlay(BrushedLines().clipShape(shape))
            .overlay(shape.inset(by: 7).stroke(Palette.brassDark.opacity(0.55), lineWidth: 0.8))
            .overlay(shape.inset(by: 7.8).stroke(Palette.brassLight.opacity(0.45), lineWidth: 0.5))
            .overlay(shape.strokeBorder(Brass.edgeLit, lineWidth: 1.2))
            .overlay(alignment: .topLeading) { ScrewHead(slotAngle: 35).padding(12) }
            .overlay(alignment: .topTrailing) { ScrewHead(slotAngle: -20).padding(12) }
            .overlay(alignment: .bottomLeading) { ScrewHead(slotAngle: 80).padding(12) }
            .overlay(alignment: .bottomTrailing) { ScrewHead(slotAngle: 10).padding(12) }
            .shadow(color: .black.opacity(0.5), radius: 16, y: 9)
    }
}

// MARK: - Buttons

struct BrassButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        BrassButtonBody(configuration: configuration)
    }

    private struct BrassButtonBody: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.system(.headline, design: .serif, weight: .semibold))
                .engraved()
                .padding(.horizontal, 24)
                .padding(.vertical, 15)
                .frame(maxWidth: .infinity)
                .background(
                    Capsule()
                        .fill(Brass.plate)
                        .overlay(BrushedLines().clipShape(Capsule()))
                        .overlay(Capsule().inset(by: 4).stroke(Palette.brassDark.opacity(0.5), lineWidth: 0.7))
                        .overlay(Capsule().strokeBorder(Brass.edgeLit, lineWidth: 1.2))
                )
                .brightness(configuration.isPressed ? -0.08 : 0)
                .scaleEffect(configuration.isPressed ? 0.985 : 1)
                .saturation(isEnabled ? 1 : 0.15)
                .opacity(isEnabled ? 1 : 0.45)
                .shadow(color: .black.opacity(0.45), radius: 10, y: 6)
                .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
        }
    }
}

/// A quieter button: brass hairline on navy.
struct GhostButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .serif, weight: .regular))
            .foregroundStyle(Palette.brassLight)
            .padding(.horizontal, 20)
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity)
            .background(Capsule().strokeBorder(Palette.brass.opacity(0.6), lineWidth: 0.9))
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

struct SectionTitle: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        HStack(spacing: 12) {
            Text(text).capsLabel(.caption).foregroundStyle(Palette.brass)
            Rectangle().fill(Palette.brass.opacity(0.25)).frame(height: 0.7)
        }
    }
}
