import SwiftUI
import UIKit
import OSLog
import BinnacleCore

// The generated set (design/art/) in the app: the pins but Scapa Flow, the two insignia bases, the
// seal and the paper, written into Assets.xcassets/Keepsakes by design/art/tools/catalog.py, which
// also writes the table in KeepsakeCatalog.swift. Each piece is drawn as approved and relit per
// pixel by the room light (`keepsake` in Keepsake.metal, packed by `KeepsakeRelight` in the core).
// Under the studio light (cards, previews) the shader would give the piece back unchanged, so it
// isn't run there. Whatever has no piece here (Scapa Flow, a missing image, `-art code`) is drawn in
// code, as before. design/art/README.md ("Into the app") has the model; docs/instrument.md
// ("Keepsakes") the rules.

enum KeepsakeArt {
    enum Subject: Hashable, Sendable {
        case pin(BadgeID)
        case insignia(officer: Bool)
        case seal
    }

    enum Finish: Sendable { case gilt, oxidised, wax }

    /// One size the piece is written at: its frame in pixels (3x), for spans from `fromPoints` up.
    struct SizeClass: Sendable {
        let suffix: String
        let pixels: Int
        let fromPoints: Double
    }

    struct Entry: Sendable {
        let name: String
        let finish: Finish
        /// Largest first.
        let classes: [SizeClass]
        /// The gilt's diffuse under the painted light, linear: a.rgb, b.rgb.
        let giltFit: [Double]

        /// The smallest class written for this span or larger, so the shader's sampler
        /// never minifies the normal map by much (no mipmaps are assumed).
        func sizeClass(forSpan points: CGFloat) -> SizeClass {
            classes.first { Double(points) >= $0.fromPoints } ?? classes[classes.count - 1]
        }

        func piece(_ size: SizeClass) -> String { "Keepsakes/\(name)-\(size.suffix)" }
        func normals(_ size: SizeClass) -> String { "Keepsakes/\(name)-\(size.suffix)-n" }
    }

    /// Each piece fills 86% of its frame, as each code-drawn form fills its `size`.
    static let fill: CGFloat = 0.86

    /// Claude's default, the owner's to change: under Increase Contrast a line where enamel meets
    /// metal (read from the enamel's weight in the normal map's material channel, so oxidised brass
    /// and gilt count alike) darkens by this much, so the emblem and the rims stand out from the
    /// enamel as the code-drawn pins' outlines do. At 0.7 the step across the emblem's edge matches
    /// code-drawn Scapa Flow's (port, night light: +16 against +15). Stage 2 (18 December 2026): in
    /// stage 1 this darkened the relief's steep walls by 0.55, which in CI run 50196529024 shaded
    /// the emblem's own sides more than it parted it from the enamel. The name is stage 1's.
    static let contrastWalls = 0.7

    /// Off with `-art code` (demo only), for shots of the code-drawn set beside the same screen.
    static var isOn: Bool { LaunchOptions.art != "code" }

    /// The piece for `subject`, or nil, and then the code-drawn one is drawn: Scapa Flow (no
    /// piece yet), `-art code`, or an image missing from the bundle (logged once). It looks for one
    /// small image per piece, its smallest normal map, and leaves the rest to catalog.py's check(),
    /// which writes every set at once: loading all of them here would put some 50 MB in UIKit's
    /// cache the first time the specimens tray opens.
    @MainActor static func entry(_ subject: Subject) -> Entry? {
        guard isOn, let entry = catalog[subject] else { return nil }
        if let found = present[entry.name] { return found ? entry : nil }
        let found = entry.classes.last.map { UIImage(named: entry.normals($0)) != nil } ?? false
        if !found { log.error("keepsake art: \(entry.name, privacy: .public) is missing from Assets.xcassets/Keepsakes; drawn in code") }
        present[entry.name] = found
        return found ? entry : nil
    }

    /// The paper's stock, or nil (then the laid paper is drawn in code).
    @MainActor static var paper: Image? {
        guard isOn else { return nil }
        if present["paper"] == nil { present["paper"] = UIImage(named: "Keepsakes/paper") != nil }
        return present["paper"] == true ? Image("Keepsakes/paper") : nil
    }

    @MainActor private static var present: [String: Bool] = [:]
    private static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Binnacle", category: "art")

    /// Compiles `keepsake` once at launch, so the first sheet that shows a piece (the award's
    /// seal) doesn't wait on it.
    @MainActor static func warmUp() async {
        guard let entry = entry(.seal), let size = entry.classes.last else { return }
        let shader = ShaderLibrary.keepsake(
            .float2(1, 1),
            .image(Image(entry.normals(size))),
            .floatArray(KeepsakeRelight.pack(room: PinLight.studio.relit, studio: PinLight.studio.relit,
                                             giltFit: entry.giltFit, wax: true, walls: 0))
        )
        try? await shader.compile(as: .colorEffect)
    }
}

extension PinLight {
    /// This light as `KeepsakeRelight` reads it.
    var relit: KeepsakeRelight.Light {
        KeepsakeRelight.Light(direction: light, keyColor: keyColor, keyIntensity: keyIntensity,
                              softness: softness, shadowStrength: shadowStrength, brassLight: brassLight)
    }

    /// This light in the frame the set was painted in, turned as the shader turns it (26° clockwise
    /// about the face's normal, its height kept): for what's drawn in code on a generated piece (the
    /// insignia's studs), so its highlights sit with the piece's.
    var inPaintedFrame: PinLight {
        var next = self
        next.light = KeepsakeRelight.inPaintedFrame(light, studio: PinLight.studio.light)
        return next
    }

    /// The room's brass level over the studio's, at most 1: what the shader multiplies by.
    var tintRatio: Color {
        let room = brassLight.clamped(0.9, 1.15), studio = PinLight.studio.brassLight.clamped(0.9, 1.15)
        return Color(rgb: RGB(min(1, room.r / studio.r), min(1, room.g / studio.g), min(1, room.b / studio.b)))
    }
}

/// A generated piece in the light: its shadow from its own silhouette, and the piece at its frame
/// (`size` / 0.86, overhanging the form's span by 7% each side, as the master does), relit by
/// `keepsake` unless the light is the studio's.
struct ArtPiece: View {
    let entry: KeepsakeArt.Entry
    /// The form's span, as the code-drawn piece's `size`.
    var size: CGFloat
    var light: PinLight
    /// Over the wool, as a fraction of the span.
    var height: Double
    /// Forces the shader on under the studio light too (the probe's identity check).
    var alwaysRelit = false

    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let frame = size / KeepsakeArt.fill
        let sizeClass = entry.sizeClass(forSpan: size)
        let piece = Image(entry.piece(sizeClass))
        ZStack {
            ArtShadow(piece: piece, frame: frame, span: size, height: height, light: light)
            piece
                .resizable()
                .interpolation(.high)
                .frame(width: frame, height: frame)
                .colorEffect(shader(sizeClass, frame: frame), isEnabled: alwaysRelit || light != .studio)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    /// `keepsake(position, color, size, normals, lit, count)`.
    private func shader(_ sizeClass: KeepsakeArt.SizeClass, frame: CGFloat) -> Shader {
        var shader = ShaderLibrary.keepsake(
            .float2(frame, frame),
            .image(Image(entry.normals(sizeClass))),
            .floatArray(KeepsakeRelight.pack(
                room: light.relit, studio: PinLight.studio.relit, giltFit: entry.giltFit, wax: entry.finish == .wax,
                walls: contrast == .increased ? KeepsakeArt.contrastWalls : 0))
        )
        shader.dithersColor = true   // slow gradients on dark enamel band in 8 bits
        return shader
    }
}

/// A generated piece's shadow on the wool or the paper: its own silhouette in black, offset by the
/// light's shadow at `height` × its span and blurred by the light's softness (`DropShadow`'s rule).
/// The true room light, not the painted frame's: the shadow falls on the wool. Under the studio
/// light, the ambient shadow below it too (`PinLight.ambient`).
struct ArtShadow: View {
    let piece: Image
    let frame: CGFloat
    let span: CGFloat
    let height: Double
    let light: PinLight

    var body: some View {
        let fall = light.shadow(height: height)
        ZStack {
            if let ambient = light.ambient(height: height, frame: frame) {
                silhouette(Color.black.opacity(ambient.opacity))
                    .offset(ambient.offset)
                    .blur(radius: ambient.blur)
            }
            silhouette(Color.black.opacity(light.shadowOpacity))
                .offset(x: fall.width * span, y: fall.height * span)
                .blur(radius: (0.02 + 0.03 * light.softness) * span)
        }
    }

    private func silhouette(_ colour: Color) -> some View {
        piece
            .renderingMode(.template)
            .resizable()
            .foregroundStyle(colour)
            .frame(width: frame, height: frame)
    }
}
