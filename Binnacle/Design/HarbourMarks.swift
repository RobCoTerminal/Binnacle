import SwiftUI
import BinnacleCore

// The harbour's marks: the ship's lantern (the header button, unlit or lit),
// the riding light, heading in, the crew's rings, the compass rose and
// Moving on's flag P. Drawn on a 24-unit grid, as the mock-ups were
// (`scratchpad/harbour/mocks/html/`), and given as filled outlines like the
// board's marks (`SwitchGlyph`), so they take any style: brass on the wool,
// `engraved()` on the plate. The anchor is the app's own `AnchorShape`.
// Code-drawn stand-ins, like the pins, until an illustrator's replace them.

/// A path on the marks' 24-unit grid, scaled into `rect` and centred.
private struct MarkGrid {
    let s: CGFloat
    let ox: CGFloat
    let oy: CGFloat

    init(_ rect: CGRect) {
        s = min(rect.width, rect.height) / 24
        ox = rect.midX - 12 * s
        oy = rect.midY - 12 * s
    }

    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }

    /// A line of `width` units, rounded at its ends and joins.
    func stroked(_ path: Path, _ width: CGFloat) -> Path {
        path.strokedPath(StrokeStyle(lineWidth: width * s, lineCap: .round, lineJoin: .round))
    }
}

/// The ship's lantern: its bail, the vented cap, a ribbed globe with guard
/// wires round it, and its base. Ribs and wires, so it never reads as a
/// bottle (the taste critique). The outline only; `LanternGlobe` is the glass.
struct LanternShape: Shape {
    var weight: CGFloat = 1.45

    func path(in rect: CGRect) -> Path {
        let g = MarkGrid(rect)
        var line = Path()
        // The bail.
        line.move(to: g.p(9.4, 5.2))
        line.addCurve(to: g.p(14.6, 5.2), control1: g.p(9.4, 1.7), control2: g.p(14.6, 1.7))
        // The vented cap.
        line.move(to: g.p(9.7, 5.2))
        line.addLine(to: g.p(14.3, 5.2))
        line.addLine(to: g.p(15.6, 7.3))
        line.addLine(to: g.p(8.4, 7.3))
        line.closeSubpath()
        // The globe.
        line.addPath(LanternGlobe.outline(g))
        // The base and its foot.
        line.addRect(CGRect(origin: g.p(7.9, 17.1), size: CGSize(width: 8.2 * g.s, height: 1.6 * g.s)))
        line.move(to: g.p(8.9, 18.7))
        line.addLine(to: g.p(8.4, 20.9))
        line.addLine(to: g.p(15.6, 20.9))
        line.addLine(to: g.p(15.1, 18.7))
        var wires = Path()
        for (y, inset) in [(10.2, 7.25), (12.2, 6.95), (14.2, 7.25)] as [(CGFloat, CGFloat)] {
            wires.move(to: g.p(inset, y))
            wires.addLine(to: g.p(24 - inset, y))
        }
        var ribs = Path()
        ribs.move(to: g.p(10.1, 7.3))
        ribs.addCurve(to: g.p(10.1, 17.1), control1: g.p(9.3, 10), control2: g.p(9.3, 14.4))
        ribs.move(to: g.p(13.9, 7.3))
        ribs.addCurve(to: g.p(13.9, 17.1), control1: g.p(14.7, 10), control2: g.p(14.7, 14.4))
        return g.stroked(line, weight)
            .union(g.stroked(wires, weight * 0.55))
            .union(g.stroked(ribs, weight * 0.6))
    }
}

/// The lantern's glass, inside its outline: ivory when lit, sea grey when not.
struct LanternGlobe: Shape {
    func path(in rect: CGRect) -> Path { Self.outline(MarkGrid(rect)) }

    fileprivate static func outline(_ g: MarkGrid) -> Path {
        var p = Path()
        p.move(to: g.p(8.6, 7.3))
        p.addCurve(to: g.p(8.6, 17.1), control1: g.p(6.3, 9.5), control2: g.p(6.3, 14.9))
        p.addLine(to: g.p(15.4, 17.1))
        p.addCurve(to: g.p(15.4, 7.3), control1: g.p(17.7, 14.9), control2: g.p(17.7, 9.5))
        p.closeSubpath()
        return p
    }
}

/// A small, fixed flame inside the lit globe. It never flickers.
struct LanternFlame: Shape {
    func path(in rect: CGRect) -> Path {
        let g = MarkGrid(rect)
        var p = Path()
        p.move(to: g.p(12, 9.2))
        p.addCurve(to: g.p(12, 14.8), control1: g.p(13.5, 11), control2: g.p(13.6, 12.6))
        p.addCurve(to: g.p(12, 9.2), control1: g.p(10.4, 12.6), control2: g.p(10.5, 11))
        p.closeSubpath()
        return p
    }
}

/// The riding light: the lantern with its light drawn as six short rays.
struct RidingLightShape: Shape {
    var weight: CGFloat = 1.7

    func path(in rect: CGRect) -> Path {
        let g = MarkGrid(rect)
        var rays = Path()
        for (a, b) in [((2.6, 12.2), (4.4, 12.2)), ((19.6, 12.2), (21.4, 12.2)),
                       ((4, 6.9), (5.4, 8.1)), ((20, 6.9), (18.6, 8.1)),
                       ((4, 17.5), (5.4, 16.3)), ((20, 17.5), (18.6, 16.3))] as [((CGFloat, CGFloat), (CGFloat, CGFloat))] {
            rays.move(to: g.p(a.0, a.1))
            rays.addLine(to: g.p(b.0, b.1))
        }
        return LanternShape(weight: weight).path(in: rect).union(g.stroked(rays, weight * 0.8))
    }
}

/// Heading in: a dashed course run up to a bar.
struct HeadingInShape: Shape {
    func path(in rect: CGRect) -> Path {
        let g = MarkGrid(rect)
        var p = Path()
        for (a, b) in [(2.5, 5.0), (7.0, 9.5), (11.5, 17.5)] as [(CGFloat, CGFloat)] {
            p.move(to: g.p(a, 12))
            p.addLine(to: g.p(b, 12))
        }
        p.move(to: g.p(14, 8.4))
        p.addLine(to: g.p(17.6, 12))
        p.addLine(to: g.p(14, 15.6))
        p.move(to: g.p(21, 6.5))
        p.addLine(to: g.p(21, 17.5))
        return g.stroked(p, 1.7)
    }
}

/// The crew: two rings, linked.
struct CrewRingsShape: Shape {
    func path(in rect: CGRect) -> Path {
        let g = MarkGrid(rect)
        var p = Path()
        p.addEllipse(in: CGRect(origin: g.p(3, 6.5), size: CGSize(width: 11 * g.s, height: 11 * g.s)))
        p.addEllipse(in: CGRect(origin: g.p(10, 6.5), size: CGSize(width: 11 * g.s, height: 11 * g.s)))
        return g.stroked(p, 1.6)
    }
}

/// A compass rose: a ring and its needle, for "never where you are".
struct RoseShape: Shape {
    func path(in rect: CGRect) -> Path {
        let g = MarkGrid(rect)
        var ring = Path()
        ring.addEllipse(in: CGRect(origin: g.p(3.5, 3.5), size: CGSize(width: 17 * g.s, height: 17 * g.s)))
        var needle = Path()
        needle.move(to: g.p(12, 5.4))
        needle.addLine(to: g.p(14.1, 12))
        needle.addLine(to: g.p(12, 18.6))
        needle.addLine(to: g.p(9.9, 12))
        needle.closeSubpath()
        var north = Path()
        north.move(to: g.p(12, 5.4))
        north.addLine(to: g.p(14.1, 12))
        north.addLine(to: g.p(9.9, 12))
        north.closeSubpath()
        return g.stroked(ring, 1.4).union(g.stroked(needle, 1.1)).union(north)
    }
}

/// Which mark stands for what in the harbour.
enum HarbourIcon: Hashable {
    case lantern, ridingLight, anchor, headingIn, crew, rose

    var shape: AnyShape {
        switch self {
        case .lantern: AnyShape(LanternShape())
        case .ridingLight: AnyShape(RidingLightShape())
        case .anchor: AnyShape(AnchorShape())
        case .headingIn: AnyShape(HeadingInShape())
        case .crew: AnyShape(CrewRingsShape())
        case .rose: AnyShape(RoseShape())
        }
    }
}

/// A harbour mark at `size` points, filled with the foreground style. A word
/// always sits beside it, so it's hidden from VoiceOver.
struct HarbourGlyph: View {
    let icon: HarbourIcon
    var size: CGFloat

    var body: some View {
        icon.shape
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// The header lantern: unlit (a brass outline round sea-grey glass) while
/// you're dark, lit (ivory glass and a small fixed flame) while anyone can
/// see you. A state, never an animation: nothing flickers.
struct LanternMark: View {
    var lit: Bool
    var size: CGFloat

    var body: some View {
        ZStack {
            LanternGlobe().fill(lit ? Palette.ivory : Palette.seaGrey.opacity(0.3))
            if lit {
                LanternFlame().fill(Palette.brass)
            }
            LanternShape().fill(lit ? Palette.brassLight : Palette.brass)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Moving on's mark: flag P, the Blue Peter, a blue flag with a white square.
struct MovingOnFlag: View {
    var size: CGFloat

    var body: some View {
        let w = size, h = size * 0.72
        RoundedRectangle(cornerRadius: size * 0.06, style: .continuous)
            .fill(Palette.saltire)
            .overlay(Rectangle().fill(Palette.ivory).frame(width: w * 0.38, height: h * 0.38))
            .overlay(RoundedRectangle(cornerRadius: size * 0.06, style: .continuous).strokeBorder(Palette.brass.opacity(0.6), lineWidth: 0.6))
            .frame(width: w, height: h)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

#Preview("Harbour marks") {
    ZStack {
        WoolBackground()
        VStack(spacing: 24) {
            HStack(spacing: 24) {
                LanternMark(lit: false, size: 64)
                LanternMark(lit: true, size: 64)
                MovingOnFlag(size: 40)
            }
            HStack(spacing: 20) {
                ForEach([HarbourIcon.lantern, .ridingLight, .anchor, .headingIn, .crew, .rose], id: \.self) { icon in
                    HarbourGlyph(icon: icon, size: 40).foregroundStyle(Palette.brassLight)
                }
            }
            HStack(spacing: 20) {
                ForEach([HarbourIcon.ridingLight, .anchor], id: \.self) { icon in
                    HarbourGlyph(icon: icon, size: 14).engraved()
                }
            }
            .padding()
            .background(BrassPlate())
        }
    }
}
