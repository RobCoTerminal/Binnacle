import SwiftUI
import BinnacleCore

// MARK: - Shapes

struct AnchorShape: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 100
        let ox = rect.midX - 50 * s, oy = rect.midY - 50 * s
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }
        func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect { CGRect(x: ox + x * s, y: oy + y * s, width: w * s, height: h * s) }

        let ring = Path(ellipseIn: box(42, 4, 16, 16)).strokedPath(StrokeStyle(lineWidth: 5 * s))
        let shank = Path(roundedRect: box(46.5, 19, 7, 68), cornerRadius: 2 * s)
        let stock = Path(roundedRect: box(27, 27, 46, 6.5), cornerRadius: 3.25 * s)

        var arc = Path()
        arc.addArc(center: pt(50, 56), radius: 32 * s, startAngle: .degrees(18), endAngle: .degrees(162), clockwise: false)
        let arms = arc.strokedPath(StrokeStyle(lineWidth: 6.5 * s, lineCap: .butt))

        var flukes = Path()
        flukes.move(to: pt(88, 55)); flukes.addLine(to: pt(75, 63)); flukes.addLine(to: pt(86, 75)); flukes.closeSubpath()
        flukes.move(to: pt(12, 55)); flukes.addLine(to: pt(25, 63)); flukes.addLine(to: pt(14, 75)); flukes.closeSubpath()

        return ring.union(shank).union(stock).union(arms).union(flukes)
    }
}

struct ShieldShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height, x = rect.minX, y = rect.minY
        func pt(_ u: CGFloat, _ v: CGFloat) -> CGPoint { CGPoint(x: x + w * u, y: y + h * v) }
        var p = Path()
        p.move(to: pt(0.10, 0.07))
        p.addQuadCurve(to: pt(0.50, 0.03), control: pt(0.32, 0.11))
        p.addQuadCurve(to: pt(0.90, 0.07), control: pt(0.68, 0.11))
        p.addLine(to: pt(0.90, 0.50))
        p.addQuadCurve(to: pt(0.50, 0.97), control: pt(0.88, 0.83))
        p.addQuadCurve(to: pt(0.10, 0.50), control: pt(0.12, 0.83))
        p.closeSubpath()
        return p
    }
}

struct LozengeShape: Shape {
    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height) / sqrt(2)
        let square = CGRect(x: rect.midX - side / 2, y: rect.midY - side / 2, width: side, height: side)
        let rotate = CGAffineTransform(translationX: rect.midX, y: rect.midY)
            .rotated(by: .pi / 4)
            .translatedBy(x: -rect.midX, y: -rect.midY)
        return Path(roundedRect: square, cornerRadius: side * 0.2).applying(rotate)
    }
}

struct CompassStarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        var p = Path()
        for k in 0..<16 {
            let angle = Double(k) * .pi / 8 - .pi / 2
            // A chunky medal starburst, with room in the middle for the emblem.
            let rho: CGFloat = k % 2 == 1 ? 0.62 : (k % 4 == 0 ? 1.0 : 0.84)
            let point = CGPoint(x: c.x + CGFloat(cos(angle)) * r * rho, y: c.y + CGFloat(sin(angle)) * r * rho)
            if k == 0 { p.move(to: point) } else { p.addLine(to: point) }
        }
        p.closeSubpath()
        return p
    }
}

struct WaxSealShape: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        var p = Path()
        let steps = 144
        for i in 0...steps {
            let t = Double(i) / Double(steps) * 2 * .pi
            let wobble = 0.93 + 0.035 * sin(t * 9) + 0.02 * sin(t * 17 + 1.3) + 0.012 * sin(t * 31 + 0.4)
            let point = CGPoint(x: c.x + CGFloat(cos(t) * wobble) * r, y: c.y + CGFloat(sin(t) * wobble) * r)
            if i == 0 { p.move(to: point) } else { p.addLine(to: point) }
        }
        p.closeSubpath()
        return p
    }
}

// MARK: - Pins

/// How each pin is struck: its form, enamel, emblem and ribbon.
struct PinStyle {
    enum Form { case roundel, shield, lozenge, star }

    let form: Form
    let enamel: Color
    let glyph: String
    let ribbon: [Color]
    var lightEnamel = false

    var shape: AnyShape {
        switch form {
        case .roundel: AnyShape(Circle())
        case .shield: AnyShape(ShieldShape())
        case .lozenge: AnyShape(LozengeShape())
        case .star: AnyShape(CompassStarShape())
        }
    }
}

extension BadgeID {
    var pin: PinStyle {
        let navy = Palette.navy, ivory = Palette.ivory, brass = Palette.brass
        switch self {
        case .firstWatch:
            return PinStyle(form: .roundel, enamel: Palette.navyLift, glyph: "moon.stars.fill", ribbon: [navy, ivory, navy])
        case .chartedWaters:
            return PinStyle(form: .shield, enamel: Palette.bottleGreen, glyph: "map.fill", ribbon: [Palette.bottleGreen, ivory, Palette.bottleGreen, ivory, Palette.bottleGreen])
        case .admiraltyChart:
            return PinStyle(form: .shield, enamel: navy, glyph: "globe", ribbon: [navy, brass, navy, brass, navy])
        case .shoreLeave:
            return PinStyle(form: .roundel, enamel: Palette.oxblood, glyph: "sailboat.fill", ribbon: [Palette.oxblood, ivory, Palette.oxblood])
        case .longHaul:
            return PinStyle(form: .lozenge, enamel: Palette.slate, glyph: "figure.walk", ribbon: [Palette.slate, Palette.oxblood, Palette.slate])
        case .boxingTheCompass:
            return PinStyle(form: .star, enamel: ivory, glyph: "location.north.fill", ribbon: [Palette.ink, ivory, Palette.signal, ivory, Palette.ink], lightEnamel: true)
        case .allWeathers:
            return PinStyle(form: .roundel, enamel: Palette.seaGrey, glyph: "cloud.sun.rain.fill", ribbon: [Palette.ice, Palette.bottleGreen, brass, Palette.oxblood])
        case .crossingTheLine:
            return PinStyle(form: .roundel, enamel: Palette.bottleGreen, glyph: "globe.europe.africa.fill", ribbon: [Palette.saltire, brass, Palette.bottleGreen])
        case .northernWaters:
            return PinStyle(form: .shield, enamel: Palette.saltire, glyph: "water.waves", ribbon: [Palette.saltire, ivory, Palette.saltire])
        case .scapaFlow:
            return PinStyle(form: .lozenge, enamel: Palette.saltire, glyph: "ferry.fill", ribbon: [navy, Palette.saltire, ivory, Palette.saltire, navy])
        case .sixtyNorth:
            return PinStyle(form: .star, enamel: navy, glyph: "mountain.2.fill", ribbon: [navy, Palette.ice, navy])
        case .blueNose:
            return PinStyle(form: .roundel, enamel: Palette.ice, glyph: "snowflake", ribbon: [Palette.ice, Palette.saltire, Palette.ice], lightEnamel: true)
        }
    }
}

/// An enamel pin with a brass body.
struct PinView: View {
    let badge: BadgeID
    var size: CGFloat = 80

    var body: some View {
        let style = badge.pin
        let shape = style.shape
        let glyphScale: CGFloat = style.form == .star ? 0.26 : 0.3
        ZStack {
            shape.fill(Brass.rim)
            shape
                .fill(LinearGradient(colors: [style.enamel, style.enamel.opacity(0.82)], startPoint: .top, endPoint: .bottom))
                .padding(size * 0.08)
            shape
                .stroke(Palette.brassLight.opacity(0.55), lineWidth: max(0.6, size * 0.009))
                .padding(size * 0.125)
            Image(systemName: style.glyph)
                .font(.system(size: size * glyphScale, weight: .semibold))
                .foregroundStyle(style.lightEnamel ? AnyShapeStyle(Palette.navy) : AnyShapeStyle(Brass.glyph))
                .shadow(color: .black.opacity(0.3), radius: 0.5, y: 0.8)
                .offset(y: style.form == .shield ? -size * 0.04 : 0)
            shape
                .fill(LinearGradient(colors: [Color.white.opacity(0.3), Color.white.opacity(0)], startPoint: .top, endPoint: .center))
                .padding(size * 0.08)
                .blendMode(.screen)
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.5), radius: size * 0.05, y: size * 0.04)
        .accessibilityHidden(true)
    }
}

/// Red wax, pressed with an anchor. Sealed orders are opened when they're earned.
struct WaxSeal: View {
    var size: CGFloat = 64

    var body: some View {
        ZStack {
            WaxSealShape()
                .fill(EllipticalGradient(colors: [Color(hex: 0xA3302A), Palette.wax, Color(hex: 0x4A0E0C)], center: UnitPoint(x: 0.38, y: 0.32), startRadiusFraction: 0, endRadiusFraction: 0.75))
            Circle()
                .strokeBorder(Color.black.opacity(0.25), lineWidth: size * 0.025)
                .padding(size * 0.16)
            Circle()
                .strokeBorder(Color.white.opacity(0.12), lineWidth: size * 0.012)
                .padding(size * 0.175)
                .offset(x: -0.6, y: -0.6)
            AnchorShape()
                .fill(Color.black.opacity(0.3))
                .frame(width: size * 0.42, height: size * 0.42)
                .offset(x: 0.7, y: 0.9)
            AnchorShape()
                .fill(Color(hex: 0x9A2A24))
                .frame(width: size * 0.42, height: size * 0.42)
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.45), radius: size * 0.05, y: size * 0.04)
        .accessibilityHidden(true)
    }
}

// MARK: - Ribbons and rank

struct RibbonView: View {
    let colors: [Color]
    var width: CGFloat = 36
    var height: CGFloat = 11

    var body: some View {
        HStack(spacing: 0) {
            ForEach(colors.indices, id: \.self) { colors[$0] }
        }
        .frame(width: width, height: height)
        .overlay(LinearGradient(colors: [Color.white.opacity(0.2), .clear, Color.black.opacity(0.25)], startPoint: .top, endPoint: .bottom))
        .overlay(Rectangle().strokeBorder(Palette.brassDark.opacity(0.85), lineWidth: 0.6))
    }
}

/// Ribbons racked in rows of four, the way they're worn above a pocket.
struct RibbonRack: View {
    let badges: [BadgeID]
    var perRow = 4
    var ribbonWidth: CGFloat = 36

    var body: some View {
        let rows = stride(from: 0, to: badges.count, by: perRow).map { Array(badges[$0..<min($0 + perRow, badges.count)]) }
        VStack(spacing: 3) {
            ForEach(rows.indices, id: \.self) { i in
                HStack(spacing: 3) {
                    ForEach(rows[i], id: \.self) { RibbonView(colors: $0.pin.ribbon, width: ribbonWidth, height: ribbonWidth * 0.3) }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(badges.count) ribbons")
    }
}

struct RankInsignia: View {
    let tier: Int
    var size: CGFloat = 56

    var body: some View {
        ZStack {
            Circle().fill(Brass.rim)
            Circle().fill(Palette.navy).padding(size * 0.075)
            Circle().strokeBorder(Palette.brassLight.opacity(0.45), lineWidth: max(0.5, size * 0.012)).padding(size * 0.12)
            AnchorShape()
                .fill(Brass.glyph)
                .padding(size * 0.22)
        }
        .frame(width: size, height: size)
        .opacity(tier == 0 ? 0.55 : 1)
        .shadow(color: .black.opacity(0.45), radius: size * 0.05, y: size * 0.04)
        .accessibilityHidden(true)
    }
}

/// Progress to the next rank, drawn as a brass rule filling along a groove.
struct RankGauge: View {
    var fraction: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.navyDeep)
                    .overlay(Capsule().strokeBorder(Palette.brass.opacity(0.3), lineWidth: 0.6))
                Capsule().fill(Brass.plate)
                    .frame(width: max(proxy.size.height, proxy.size.width * fraction))
                    .opacity(fraction > 0 ? 1 : 0)
            }
        }
        .frame(height: 6)
        .accessibilityElement()
        .accessibilityValue("\(Int(fraction * 100)) percent")
    }
}

#Preview("Pins") {
    ZStack {
        WoolBackground()
        VStack(spacing: 24) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 20) {
                ForEach(BadgeID.allCases) { PinView(badge: $0, size: 64) }
            }
            HStack(spacing: 20) {
                WaxSeal(size: 64)
                RankInsignia(tier: 4)
            }
            RibbonRack(badges: BadgeID.allCases)
        }
        .padding()
    }
}
