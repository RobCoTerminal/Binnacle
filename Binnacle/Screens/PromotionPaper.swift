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
                .foregroundStyle(Palette.ink.opacity(0.62))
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

/// The generated stock (`KeepsakeArt.paper`), or without it laid paper drawn
/// in code: faint laid lines close together and chain lines across them, below
/// noticing. On either, a cable-laid rope printed in ink between two rules,
/// 14 pt in. Its shadow lies on the wool.
private struct PaperSheet: View {
    var level: Color
    var light: PinLight

    var body: some View {
        let fall = light.shadow(height: 0.01)
        let stock = KeepsakeArt.paper
        ZStack {
            // The generated stock, its middle band repeated as the words make the paper taller.
            if let stock {
                stock.resizable(capInsets: EdgeInsets(top: KeepsakeArt.paperCaps.top, leading: 0,
                                                      bottom: KeepsakeArt.paperCaps.bottom, trailing: 0),
                                resizingMode: .tile)
            }
            Canvas { context, size in
                let rect = CGRect(origin: .zero, size: size)
                // Flat: the room's level (`colorMultiply`) is the only light on it.
                if stock == nil {
                    context.fill(Path(rect), with: .color(Palette.ivory))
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

                // The rope between its rules.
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
        }
        // One layer: `.shadow` on the stack would shadow each child, laying the rope's and rules'
        // shadow on the paper. Only the sheet casts one.
        .compositingGroup()
        .colorMultiply(level)
        .shadow(color: .black.opacity(light.shadowOpacity), radius: 8, x: fall.width * PromotionPaper.width, y: fall.height * PromotionPaper.width)
        .accessibilityHidden(true)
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
