import SwiftUI
import UIKit
import BinnacleCore

/// Plain values for the service record card, so it can be rendered off-screen.
struct ServiceRecord {
    var rank: Rank
    var countries: Int
    var pins: [BadgeID]
    var patina: Double
    var serial: Int
    var commissionedOn: Date

    @MainActor
    init(model: AppModel) {
        rank = model.rankProgress.current
        countries = model.countriesVisited
        pins = model.earnedInOrder.map(\.id)
        patina = model.patina
        serial = model.logbook.serialNumber
        commissionedOn = model.logbook.commissionedOn
    }

    /// Its words, from the core's rules: the commission year is its only
    /// date, and it counts countries and pins, never pubs.
    var lines: CardLines {
        .serviceRecord(rank: rank, countries: countries, pins: pins.count,
                       commissionedOn: commissionedOn, in: .current, serial: serial)
    }
}

/// Renders the pictures people share: Story (1080 × 1920) and Post
/// (1080 × 1350) PNGs of a pin, a promotion's paper or the service record.
/// Painted brass and the studio light, no shaders, a fixed text size, and
/// every word from `CardLines`.
@MainActor
enum ShareCards {
    static func render(_ keepsake: Keepsake, format: KeepsakeFormat, namePub: Bool, record: ServiceRecord) -> UIImage? {
        let card = KeepsakeCard(keepsake: keepsake, format: format, namePub: namePub, record: record)
            .environment(\.colorScheme, .dark)
            // Cards are pictures: everyone's is the same whatever their text size.
            .environment(\.dynamicTypeSize, .large)
        let renderer = ImageRenderer(content: card)
        renderer.scale = KeepsakeFormat.scale
        // No alpha in the file.
        renderer.isOpaque = true
        return renderer.uiImage
    }

    /// Writes the card where the share sheet can take it as a file named
    /// after the keepsake ("Binnacle Scapa Flow.png"), replacing an older one.
    static func writeFile(_ image: UIImage, named title: String) -> URL? {
        write(image, to: FileManager.default.temporaryDirectory.appendingPathComponent("Cards", isDirectory: true),
              name: KeepsakeCopy.fileName(title))
    }

    private static func write(_ image: UIImage, to folder: URL, name: String) -> URL? {
        guard let data = image.pngData() else { return nil }
        let url = folder.appendingPathComponent(name)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    /// `-export-cards`, in the demo: every card as a real file in
    /// `Library/Caches/Cards/`, for CI to copy out and check (Scapa Flow,
    /// code-drawn, with and without its pub; First Watch, a generated piece;
    /// Petty Officer; the service record; a Rendezvous at the demo's nearest
    /// pub).
    static func exportForCI(model: AppModel) {
        guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first,
              let pin = model.earned[.scapaFlow] ?? model.earnedInOrder.last else { return }
        let folder = caches.appendingPathComponent("Cards", isDirectory: true)
        let record = ServiceRecord(model: model)
        var cards: [(name: String, keepsake: Keepsake, namePub: Bool)] = [("pin", .pin(pin), false), ("pin-named", .pin(pin), true)]
        // And First Watch, a generated piece (Scapa Flow above is code-drawn).
        if let first = model.earnedInOrder.first, first.id != pin.id { cards.append(("pin-first", .pin(first), false)) }
        if let promotion = model.currentPromotion { cards.append(("promotion", .promotion(promotion), false)) }
        cards.append(("service-record", .serviceRecord, false))
        let queue = cards
        // And a Rendezvous at the demo's nearest pub.
        let meet = Demo.pubs(now: Date()).first
        // After the first frame, one card a turn, each image let go before the
        // next is drawn: every full-size render at once would hold up launch
        // and keep every one alive.
        Task { @MainActor in
            for format in KeepsakeFormat.allCases {
                for card in queue {
                    await Task.yield()
                    autoreleasepool {
                        if let image = render(card.keepsake, format: format, namePub: card.namePub, record: record) {
                            _ = write(image, to: folder, name: "\(format.rawValue)-\(card.name).png")
                        }
                    }
                }
                if let meet {
                    await Task.yield()
                    autoreleasepool {
                        let rendezvous = Rendezvous(pub: meet, serial: record.serial)
                        if let image = RendezvousSheet.render(rendezvous, format: format, serial: record.serial, patina: record.patina) {
                            _ = write(image, to: folder, name: "\(format.rawValue)-rendezvous.png")
                        }
                    }
                }
            }
        }
    }
}

// MARK: - The cards

/// One card at its format's size in points, on the wool in the studio light,
/// inside a chart's border with nothing written on it.
struct KeepsakeCard: View {
    let keepsake: Keepsake
    let format: KeepsakeFormat
    var namePub = false
    let record: ServiceRecord

    var lines: CardLines {
        switch keepsake {
        case .pin(let badge): .pin(badge, namePub: namePub, serial: record.serial)
        case .promotion(let promotion): .promotion(promotion, serial: record.serial)
        case .serviceRecord: record.lines
        }
    }

    /// Every child's layout frame stays inside the card: words are placed by
    /// `baseline(_:)`, and pictures by `offset` or `scaleEffect`, which move or
    /// scale what's drawn but leave the frame at the top, no taller than the
    /// card. A frame past the card's edge would grow the stack, and the fixed
    /// frame below would re-centre it.
    var body: some View {
        let story = format == .story
        ZStack(alignment: .top) {
            WoolBackground(fillsScreen: false)
            ChartBorder(inset: story ? 14 : 12, band: story ? 4.5 : 4, step: story ? 12 : 11)
            switch keepsake {
            case .pin(let badge): pin(badge, story: story)
            case .promotion(let promotion): self.promotion(promotion, story: story)
            case .serviceRecord: serviceRecord(story: story)
            }
        }
        .frame(width: format.width, height: format.height)
        .clipped()
        // A card is a picture: the same under Bold Text as without it, on
        // the sheet and in the file.
        .environment(\.legibilityWeight, .regular)
    }

    // A pin: the caps line, the pin, its own ribbon, the title, the citation,
    // the pub only when named, the serial.
    @ViewBuilder
    private func pin(_ badge: EarnedBadge, story: Bool) -> some View {
        let lines = self.lines
        let k: (label: CGFloat, labelSize: CGFloat, pin: CGFloat, pinSize: CGFloat, ribbon: CGFloat, ribbonWidth: CGFloat,
                title: CGFloat, titleSize: CGFloat, citation: CGFloat, citationSize: CGFloat, citationWidth: CGFloat, serialSize: CGFloat) =
            story ? (118, 10.5, 254, 196, 376, 60, 434, 36, 468, 18, 280, 9)
                  : (54, 9.5, 152, 150, 245, 48, 296, 31, 325, 16, 270, 8.5)
        CardCaps(lines.label, size: k.labelSize, tracking: story ? 2.6 : 2.4, colour: Palette.brass)
            .baseline(k.label)
        PinView(badge: badge.id, size: k.pinSize, light: .studio)
            .offset(y: k.pin - k.pinSize / 2)
        RibbonView(badge: badge.id, width: k.ribbonWidth, light: .studio)
            .offset(y: k.ribbon)
        Text(lines.title)
            .typeface(.fixed(size: k.titleSize, weight: .semibold))
            .foregroundStyle(Palette.ivory)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(width: format.width - 60)
            .baseline(k.title)
        // The rest flows down from the citation, which takes two lines for most pins.
        VStack(spacing: 0) {
            if let body = lines.body {
                Balanced {
                    Text(body)
                        .typeface(.fixed(size: k.citationSize, italic: true))
                        .italic()
                        .foregroundStyle(Palette.mist)
                        .multilineTextAlignment(.center)
                }
                .frame(width: k.citationWidth)
            }
            if let pub = lines.pubLine {
                CardCaps(pub, size: story ? 9 : 8.5, tracking: 1.8, colour: Palette.seaGrey)
                    .frame(width: format.width - 72)
                    .padding(.top, story ? 19 : 14)
            }
            SerialLine(lines.serial, size: k.serialSize)
                .padding(.top, lines.pubLine == nil ? (story ? 27 : 34) : (story ? 11 : 10))
        }
        .offset(y: k.citation - 0.95 * k.citationSize)
    }

    // A promotion: the paper, without its date line, under "Promoted" in a
    // story and alone in a post.
    @ViewBuilder
    private func promotion(_ promotion: Promotion, story: Bool) -> some View {
        let scale: CGFloat = story ? 300 / PromotionPaper.width : 290 / PromotionPaper.width
        if story {
            CardCaps(lines.label, size: 10.5, tracking: 2.6, colour: Palette.brass)
                .baseline(118)
        }
        PromotionPaper(promotion: promotion, serial: record.serial, forCard: true, light: .studio)
            .scaleEffect(scale, anchor: .top)
            .offset(y: story ? 134 : 36)
    }

    // The service record: the compass with its patina, the rank, how many
    // countries and pins, and a row of pins in a story; the compass, the rank
    // and the figures in a post. No pub tally and no ribbon rack. The
    // commission year is its only date.
    //
    // The story's rhythm, ink to ink: the label's baseline at 118, 12 to the
    // compass (130–310), 10 to the rank (320–364), 12 to the figures
    // (376–408), then the pins halfway down to the commission line's caps
    // (515–521), and the serial at 537, inside the safe line at 540.
    @ViewBuilder
    private func serviceRecord(story: Bool) -> some View {
        let lines = self.lines
        let k: (label: CGFloat, compass: CGFloat, compassSize: CGFloat, rank: CGFloat, figures: CGFloat, footnote: CGFloat, serial: CGFloat) =
            story ? (118, 220, 180, 342, 370, 521, 537) : (50, 148, 170, 262, 296, 372, 390)
        CardCaps(lines.label, size: story ? 10.5 : 9.5, tracking: 2.6, colour: Palette.brass)
            .baseline(k.label)
        CompassView(pose: .still(card: -18, pointer: nil), patina: record.patina, serial: record.serial, usesShaders: false)
            .frame(width: k.compassSize, height: k.compassSize)
            .offset(y: k.compass - k.compassSize / 2)
        HStack(spacing: 12) {
            RankInsignia(tier: record.rank.tier, size: 44, light: .studio)
            Text(lines.title)
                .typeface(.fixed(size: story ? 30 : 28, weight: .semibold))
                .foregroundStyle(Palette.ivory)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(width: format.width - 72, height: 44)
        .offset(y: k.rank - 22)
        // Each figure in a column of the same width, so the two numerals sit
        // either side of the card's centre, whatever their labels' lengths.
        HStack(alignment: .top, spacing: 16) {
            ForEach(lines.figures, id: \.self) { figure in
                VStack(spacing: 3) {
                    Text("\(figure.value)")
                        .typeface(.fixed(size: 22, weight: .semibold))
                        .foregroundStyle(Palette.brassLight)
                    CardCaps(figure.unit, size: 9, tracking: 1.4, colour: Palette.seaGrey)
                }
                .frame(width: 104)
            }
        }
        .offset(y: k.figures)
        if story && !record.pins.isEmpty {
            // The row of pins (44 pt), halfway between the figures' caps (408)
            // and the commission line's caps (515).
            HStack(spacing: 12) {
                ForEach(record.pins.prefix(5), id: \.self) { PinView(badge: $0, size: 44, light: .studio) }
            }
            .offset(y: 408 + (515 - 408 - 44) / 2)
        }
        if let footnote = lines.footnote {
            CardCaps(footnote, size: 9, tracking: 1.8, colour: Palette.seaGrey)
                .baseline(k.footnote)
        }
        SerialLine(lines.serial, size: story ? 9 : 8.5)
            .baseline(k.serial)
    }
}

/// Caps in the caps face, tracked, at a fixed size, their figures the
/// readouts' (`Readout`): the card's labels and its serial.
struct CardCaps: View {
    let text: String
    var size: CGFloat
    var tracking: CGFloat
    var colour: Color

    init(_ text: String, size: CGFloat, tracking: CGFloat, colour: Color) {
        self.text = text
        self.size = size
        self.tracking = tracking
        self.colour = colour
    }

    var body: some View {
        Readout(text.uppercased(), fixedSize: size, bold: true)
            .typeface(.fixedCaps(size: size))
            .tracking(tracking)
            .foregroundStyle(colour)
            .multilineTextAlignment(.center)
    }
}

/// "Binnacle · No. 0417" between two short brass rules, as a medal is named on its rim.
struct SerialLine: View {
    let serial: String
    var size: CGFloat

    init(_ serial: String, size: CGFloat) {
        self.serial = serial
        self.size = size
    }

    var body: some View {
        HStack(spacing: 10) {
            rule
            CardCaps(serial, size: size, tracking: 2.2, colour: Palette.seaGrey)
                .fixedSize()
            rule
        }
    }

    private var rule: some View {
        Rectangle().fill(Palette.brass.opacity(0.45)).frame(width: 30, height: 0.6)
    }
}

/// What a real chart has round its edge: an outer and an inner rule with the
/// graduated scale between, alternate divisions filled, filled corner squares
/// and a hairline inside. Nothing is written on it: no latitudes, no
/// longitudes, so it can't place anyone.
struct ChartBorder: View {
    var inset: CGFloat
    var band: CGFloat
    var step: CGFloat

    var body: some View {
        Canvas { context, size in
            let outer = CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset)
            let inner = outer.insetBy(dx: band, dy: band)
            let brass = Palette.brass
            context.stroke(Path(outer), with: .color(brass.opacity(0.75)), lineWidth: 0.8)
            context.stroke(Path(inner), with: .color(brass.opacity(0.75)), lineWidth: 0.8)
            var filled = Path()
            func divisions(_ length: CGFloat, _ each: (CGFloat, CGFloat) -> Void) {
                let n = max(1, (length / step).rounded())
                let width = length / n
                var i: CGFloat = 0
                while i < n {
                    each(i * width, width)
                    i += 2
                }
            }
            divisions(inner.width) { o, w in
                filled.addRect(CGRect(x: inner.minX + o, y: outer.minY, width: w, height: band))
                filled.addRect(CGRect(x: inner.minX + o, y: inner.maxY, width: w, height: band))
            }
            divisions(inner.height) { o, h in
                filled.addRect(CGRect(x: outer.minX, y: inner.minY + o, width: band, height: h))
                filled.addRect(CGRect(x: inner.maxX, y: inner.minY + o, width: band, height: h))
            }
            context.fill(filled, with: .color(brass.opacity(0.32)))
            var corners = Path()
            for corner in [CGPoint(x: outer.minX, y: outer.minY), CGPoint(x: inner.maxX, y: outer.minY),
                           CGPoint(x: outer.minX, y: inner.maxY), CGPoint(x: inner.maxX, y: inner.maxY)] {
                corners.addRect(CGRect(origin: corner, size: CGSize(width: band, height: band)))
            }
            context.fill(corners, with: .color(brass.opacity(0.6)))
            context.stroke(Path(inner.insetBy(dx: 3, dy: 3)), with: .color(brass.opacity(0.35)), lineWidth: 0.5)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Puts this text's first baseline `y` points below the top of a card laid
    /// out in a `ZStack(alignment: .top)`, in layout and not by an offset: the
    /// text's frame lies wholly below the card's top (for any `y` past its
    /// ascent), so it never grows the stack. Aligning the baseline itself to
    /// the top would leave the ascent above the card, grow the stack upward,
    /// and the card's fixed frame would then centre it: everything would drop
    /// by half the tallest ascent, under a band, and lose its foot.
    func baseline(_ y: CGFloat) -> some View {
        alignmentGuide(.top) { $0[.firstTextBaseline] - y }
    }
}

#Preview("Cards") {
    let model = AppModel(demo: true)
    let record = ServiceRecord(model: model)
    return ScrollView(.horizontal) {
        HStack(spacing: 20) {
            if let pin = model.earnedInOrder.last {
                KeepsakeCard(keepsake: .pin(pin), format: .story, record: record)
                KeepsakeCard(keepsake: .pin(pin), format: .post, namePub: true, record: record)
            }
            if let promotion = model.currentPromotion {
                KeepsakeCard(keepsake: .promotion(promotion), format: .story, record: record)
            }
            KeepsakeCard(keepsake: .serviceRecord, format: .story, record: record)
            KeepsakeCard(keepsake: .serviceRecord, format: .post, record: record)
        }
    }
}
