import SwiftUI
import BinnacleCore

/// The rank's mark: the anchor struck on a navy roundel, with a readout of
/// the ladder round its edge. A stud for each promotion, eleven in all,
/// clockwise from the top: raised gilt domes for those earned, small dark
/// recesses for those to come. From Lieutenant up the gilt rim carries the
/// compass card's own degree marks, cut into it. A gold rope round a navy
/// roundel with an anchor would be a Royal Navy ship's badge without its
/// crown, so there's no rope, and no crown, crossed anchors, chevrons, lace or
/// stars either: it copies no real badge, rate or rank. Studs are drawn from
/// `studsFrom` up: 44 pt in the app, so the header's 38 pt pill shows the
/// anchor and the rim alone; a card passes `CardMetrics.studsFrom` (40), so
/// the post's paper, whose insignia is about 43.6 pt, keeps them.
struct RankInsignia: View, Equatable {
    let tier: Int
    var size: CGFloat = 56
    var light: PinLight = .studio
    /// Over the wool or the paper, as a fraction of its width; a card passes its own lift.
    var height: Double = Relief.Pin.pin
    /// The least size that shows the studs. 44 pt is Claude's default for the
    /// app, the owner's to change.
    var studsFrom: CGFloat = 44

    @Environment(\.colorSchemeContrast) private var contrast

    nonisolated static func == (a: RankInsignia, b: RankInsignia) -> Bool {
        a.tier == b.tier && a.size == b.size && a.light == b.light && a.height == b.height && a.studsFrom == b.studsFrom
    }

    var body: some View {
        let increased = contrast == .increased
        Group {
            if let art = KeepsakeArt.entry(.insignia(officer: tier >= 7)) {
                // The generated base, and the studs, a readout that changes, struck over it in its
                // gilt, their highlights in the light the base is lit by.
                ZStack {
                    ArtPiece(entry: art, size: size, light: light, height: height)
                    if size >= studsFrom {
                        Canvas { context, canvas in
                            Self.studs(tier: tier, in: CGRect(origin: .zero, size: canvas), light: light.inPaintedFrame,
                                       stops: Self.generatedGilt, context: context)
                        }
                        .colorMultiply(light.tintRatio)
                        .allowsHitTesting(false)
                    }
                }
            } else {
                ZStack {
                    DropShadow(shape: AnyShape(Circle()), size: size, height: height, light: light)
                    Canvas { context, canvas in
                        Self.strike(tier: tier, in: CGRect(origin: .zero, size: canvas), light: light, context: context,
                                    increaseContrast: increased, studsFrom: studsFrom)
                    }
                    .colorMultiply(light.tint)
                }
            }
        }
        .frame(width: size, height: size)
        // One layer, so tier 0's lower opacity doesn't let the shadow show through the base.
        .compositingGroup()
        .opacity(tier == 0 ? 0.55 : 1)
        .accessibilityHidden(true)
    }

    /// A stud's dome, centre to rim: the code-drawn gilt, and the generated set's gilt (its painted
    /// highlight, its body and its shade, measured on the insignia bases: L* 86 / 56 / 30).
    static let codeGilt = [Color(hex: 0xFBF0CC), Palette.brass, Palette.brassDark]
    static let generatedGilt = [Color(hex: 0xE0D8B0), Color(hex: 0xA08158), Color(hex: 0x55442D)]

    static func strike(tier: Int, in rect: CGRect, light: PinLight, context: GraphicsContext, increaseContrast: Bool,
                       studsFrom: CGFloat = 44) {
        let s = rect.width
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let t = light.toward
        let outline = Path(ellipseIn: rect)
        Strike.gilt(outline, in: rect, light: light, context: context)
        Strike.bevel(outline, in: rect, width: 0.025 * s, light: light, context: context)

        let officer = tier >= 7
        if officer {
            // The compass card's degree marks cut into the gilt rim, as
            // `CompassCard` hangs them from its outer ring: a rule, and a mark
            // every 5° hanging from it, longer every 10°, longest every 30°.
            // Each cut is dark, and its far wall catches the light.
            let rule = 0.468 * s
            var fine = Path(), medium = Path(), heavy = Path()
            for degree in stride(from: 0, to: 360, by: 5) {
                let a = Double(degree) * .pi / 180
                let length: CGFloat = degree % 30 == 0 ? 0.065 : (degree % 10 == 0 ? 0.045 : 0.03)
                let sn = CGFloat(sin(a)), cs = CGFloat(-cos(a))
                var mark = Path()
                mark.move(to: CGPoint(x: c.x + sn * rule, y: c.y + cs * rule))
                mark.addLine(to: CGPoint(x: c.x + sn * (rule - length * s), y: c.y + cs * (rule - length * s)))
                if degree % 30 == 0 { heavy.addPath(mark) } else if degree % 10 == 0 { medium.addPath(mark) } else { fine.addPath(mark) }
            }
            let ring = Path(ellipseIn: CGRect(x: c.x - rule, y: c.y - rule, width: 2 * rule, height: 2 * rule))
            let nudge = 0.006 * s
            var cuts = context
            cuts.clip(to: outline)
            let marks: [(Path, CGFloat)] = [(ring, max(0.4, 0.008 * s)), (fine, max(0.35, 0.007 * s)),
                                            (medium, max(0.35, 0.01 * s)), (heavy, max(0.35, 0.014 * s))]
            for (path, width) in marks {
                cuts.stroke(path, with: .color(Palette.brassDeep.opacity(0.8)), lineWidth: width)
                cuts.stroke(path.offsetBy(dx: -t.dx * nudge, dy: -t.dy * nudge), with: .color(Palette.brassLight.opacity(0.6)), lineWidth: 0.6 * width)
            }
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

        guard s >= studsFrom else { return }
        studs(tier: tier, in: rect, light: light, stops: codeGilt, context: context)
    }

    /// The eleven studs, clockwise from the top: raised domes for the ranks reached, small dark
    /// recesses for those to come.
    static func studs(tier: Int, in rect: CGRect, light: PinLight, stops: [Color], context: GraphicsContext) {
        let s = rect.width
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let t = light.toward
        let ring = (tier >= 7 ? 0.345 : 0.355) * s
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
                        .init(color: stops[0], location: 0),
                        .init(color: stops[1], location: 0.6),
                        .init(color: stops[2], location: 1),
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
