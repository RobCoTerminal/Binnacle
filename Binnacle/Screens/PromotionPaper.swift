import SwiftUI
import BinnacleCore

/// The paper that comes with a rank: a Certificate of Service for the
/// ratings, a Warrant for the boatswain, a Commission for officers, each made
/// out to "the keeper of this compass, having kept a true log", with no count
/// of pubs. One sheet of laid paper on the wool, lit like the
/// compass card (never below 62 %), with a cable-laid rope printed round it,
/// the insignia struck at its head and the seal at its foot. In the app it
/// says when and where the rank was reached; on a card (`forCard`) it doesn't.
/// Its words scale with Dynamic Type up to AX2 and the paper grows taller.
struct PromotionPaper: View {
    static let width: CGFloat = 330
    static let minHeight: CGFloat = 430

    let promotion: Promotion
    let serial: Int
    var forCard = false
    var light: PinLight = .studio
    /// The seal: pressed (true), or not yet on the paper.
    var sealPressed = true

    @ScaledMetric(relativeTo: .caption) private var kindSize: CGFloat = 10.5
    @ScaledMetric(relativeTo: .caption2) private var serialSize: CGFloat = 7.5
    @ScaledMetric(relativeTo: .body) private var bodySize: CGFloat = 14.5
    @ScaledMetric(relativeTo: .largeTitle) private var rankSize: CGFloat = 33
    @ScaledMetric(relativeTo: .footnote) private var dateSize: CGFloat = 13

    var body: some View {
        let rank = promotion.rank
        let level = Color(rgb: light.paperLight)
        VStack(spacing: 0) {
            RankInsignia(tier: rank.tier, size: 56, light: light)
                .padding(.top, 44)
            if let kind = rank.paper {
                Text(KeepsakeCopy.paperTitle(kind).uppercased())
                    .typeface(.fixedCaps(size: kindSize))
                    .tracking(3)
                    .foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                    .colorMultiply(level)
                    .padding(.top, 16)
            }
            Readout(KeepsakeCopy.serial(serial).uppercased(), fixedSize: serialSize, bold: true)
                .typeface(.fixedCaps(size: serialSize))
                .tracking(2)
                // Faint small print, but readable in any light: at 0.62 it
                // measured 3.7:1 on the paper under the demo's full moon (run
                // 50274972688), under the 4.5:1 small text needs. The paper's
                // light drops to its floor on a moonless night (`paperLight`,
                // 0.62), where 0.78 would give about 4.2:1; 0.9 gives about
                // 5:1 there, by the arithmetic, and 6.5 to 7:1 under the moon
                // (Claude's default).
                .foregroundStyle(Palette.ink.opacity(0.9))
                .colorMultiply(level)
                .padding(.top, 6)
            // Whatever room the words leave inside the paper's proportions is
            // shared between this gap and the one above the foot, so a body
            // of two or three lines sits in the paper's middle and the seal
            // doesn't drift away from the rank.
            Spacer(minLength: 22)
            Balanced {
                Text(KeepsakeCopy.paperBody(rank))
                    .typeface(.fixed(size: bodySize, italic: true))
                    .italic()
                    .foregroundStyle(Palette.rose)
                    .multilineTextAlignment(.center)
            }
            .colorMultiply(level)
            .padding(.horizontal, 40)
            Text(rank.title)
                .typeface(.fixed(size: rankSize, weight: .semibold))
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
                .colorMultiply(level)
                .padding(.horizontal, 32)
                .padding(.top, 12)
            Rectangle()
                .fill(Palette.ink.opacity(0.5))
                .frame(width: 140, height: 0.6)
                .colorMultiply(level)
                .padding(.top, 8)
            // The foot stands a little apart from the rank. At the default
            // text size the words no longer fill the paper on their own (the
            // body lost its count of pubs), so this and the gap above the body
            // share the rest; at larger sizes both close to their minimums and
            // the paper grows.
            Spacer(minLength: 28)
            HStack(spacing: 14) {
                WaxSeal(size: 64, light: light)
                    .scaleEffect(sealPressed ? 1 : 1.06)
                    .opacity(sealPressed ? 1 : 0)
                if !forCard {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(enteredLines, id: \.self) { Text($0) }
                    }
                    .typeface(.fixed(size: dateSize, italic: true))
                    .italic()
                    .foregroundStyle(Palette.rose)
                    .colorMultiply(level)
                }
                Spacer(minLength: 0)
            }
            .padding(.leading, 44)
            .padding(.trailing, 32)
            .padding(.bottom, 40)
        }
        .frame(width: Self.width)
        .frame(minHeight: Self.minHeight)
        // As tall as its words, never shorter than its proportions, and never
        // stretched to the room it's offered: the award sheet shares its
        // spare room above and below the paper, and a card's paper keeps
        // inside the card.
        .fixedSize(horizontal: false, vertical: true)
        .background(PaperSheet(level: level, light: light))
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    /// "Entered 24 November 2026" / "at Café de Kade": the night it was
    /// reached, in that night's time zone. In the app only.
    private var enteredLines: [String] {
        KeepsakeCopy.entered(date: Self.enteredDate(promotion), pub: promotion.pubName)
    }

    /// "24 November 2026", in the time zone of the night it was reached.
    static func enteredDate(_ promotion: Promotion) -> String {
        var style = Date.FormatStyle().day().month(.wide).year()
        style.timeZone = TimeZone(identifier: promotion.timeZoneIdentifier) ?? .current
        return promotion.date.formatted(style)
    }

    /// What VoiceOver says for the paper in the app: everything on it,
    /// its foot and serial included, as a sighted reader sees them.
    static func spoken(_ promotion: Promotion, serial: Int) -> String {
        KeepsakeCopy.spokenPaper(promotion.rank, date: enteredDate(promotion), pub: promotion.pubName, serial: serial)
    }
}

/// The paper in the app: its stock and the cable-laid rope printed round it,
/// 14 pt in, in the room's level of light, its shadow on the wool. Two layers,
/// so a card's paper (`CardPaper`) can take the stock alone, without the rope,
/// the room's level or this shadow (docs/cards.md, critique item D).
private struct PaperSheet: View {
    var level: Color
    var light: PinLight

    var body: some View {
        let fall = light.shadow(height: 0.01)
        ZStack {
            // The generated stock, its middle band repeated as the words make the paper taller.
            PaperStock(fit: .tiled)
            RopeBorder()
        }
        // One layer: `.shadow` on the stack would shadow each child, laying the rope's and rules'
        // shadow on the paper. Only the sheet casts one.
        .compositingGroup()
        // Flat: the room's level is the only light on it.
        .colorMultiply(level)
        .shadow(color: .black.opacity(light.shadowOpacity), radius: 8, x: fall.width * PromotionPaper.width, y: fall.height * PromotionPaper.width)
        .accessibilityHidden(true)
    }
}

/// The paper's stock: the generated sheet (`KeepsakeArt.paper`) at its own
/// colour, or without it laid paper drawn in code: faint laid lines close
/// together and chain lines across them, below noticing.
struct PaperStock: View {
    enum Fit {
        /// The app's paper, as tall as its words: the stock's middle band repeated.
        case tiled
        /// A card's paper, the stock's own 3:4: the whole sheet, scaled to fill.
        case fill
    }

    var fit: Fit

    var body: some View {
        if let stock = KeepsakeArt.paper {
            switch fit {
            case .tiled:
                stock.resizable(capInsets: EdgeInsets(top: KeepsakeArt.paperCaps.top, leading: 0,
                                                      bottom: KeepsakeArt.paperCaps.bottom, trailing: 0),
                                resizingMode: .tile)
            case .fill:
                stock.resizable()
                    .interpolation(.high)
                    .scaledToFill()
            }
        } else {
            LaidPaper()
        }
    }
}

/// Laid paper drawn in code, for a build without the generated stock (or `-art code`).
private struct LaidPaper: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Palette.ivory))
            var laid = Path(), chain = Path()
            var y: CGFloat = 0
            while y < size.height {
                laid.addRect(CGRect(x: 0, y: y, width: size.width, height: 0.35))
                y += 1.1
            }
            var x: CGFloat = 12
            while x < size.width {
                chain.addRect(CGRect(x: x, y: 0, width: 0.6, height: size.height))
                x += 25
            }
            let fibre = Color(.sRGB, red: 80 / 255, green: 60 / 255, blue: 30 / 255, opacity: 1)
            context.fill(laid, with: .color(fibre.opacity(0.035)))
            context.fill(chain, with: .color(fibre.opacity(0.05)))
        }
        .accessibilityHidden(true)
    }
}

/// The app's paper border: a cable-laid rope printed in ink between two
/// rules, 14 pt in.
private struct RopeBorder: View {
    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            let outer = rect.insetBy(dx: 14, dy: 14)
            let inner = outer.insetBy(dx: 6, dy: 6)
            context.stroke(Path(outer), with: .color(Palette.ink.opacity(0.82)), lineWidth: 0.7)
            context.stroke(Path(inner), with: .color(Palette.ink.opacity(0.82)), lineWidth: 0.7)
            var band = Path()
            band.addRect(outer)
            band.addRect(inner)
            var rope = context
            rope.clip(to: band, style: FillStyle(eoFill: true))
            var strands = Path()
            var t = -outer.height
            while t < outer.width + outer.height {
                strands.move(to: CGPoint(x: outer.minX + t, y: outer.minY))
                strands.addLine(to: CGPoint(x: outer.minX + t - 6, y: outer.minY + 6))
                strands.move(to: CGPoint(x: outer.minX + t, y: outer.maxY - 6))
                strands.addLine(to: CGPoint(x: outer.minX + t - 6, y: outer.maxY))
                t += 3.2
            }
            t = 0
            while t < outer.height {
                strands.move(to: CGPoint(x: outer.minX, y: outer.minY + t))
                strands.addLine(to: CGPoint(x: outer.minX + 6, y: outer.minY + t + 6))
                strands.move(to: CGPoint(x: outer.maxX - 6, y: outer.minY + t))
                strands.addLine(to: CGPoint(x: outer.maxX, y: outer.minY + t + 6))
                t += 3.2
            }
            rope.stroke(strands, with: .color(Palette.ink.opacity(0.7)), lineWidth: 0.9)
        }
        .accessibilityHidden(true)
    }
}

/// The promotion's paper on a card (`CardPlan.Paper`), laid out for the
/// card rather than the app's paper scaled down: the stock at its approved
/// colour (no `colorMultiply`), a neatline in place of the rope, the kind,
/// the body, the rank at the size the plan measured, a short rule, the
/// insignia at its head and the seal centred in its foot. No serial and no
/// date foot: the card's sign-off carries the serial, under the paper.
/// The ink (the neatline, the words, the rule) is multiplied into the
/// stock, so the laid paper shows through it, and the sheet takes a gentle
/// fall of the card's light, 1.0 at the light to 0.93 at its far corners
/// (docs/cards.md, critique item 11). Its shadows are the design's: a
/// contact shadow, a hairline edge and a broad fall down and to the right,
/// the studio light's way. Every value is Claude's default, the owner's to
/// change.
struct CardPaper: View {
    let plan: CardPlan
    let tier: Int

    /// The paper's words, as `CardPlan.promotion` set them.
    private static let ink: Set<CardPlan.Role> = [.paperKind, .paperBody, .paperRank]

    var body: some View {
        if let paper = plan.paper {
            let card = CGSize(width: plan.format.width, height: plan.format.height)
            let w = CGFloat(paper.width), h = CGFloat(paper.height), s = CGFloat(paper.scale)
            // The paper's centre, from the card's axis.
            let dx = CGFloat(paper.x) + w / 2 - card.width / 2
            let top = CGFloat(paper.y)
            ZStack(alignment: .top) {
                // The shadows on the ground: the broad fall, the contact, the edge.
                Rectangle()
                    .fill(Color(.sRGB, red: 3 / 255, green: 6 / 255, blue: 12 / 255, opacity: 0.48))
                    .frame(width: w, height: h)
                    .offset(x: dx + 3 * s, y: top + 6 * s)
                    .blur(radius: 11.3 / 2 * s)
                Rectangle()
                    .fill(Color.black.opacity(0.40))
                    .frame(width: w, height: h)
                    .offset(x: dx, y: top + s / 3)
                    .blur(radius: s / 3)
                Rectangle()
                    .fill(Color.black.opacity(0.25))
                    .frame(width: w + 0.34, height: h + 0.34)
                    .offset(x: dx, y: top - 0.17)
                // The stock, at its own colour.
                PaperStock(fit: .fill)
                    .frame(width: w, height: h)
                    .clipped()
                    .offset(x: dx, y: top)
                // The ink, printed into it.
                ZStack(alignment: .top) {
                    Canvas { context, _ in Self.neatline(paper, in: context) }
                    ForEach(Array(plan.lines.filter { Self.ink.contains($0.role) }.enumerated()), id: \.offset) { _, line in
                        CardText(line: line)
                    }
                }
                .frame(width: card.width, height: card.height, alignment: .top)
                .compositingGroup()
                .blendMode(.multiply)
                // The card's light across the sheet.
                Canvas { context, _ in Self.light(paper, plan: plan, in: context) }
                    .frame(width: card.width, height: card.height)
                // The pieces on it, each casting its own shadow.
                RankInsignia(tier: tier, size: CGFloat(paper.insignia.size * CardMetrics.pieceFill), light: .studio,
                             height: CardLayout.height(lift: CardMetrics.lift.insignia), studsFrom: CGFloat(CardMetrics.studsFrom))
                    .cardHero(paper.insignia)
                WaxSeal(size: CGFloat(paper.seal.size * CardMetrics.pieceFill), light: .studio,
                        height: CardLayout.height(lift: CardMetrics.lift.seal))
                    .cardHero(paper.seal)
            }
            .frame(width: card.width, height: card.height, alignment: .top)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// The neatline, outer and inner, and the rule under the rank, in ink;
    /// each edge on a pixel's middle at 3x, so the hairlines stay one pixel.
    private static func neatline(_ paper: CardPlan.Paper, in context: GraphicsContext) {
        let n = paper.neatline
        func frame(inset: Double, width: Double, opacity: Double) {
            let left = CardMetrics.onPixel(paper.x + inset), right = CardMetrics.onPixel(paper.x + paper.width - inset)
            let top = CardMetrics.onPixel(paper.y + inset), bottom = CardMetrics.onPixel(paper.y + paper.height - inset)
            let rect = CGRect(x: left, y: top, width: right - left, height: bottom - top)
            context.stroke(Path(rect), with: .color(Palette.ink.opacity(opacity)), lineWidth: CGFloat(width))
        }
        frame(inset: n.outer, width: n.outerWidth, opacity: 0.85)
        frame(inset: n.inner, width: n.innerWidth, opacity: 0.72)
        let rule = paper.rule
        let axis = paper.x + paper.width / 2
        var path = Path()
        path.move(to: CGPoint(x: axis - rule.width / 2, y: rule.y))
        path.addLine(to: CGPoint(x: axis + rule.width / 2, y: rule.y))
        context.stroke(path, with: .color(Palette.ink.opacity(0.5)), lineWidth: 0.5)
    }

    /// The card's light over the sheet: 1.0 at the light (the pool's centre,
    /// leaning toward the key as on the ground) to 0.93 at the sheet's
    /// farthest corner. Drawn as black from clear to 7% over the opaque sheet,
    /// which is that multiply exactly, with no blend mode to depend on.
    private static func light(_ paper: CardPlan.Paper, plan: CardPlan, in context: GraphicsContext) {
        let k = CardMetrics(plan.format)
        let lean = PinLight.studio.toward
        let centre = CGPoint(x: k.axis + Double(lean.dx) * k.poolLean, y: plan.lightY + Double(lean.dy) * k.poolLean)
        let rect = CGRect(x: paper.x, y: paper.y, width: paper.width, height: paper.height)
        let corners = [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
                       CGPoint(x: rect.minX, y: rect.maxY), CGPoint(x: rect.maxX, y: rect.maxY)]
        let reach = corners.map { hypot($0.x - centre.x, $0.y - centre.y) }.max() ?? 1
        let fall = Gradient(colors: [Color.black.opacity(0), Color.black.opacity(0.07)])
        context.fill(Path(rect), with: .radialGradient(fall, center: centre, startRadius: 0, endRadius: reach))
    }
}

/// The current paper, opened from the logbook's insignia: the paper in the
/// room's light, and Share.
struct PapersSheet: View {
    let promotion: Promotion
    let record: ServiceRecord

    @Environment(\.dismiss) private var dismiss
    @State private var sharing: Keepsake?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    RoomLit { PromotionPaper(promotion: promotion, serial: record.serial, light: $0) }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(PromotionPaper.spoken(promotion, serial: record.serial))
                    Button { sharing = .promotion(promotion) } label: {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(GhostButtonStyle())
                    .padding(.horizontal, 48)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
            }
            .background(LitWool())
            .navigationTitle(promotion.rank.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Palette.navyDeep, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.fontWeight(.semibold)
                }
            }
            .sheet(item: $sharing) { keepsake in
                KeepsakeSheet(keepsake: keepsake, record: record)
            }
        }
        .tint(Palette.brassLight)
    }
}
