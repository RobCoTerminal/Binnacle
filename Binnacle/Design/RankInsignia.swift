import SwiftUI
import BinnacleCore

/// The rank's mark: the anchor struck on a navy roundel, with a readout of
/// the ladder round its edge. A stud for each promotion, eleven in all,
/// clockwise from the top: raised gilt domes for those earned, small dark
/// recesses for those to come. From Lieutenant up the plain gilt rim becomes
/// a laid rope. No crown, no crossed anchors, no chevrons, lace or stars, so
/// it copies no real rate or rank badge. Studs are drawn from 44 pt up; the
/// header's 38 pt pill shows the anchor and the rim.
struct RankInsignia: View, Equatable {
    let tier: Int
    var size: CGFloat = 56
    var light: PinLight = .studio

    @Environment(\.colorSchemeContrast) private var contrast

    nonisolated static func == (a: RankInsignia, b: RankInsignia) -> Bool {
        a.tier == b.tier && a.size == b.size && a.light == b.light
    }

    var body: some View {
        let increased = contrast == .increased
        ZStack {
            DropShadow(shape: AnyShape(Circle()), size: size, height: Relief.Pin.pin, light: light)
            Canvas { context, canvas in
                Self.strike(tier: tier, in: CGRect(origin: .zero, size: canvas), light: light, context: context, increaseContrast: increased)
            }
            .colorMultiply(light.tint)
        }
        .frame(width: size, height: size)
        .opacity(tier == 0 ? 0.55 : 1)
        .accessibilityHidden(true)
    }

    static func strike(tier: Int, in rect: CGRect, light: PinLight, context: GraphicsContext, increaseContrast: Bool) {
        let s = rect.width
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let t = light.toward
        let outline = Path(ellipseIn: rect)
        Strike.gilt(outline, in: rect, light: light, context: context)
        Strike.bevel(outline, in: rect, width: 0.025 * s, light: light, context: context)

        let officer = tier >= 7
        if officer {
            // A laid rope: forty short diagonal strands round the ring, each
            // with a line of light on the side toward the light.
            var strands = Path(), lights = Path()
            let nudge = 0.01 * s
            for i in 0..<40 {
                let a = Double(i) / 40 * 2 * .pi
                let inner = CGPoint(x: c.x + CGFloat(cos(a)) * 0.405 * s, y: c.y + CGFloat(sin(a)) * 0.405 * s)
                let outer = CGPoint(x: c.x + CGFloat(cos(a + 0.12)) * 0.49 * s, y: c.y + CGFloat(sin(a + 0.12)) * 0.49 * s)
                strands.move(to: inner)
                strands.addLine(to: outer)
                lights.move(to: CGPoint(x: inner.x + t.dx * nudge, y: inner.y + t.dy * nudge))
                lights.addLine(to: CGPoint(x: outer.x + t.dx * nudge, y: outer.y + t.dy * nudge))
            }
            var rope = context
            rope.clip(to: outline)
            rope.stroke(strands, with: .color(Palette.brassDeep.opacity(0.75)), lineWidth: max(0.5, 0.012 * s))
            rope.stroke(lights, with: .color(Palette.brassLight.opacity(0.55)), lineWidth: max(0.4, 0.007 * s))
        }

        let r = (officer ? 0.385 : 0.40) * s
        let fieldRect = CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)
        let field = Path(ellipseIn: fieldRect)
        context.fill(field, with: .color(Palette.navy))
        Strike.recess(field, unit: s, depth: Relief.Pin.cell, hairline: Palette.brassLight.opacity(0.3), light: light, context: context)
        if s >= 40 { Strike.gloss(field, in: fieldRect, light: light, context: context) }
        if increaseContrast {
            context.stroke(field, with: .color(Palette.brassDeep), lineWidth: max(0.6, 0.01 * s))
        }

        let side = 0.52 * s
        let box = CGRect(x: c.x - side / 2, y: c.y + 0.005 * s - side / 2, width: side, height: side)
        Strike.relief(Emblem.anchor.path(in: box), box: box, unit: s, metal: .gilt, light: light, context: context,
                      outline: increaseContrast ? 0.012 * s : nil)

        guard s >= 44 else { return }
        let ring = (officer ? 0.345 : 0.355) * s
        let d = 0.018 * s
        for i in 0..<11 {
            let a = -Double.pi / 2 + (Double(i) + 0.5) / 11 * 2 * .pi
            let p = CGPoint(x: c.x + CGFloat(cos(a)) * ring, y: c.y + CGFloat(sin(a)) * ring)
            if i < tier {
                // A raised gilt dome, its highlight toward the light.
                let dome = Path(ellipseIn: CGRect(x: p.x - d, y: p.y - d, width: 2 * d, height: 2 * d))
                let spot = CGPoint(x: p.x + t.dx * d * 0.4, y: p.y + t.dy * d * 0.4)
                context.fill(dome, with: .radialGradient(
                    Gradient(stops: [
                        .init(color: Color(hex: 0xFBF0CC), location: 0),
                        .init(color: Palette.brass, location: 0.6),
                        .init(color: Palette.brassDark, location: 1),
                    ]),
                    center: spot, startRadius: 0, endRadius: d))
            } else {
                let socket = 0.6 * d
                context.fill(Path(ellipseIn: CGRect(x: p.x - socket, y: p.y - socket, width: 2 * socket, height: 2 * socket)),
                             with: .color(Palette.brassDeep.opacity(0.9)))
            }
        }
    }
}

/// The rank's mark in the room's light.
struct LitRankInsignia: View {
    let tier: Int
    var size: CGFloat

    var body: some View {
        RoomLit { RankInsignia(tier: tier, size: size, light: $0).equatable() }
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
