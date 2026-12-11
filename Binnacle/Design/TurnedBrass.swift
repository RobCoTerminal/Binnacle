import SwiftUI
import BinnacleCore

// The turned brass, lit per pixel by `Brass.metal`: the bezel, the crown over
// the pivot, the pointer and the lubber mark on the bezel. Each view passes
// its shader the arguments of the shader's [[ stitchable ]] signature, in
// order. `lit` is the pose packed by `Instrument.Pose.brassLight(patina:serial:pixel:)`.
// docs/metal-spec.md is the reference; `design/instrument.html` is the same
// metal in the browser. CompassView uses these only with shaders: pictures
// drawn without them (share cards) keep the painted brass.

/// The turned bezel: the engraving drawn as a white-on-black mask and lit per
/// pixel by `brassBezel`, which reads the letters' walls from the mask.
struct BrassBezel: View {
    var serial: Int
    var lit: [Float]
    /// R, the glass's radius, points.
    var glass: CGFloat
    /// One device pixel, points.
    var pixel: CGFloat
    /// Increase Contrast: the letters in solid ink over the wax, so a glint
    /// in the wax's gloss can't wash them out.
    var inked = false

    var body: some View {
        GeometryReader { proxy in
            let r = min(proxy.size.width, proxy.size.height) / 2
            ZStack {
                ZStack {
                    Color.black
                    BezelEngraving(radius: r * 0.93, fontSize: max(5, r * 0.05), serial: serial, style: .mask)
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
                // The shader reads the mask 1.5 device pixels either side of
                // each pixel, bilinearly, so its taps reach 2 pixels out.
                .layerEffect(shader(size: proxy.size), maxSampleOffset: CGSize(width: 2 * pixel, height: 2 * pixel))

                if inked {
                    BezelEngraving(radius: r * 0.93, fontSize: max(5, r * 0.05), serial: serial, style: .ink)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .accessibilityHidden(true)
    }

    /// `brassBezel(position, layer, center, radius, lit, count)`.
    private func shader(size: CGSize) -> Shader {
        var shader = ShaderLibrary.brassBezel(
            .float2(size.width / 2, size.height / 2),
            .float(glass),
            .floatArray(lit)
        )
        shader.dithersColor = true   // slow gradients on dark metal band in 8 bits
        return shader
    }
}

/// The turned crown over the pivot, lit per pixel by `brassCrown`: a circle
/// 0.40 R across, centred on the pivot. It draws its own contact shadow just
/// outside its foot; `CompassView` lays its cast shadow.
struct BrassCrown: View {
    var lit: [Float]
    /// R, the glass's radius, points.
    var glass: CGFloat
    /// The card's turn, its rock about x and its rock about y, radians.
    var card: Vector3

    var body: some View {
        let side = glass * 0.40
        Circle()
            .fill(shader(side: side))
            .frame(width: side, height: side)
            .accessibilityHidden(true)
    }

    /// `brassCrown(position, center, radius, card, lit, count)`.
    private func shader(side: CGFloat) -> Shader {
        var shader = ShaderLibrary.brassCrown(
            .float2(side / 2, side / 2),
            .float(glass),
            .float3(card.x, card.y, card.z),
            .floatArray(lit)
        )
        shader.dithersColor = true
        return shader
    }
}

/// The pointer's brass: two ground facets and the half-round eye, each the
/// fill of its own shape and lit by `brassFacet`. The navy inlay takes the
/// card's light. It turns itself, so the shader can turn the facets' normals
/// with it: which facet is lit follows the light continuously.
struct BrassPointer: View {
    var lit: [Float]
    /// R, the glass's radius, points.
    var glass: CGFloat
    /// `pose.pointer`, degrees clockwise.
    var turn: Double
    var cardLight: RGB

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let s = sin(15 * Double.pi / 180), c = cos(15 * Double.pi / 180)
            ZStack {
                PointerBlade(side: -1).fill(facet(size, Vector3(-s, 0, c)))
                PointerBlade(side: 1).fill(facet(size, Vector3(s, 0, c)))
                PointerEye().fill(facet(size, Vector3(0, 0, 1), ring: (0, -0.1953, 0.05255, 0.01725)), style: FillStyle(eoFill: true))
                PointerInlay().fill(Palette.navy).colorMultiply(Color(rgb: cardLight))
            }
        }
        .rotationEffect(.degrees(turn))
        .accessibilityHidden(true)
    }

    /// `brassFacet(position, place, normal, ring, zl, lit, count)`. Under the
    /// liquid, 0.02 R above the card (CARD_Z + 0.02).
    private func facet(_ size: CGSize, _ n: Vector3, ring: (Double, Double, Double, Double) = (0, 0, 0, 0)) -> Shader {
        ShaderLibrary.brassFacet(
            .float4(Double(size.width / 2), Double(size.height / 2), Double(glass), turn * .pi / 180),
            .float3(n.x, n.y, n.z),
            .float4(ring.0, ring.1, ring.2, ring.3),
            .float2(-0.03, 1.0),
            .floatArray(lit)
        )
    }
}

/// One ground facet of the pointer's blade, from its outer edge to the ridge:
/// −1 the left, 1 the right. `PubPointer`'s points, in its frame's radius, y down.
struct PointerBlade: Shape {
    var side: CGFloat

    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.midX + x * r, y: rect.midY + y * r) }
        var path = Path()
        path.move(to: p(0, -0.93))
        path.addLine(to: p(0.07 * side, -0.16))
        path.addLine(to: p(0.042 * side, 0.15))
        path.addLine(to: p(0, 0.15))
        path.closeSubpath()
        return path
    }
}

/// The open eye at the pointer's tail: two circles, filled even-odd.
struct PointerEye: Shape {
    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2
        var path = Path()
        path.addEllipse(in: CGRect(x: rect.midX - 0.075 * r, y: rect.midY + 0.135 * r, width: 0.15 * r, height: 0.15 * r))
        path.addEllipse(in: CGRect(x: rect.midX - 0.038 * r, y: rect.midY + 0.172 * r, width: 0.076 * r, height: 0.076 * r))
        return path
    }
}

/// The navy inlay along the pointer's ridge.
struct PointerInlay: Shape {
    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.midX + x * r, y: rect.midY + y * r) }
        var path = Path()
        path.move(to: p(0, -0.80))
        path.addLine(to: p(-0.026, -0.34))
        path.addLine(to: p(0, -0.27))
        path.addLine(to: p(0.026, -0.34))
        path.closeSubpath()
        return path
    }
}

/// The lubber mark on the bezel: a low brass pyramid, three facets tilted 18°
/// and lit by `brassFacet`.
struct LubberPyramid: View {
    var lit: [Float]
    /// R, the glass's radius, points.
    var glass: CGFloat
    /// The compass's radius, points. The mark's centre is 0.915 r above the compass's.
    var r: CGFloat
    /// Increase Contrast: a dark outline, so the mark reads on any brass.
    var outlined = false

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let s = sin(18 * Double.pi / 180), c = cos(18 * Double.pi / 180)
            let place = (Double(w / 2), Double(h / 2 + 0.915 * r))   // the compass's centre in this frame
            ZStack {
                LubberFacet(face: .top).fill(facet(place, Vector3(0, s, c)))
                LubberFacet(face: .left).fill(facet(place, Vector3(-0.827 * s, -0.563 * s, c)))
                LubberFacet(face: .right).fill(facet(place, Vector3(0.827 * s, -0.563 * s, c)))
                if outlined {
                    DownTriangle().stroke(Palette.engraving, lineWidth: max(1, r * 0.006))
                }
            }
        }
        .accessibilityHidden(true)
    }

    /// `brassFacet(position, place, normal, ring, zl, lit, count)`. In air on
    /// the bezel's face, 0.03 R above the glass seat.
    private func facet(_ place: (Double, Double), _ n: Vector3) -> Shader {
        ShaderLibrary.brassFacet(
            .float4(place.0, place.1, Double(glass), 0),
            .float3(n.x, n.y, n.z),
            .float4(0.0, 0.0, 0.0, 0.0),
            .float2(0.03, 0.0),
            .floatArray(lit)
        )
    }
}

/// One face of the lubber pyramid on its rect, which is the old triangle: the
/// top edge, the point at the bottom and the apex at the centroid.
struct LubberFacet: Shape {
    enum Face { case top, left, right }

    var face: Face

    func path(in rect: CGRect) -> Path {
        let tl = CGPoint(x: rect.minX, y: rect.minY), tr = CGPoint(x: rect.maxX, y: rect.minY)
        let b = CGPoint(x: rect.midX, y: rect.maxY), c = CGPoint(x: rect.midX, y: rect.minY + rect.height / 3)
        let corners: (CGPoint, CGPoint)
        switch face {
        case .top: corners = (tr, tl)
        case .left: corners = (tl, b)
        case .right: corners = (b, tr)
        }
        var path = Path()
        path.move(to: corners.0)
        path.addLine(to: corners.1)
        path.addLine(to: c)
        path.closeSubpath()
        return path
    }
}

/// The convex hull of two discs whose centres are offset from the frame's
/// centre (points): nine discs swept between them, centre and radius
/// interpolated linearly, in one path (nonzero fill, so one shape). The
/// scallops between them are under a tenth of a pixel.
struct SweptDiscs: Shape {
    var from: CGSize
    var radius: CGFloat
    var to: CGSize
    var toRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for i in 0...8 {
            let t = CGFloat(i) / 8
            let x = rect.midX + from.width + (to.width - from.width) * t
            let y = rect.midY + from.height + (to.height - from.height) * t
            let s = radius + (toRadius - radius) * t
            path.addEllipse(in: CGRect(x: x - s, y: y - s, width: 2 * s, height: 2 * s))
        }
        return path
    }
}
