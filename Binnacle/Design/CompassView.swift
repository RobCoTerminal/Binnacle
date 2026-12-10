import SwiftUI
import BinnacleCore

/// The instrument. A spun-brass bezel that greens with use, a dark bowl, an
/// ivory card that floats to north, and a brass pointer set on the card at the
/// pub's bearing. Walk so the pointer sits under the red lubber line.
struct CompassView: View {
    /// Rotation of the card in degrees: minus your heading, unwrapped.
    var cardAngle: Double
    /// The pub's true bearing on the card, unwrapped. `nil` hides the pointer.
    var pointerAngle: Double?
    var isOnCourse: Bool = false
    /// 0 is new brass, 1 is a compass that has seen a lot of harbours.
    var patina: Double
    var serial: Int

    /// The card floats in liquid: heavy, a touch of overshoot, then settles.
    static let cardSpring = Animation.interpolatingSpring(mass: 1.3, stiffness: 16, damping: 5.4)
    static let pointerSpring = Animation.interpolatingSpring(mass: 1, stiffness: 26, damping: 6.6)

    var body: some View {
        GeometryReader { proxy in
            let d = min(proxy.size.width, proxy.size.height)
            let r = d / 2
            ZStack {
                Circle()
                    .fill(Color.black.opacity(0.6))
                    .frame(width: d * 0.96, height: d * 0.96)
                    .blur(radius: r * 0.07)
                    .offset(y: r * 0.06)

                CompassBezel(patina: patina, serial: serial)
                    .frame(width: d, height: d)

                CompassBowl()
                    .frame(width: d * 0.86, height: d * 0.86)

                // The card is round, so its shadow can stay put while the card turns:
                // the light doesn't swing, and nothing is re-rendered per frame.
                Circle()
                    .fill(Color.black.opacity(0.4))
                    .frame(width: d * 0.80, height: d * 0.80)
                    .blur(radius: r * 0.025)
                    .offset(y: r * 0.012)

                CompassCard()
                    .frame(width: d * 0.80, height: d * 0.80)
                    .rotationEffect(.degrees(cardAngle))
                    .animation(Self.cardSpring, value: cardAngle)

                if let pointerAngle {
                    // Mounted on the card, so it turns with the card; the shadow
                    // stays in screen space so the light doesn't swing round.
                    PubPointer()
                        .frame(width: d * 0.80, height: d * 0.80)
                        .rotationEffect(.degrees(pointerAngle))
                        .animation(Self.pointerSpring, value: pointerAngle)
                        .rotationEffect(.degrees(cardAngle))
                        .animation(Self.cardSpring, value: cardAngle)
                        .shadow(color: .black.opacity(0.45), radius: r * 0.018, x: 0, y: r * 0.024)
                        .transition(.opacity)
                }

                CenterCap()
                    .frame(width: d * 0.13, height: d * 0.13)

                LubberMark(isOnCourse: isOnCourse)
                    .frame(width: d, height: d)

                CompassGlass()
                    .frame(width: d * 0.86, height: d * 0.86)
            }
            .frame(width: d, height: d)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .animation(.easeInOut(duration: 0.4), value: pointerAngle == nil)
    }
}

// MARK: - Bezel

struct CompassBezel: View {
    var patina: Double
    var serial: Int

    var body: some View {
        GeometryReader { proxy in
            let r = min(proxy.size.width, proxy.size.height) / 2
            ZStack {
                Circle().fill(Brass.spun)
                Circle().fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.24), .clear, Color.black.opacity(0.38)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                LatheRings()
                BezelEngraving(radius: r * 0.93, fontSize: max(5, r * 0.05), serial: serial)
                PatinaLayer(level: patina, seed: UInt64(max(0, serial)))
                Circle().strokeBorder(Brass.edgeLit, lineWidth: max(1, r * 0.012))
                Circle()
                    .stroke(Brass.edgeShaded, lineWidth: max(1, r * 0.014))
                    .frame(width: r * 1.72 + r * 0.014, height: r * 1.72 + r * 0.014)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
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

    var body: some View {
        ZStack {
            ArcText(text: "BINNACLE  ·  No. " + String(format: "%04d", serial), radius: radius, fontSize: fontSize, placement: .top)
            ArcText(text: "TRUE BEARING TO THE NEAREST PINT", radius: radius, fontSize: fontSize, placement: .bottom)
        }
        .accessibilityHidden(true)
    }
}

/// Letters set one by one around a circle, reading left to right on top and bottom.
struct ArcText: View {
    enum Placement { case top, bottom }

    var text: String
    var radius: CGFloat
    var fontSize: CGFloat
    var placement: Placement

    var body: some View {
        let glyphs = Array(text)
        let step = Double(fontSize * 0.86 / max(radius, 1)) * 180 / .pi
        let span = step * Double(max(glyphs.count - 1, 0))
        ZStack {
            ForEach(glyphs.indices, id: \.self) { i in
                let along = -span / 2 + step * Double(i)
                let theta = placement == .top ? along : 180 - along
                let turn = placement == .top ? theta : theta - 180
                Text(String(glyphs[i]))
                    .font(.system(size: fontSize, weight: .semibold, design: .serif))
                    .foregroundStyle(Palette.brassDeep.opacity(0.82))
                    .shadow(color: Palette.brassLight.opacity(0.7), radius: 0, x: 0, y: 0.6)
                    .rotationEffect(.degrees(turn))
                    .offset(
                        x: radius * CGFloat(sin(theta * .pi / 180)),
                        y: -radius * CGFloat(cos(theta * .pi / 180))
                    )
            }
        }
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
                    Text("\(degree)").font(.system(size: r * 0.068, weight: .medium, design: .serif)).foregroundStyle(Palette.ink),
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
                        .font(.system(size: r * 0.13, weight: .bold, design: .serif))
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

/// A slender brass pointer with a navy inlay and an open eye at the tail.
struct PubPointer: View {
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

            context.fill(eye, with: .linearGradient(Gradient(colors: [Palette.brassLight, Palette.brassDark]), startPoint: p(-0.075, 0.135), endPoint: p(0.075, 0.285)), style: FillStyle(eoFill: true))
            context.stroke(eye, with: edge, lineWidth: hairline)
            context.fill(left, with: .linearGradient(Gradient(colors: [Palette.brassLight, Palette.brass]), startPoint: p(-0.07, 0), endPoint: p(0, 0)))
            context.fill(right, with: .linearGradient(Gradient(colors: [Palette.brass, Palette.brassDark]), startPoint: p(0, 0), endPoint: p(0.07, 0)))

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

struct CenterCap: View {
    var body: some View {
        Circle()
            .fill(EllipticalGradient(colors: [Palette.brassLight, Palette.brass, Palette.brassDark], center: UnitPoint(x: 0.35, y: 0.3), startRadiusFraction: 0, endRadiusFraction: 0.75))
            .overlay(Circle().strokeBorder(Palette.brassDeep.opacity(0.7), lineWidth: 0.8))
            .overlay(
                Circle()
                    .fill(Color.white.opacity(0.55))
                    .frame(width: 4, height: 4)
                    .blur(radius: 1)
                    .offset(x: -3, y: -3)
            )
            .shadow(color: .black.opacity(0.5), radius: 3, y: 2)
    }
}

/// The fixed mark that shows which way you're facing. Turns from red to lit
/// brass when the pointer sits under it.
struct LubberMark: View {
    var isOnCourse: Bool

    var body: some View {
        GeometryReader { proxy in
            let r = min(proxy.size.width, proxy.size.height) / 2
            ZStack {
                Capsule()
                    .fill(isOnCourse ? Palette.brassLight : Palette.signal)
                    .frame(width: max(2, r * 0.02), height: r * 0.16)
                    .shadow(color: isOnCourse ? Palette.brassLight.opacity(0.95) : .clear, radius: 7)
                    .offset(y: -r * 0.79)
                DownTriangle()
                    .fill(Brass.rim)
                    .overlay(DownTriangle().stroke(Palette.brassDeep.opacity(0.7), lineWidth: 0.6))
                    .frame(width: r * 0.075, height: r * 0.055)
                    .offset(y: -r * 0.915)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .animation(.easeInOut(duration: 0.25), value: isOnCourse)
        }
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
        CompassView(cardAngle: -20, pointerAngle: 28, isOnCourse: false, patina: 0.45, serial: 417)
            .padding(28)
    }
}
