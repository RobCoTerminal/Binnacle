import SwiftUI
import BinnacleCore

/// A medal ribbon is corded silk: the colours run in the warp, along the
/// ribbon, fine ribs cross it, and on a bar it's wrapped over the top and
/// bottom edges. Stripes are at their widths in millimetres of a 32 mm
/// ribbon (`PinStyle.ribbon`); the ribs catch more when the light is above;
/// ribbons in a row touch, with a dark hairline where they meet and round the
/// row. The stripe patterns were made up for this app and haven't been
/// checked against real medal ribbons (`docs/engraver-brief.md`).
struct RibbonView: View {
    let badge: BadgeID
    var width: CGFloat = 36
    var light: PinLight = .studio

    var body: some View {
        RibbonRow(badges: [badge], ribbonWidth: width, light: light)
    }
}

/// Ribbons racked in rows of four, the way they're worn above a pocket: in
/// order of precedence (the catalogue's, not the order earned), a short row
/// on top, centred. One element for VoiceOver; the pins grid names each.
struct RibbonRack: View {
    let badges: [BadgeID]
    var perRow = 4
    var ribbonWidth: CGFloat = 36
    var light: PinLight = .studio

    var body: some View {
        VStack(spacing: 1) {
            ForEach(Self.rows(badges, perRow: perRow), id: \.self) { row in
                RibbonRow(badges: row, ribbonWidth: ribbonWidth, light: light)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(badges.count) \(badges.count == 1 ? "ribbon" : "ribbons")")
    }

    /// Rows of `perRow`, the short one first.
    static func rows(_ badges: [BadgeID], perRow: Int) -> [[BadgeID]] {
        let short = badges.count % perRow
        var rows: [[BadgeID]] = short > 0 ? [Array(badges.prefix(short))] : []
        var i = short
        while i < badges.count {
            rows.append(Array(badges[i..<min(i + perRow, badges.count)]))
            i += perRow
        }
        return rows
    }
}

/// The rack in the room's light.
struct LitRibbonRack: View {
    let badges: [BadgeID]
    var ribbonWidth: CGFloat = 36

    var body: some View {
        RoomLit { RibbonRack(badges: badges, ribbonWidth: ribbonWidth, light: $0) }
    }
}

/// One row of ribbons on a bar, touching, with its shadow on the wool.
private struct RibbonRow: View {
    let badges: [BadgeID]
    var ribbonWidth: CGFloat
    var light: PinLight

    var body: some View {
        let height = ribbonWidth * 10 / 32
        let width = ribbonWidth * CGFloat(badges.count)
        let fall = light.shadow(height: Relief.Pin.ribbon)
        ZStack {
            Rectangle()
                .fill(Color.black.opacity(0.8 * light.shadowOpacity))
                .offset(x: fall.width * ribbonWidth, y: fall.height * ribbonWidth)
                .blur(radius: 1)
            Canvas { context, size in
                Self.weave(badges, in: CGRect(origin: .zero, size: size), ribbonWidth: ribbonWidth, light: light, context: context)
            }
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }

    static func weave(_ badges: [BadgeID], in rect: CGRect, ribbonWidth w: CGFloat, light: PinLight, context: GraphicsContext) {
        let h = rect.height
        for (j, badge) in badges.enumerated() {
            let x0 = rect.minX + CGFloat(j) * w
            var stripes = context
            stripes.clip(to: Path(CGRect(x: x0, y: rect.minY, width: w, height: h)))
            var at = x0
            for (colour, mm) in badge.pin.ribbon {
                let stripe = w * CGFloat(mm) / 32
                // A sliver over, so no seam shows between stripes.
                stripes.fill(Path(CGRect(x: at, y: rect.minY, width: stripe + 0.2, height: h)), with: .color(colour))
                at += stripe
            }
        }
        // The ribs across the warp, and the fold over the bar, catching more
        // light the higher it is.
        let up = 0.4 + 0.6 * max(0, light.light.y)
        var lit = Path(), shade = Path()
        var y = rect.minY
        while y < rect.maxY {
            lit.addRect(CGRect(x: rect.minX, y: y, width: rect.width, height: 0.22))
            shade.addRect(CGRect(x: rect.minX, y: y + 0.4, width: rect.width, height: 0.22))
            y += 0.7
        }
        var cloth = context
        cloth.clip(to: Path(rect))
        cloth.fill(lit, with: .color(.white.opacity(0.07 * up)))
        cloth.fill(shade, with: .color(.black.opacity(0.13)))
        cloth.fill(Path(rect), with: .linearGradient(
            Gradient(stops: [
                .init(color: .white.opacity(0.16 * up), location: 0),
                .init(color: .white.opacity(0), location: 0.18),
                .init(color: .black.opacity(0), location: 0.8),
                .init(color: .black.opacity(0.32), location: 1),
            ]),
            startPoint: CGPoint(x: rect.midX, y: rect.minY), endPoint: CGPoint(x: rect.midX, y: rect.maxY)))
        // Where ribbons meet, and round the row.
        var seams = Path()
        for j in 1..<max(1, badges.count) {
            let x = rect.minX + CGFloat(j) * w
            seams.move(to: CGPoint(x: x, y: rect.minY))
            seams.addLine(to: CGPoint(x: x, y: rect.maxY))
        }
        seams.addRect(rect.insetBy(dx: 0.25, dy: 0.25))
        context.stroke(seams, with: .color(.black.opacity(0.55)), lineWidth: 0.5)
    }
}
