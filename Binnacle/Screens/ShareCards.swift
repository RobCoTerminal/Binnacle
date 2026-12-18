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

    /// Any record, for CI's fit cards (`ShareCards.exportForCI`).
    init(rank: Rank, countries: Int, pins: [BadgeID], patina: Double, serial: Int, commissionedOn: Date) {
        self.rank = rank
        self.countries = countries
        self.pins = pins
        self.patina = patina
        self.serial = serial
        self.commissionedOn = commissionedOn
    }

    /// Its words, from the core's rules: the commission year is its only
    /// date, and it counts countries and pins, never pubs.
    var lines: CardLines {
        .serviceRecord(rank: rank, countries: countries, pins: pins.count,
                       commissionedOn: commissionedOn, in: .current, serial: serial)
    }
}

/// Renders the pictures people share: Story (1080 × 1920) and Post
/// (1080 × 1350) PNGs of a pin, a promotion's paper or the service record,
/// as the core's `CardPlan` lays them out (Binnacle/Screens/CardSheet.swift
/// draws it). The approved art under the studio light, the compass with its
/// shaders as in the app (`CardLayout.compassShaders`), a fixed text size, and
/// every word from `CardLines`.
@MainActor
enum ShareCards {
    static func render(_ keepsake: Keepsake, format: KeepsakeFormat, namePub: Bool, record: ServiceRecord,
                       compassShaders: Bool = CardLayout.compassShaders) -> UIImage? {
        let card = KeepsakeCard(keepsake: keepsake, format: format, namePub: namePub, record: record, compassShaders: compassShaders)
        return image(of: card)
    }

    /// A card as a PNG's pixels: 3x, opaque, in the dark scheme, at the
    /// default text size whatever the phone's, so everyone's card is the same.
    static func image(of card: some View) -> UIImage? {
        let content = card
            .environment(\.colorScheme, .dark)
            // Cards are pictures: everyone's is the same whatever their text size.
            .environment(\.dynamicTypeSize, .large)
            // The scale the file is drawn at: the compass reads it for the
            // bezel's engraving and its sample offsets (ImageRenderer's own
            // environment may say 1).
            .environment(\.displayScale, KeepsakeFormat.scale)
        let renderer = ImageRenderer(content: content)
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

    /// The file `exportForCI` writes once every card is written, for
    /// scripts/screenshots.sh to wait on before it copies them out.
    static let exportDone = "export-done"

    /// `-export-cards`, in the demo: every card as a real file in
    /// `Library/Caches/Cards/`, named `{story|post}-{name}.png`, for CI to
    /// copy out and check. The folder is emptied first, so a second launch
    /// (`cards-code` after `cards`) leaves only its own files. The cards:
    /// - `pin`, `pin-named`: Scapa Flow (code-drawn), without and with its
    ///   pub (the demo's log is Apple's, so no Google credit);
    /// - `pin-first`: First Watch, a generated piece;
    /// - `pin-overland`: Overland, the generated lozenge, to set beside Scapa
    ///   Flow's code-drawn one at the same size;
    /// - `pin-fit`: Boxing the Compass (the longest citation) named at a long
    ///   Google pub, so with the credit;
    /// - `promotion` (the demo's Petty Officer) and `promotion-cpo` (the
    ///   longest rank);
    /// - `service-record`, and `record-fit`: Chief Petty Officer, 104
    ///   countries, all 12 pins;
    /// - `rendezvous` (the demo's nearest pub), `rendezvous-fit` (a
    ///   40-character Google pub), `rendezvous-apple` (no credit) and
    ///   `rendezvous-numbered` (a street with a number, "11 Commercial Quay",
    ///   for Charter's figures in the address line);
    /// - and on Story only, the compass pair: the service record with the
    ///   compass's shaders on (`compass-shaders`, the cards' own compass, so
    ///   the same file as `service-record`) and off (`compass-painted`, the
    ///   painted fallback `CardLayout.compassShaders` brings back).
    /// Then `export-done`.
    static func exportForCI(model: AppModel) {
        guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first,
              let pin = model.earned[.scapaFlow] ?? model.earnedInOrder.last else { return }
        let folder = caches.appendingPathComponent("Cards", isDirectory: true)
        try? FileManager.default.removeItem(at: folder)
        let record = ServiceRecord(model: model)
        let jobs = ciCards(model: model, pin: pin, record: record)
        // After the first frame, one card a turn, each image let go before the
        // next is drawn: every full-size render at once would hold up launch
        // and keep every one alive.
        Task { @MainActor in
            for job in jobs {
                await Task.yield()
                autoreleasepool {
                    if let image = job.render() {
                        _ = write(image, to: folder, name: "\(job.format.rawValue)-\(job.name).png")
                    }
                }
            }
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try? Data("\(jobs.count)\n".utf8).write(to: folder.appendingPathComponent(exportDone), options: .atomic)
        }
    }

    private struct CIJob {
        var name: String
        var format: KeepsakeFormat
        var render: @MainActor () -> UIImage?
    }

    /// The cards `exportForCI` writes, in order.
    private static func ciCards(model: AppModel, pin: EarnedBadge, record: ServiceRecord) -> [CIJob] {
        // A long Google pub: its line takes two caps lines, and Google's credit shows.
        let longGoogle = "The Royal Hotel and Station Bar, Brora"
        // Chief Petty Officer: the longest rank.
        let chief = RankLadder.ranks.first { $0.tier == 5 }
        var keepsakes: [(name: String, keepsake: Keepsake, namePub: Bool, record: ServiceRecord)] = [
            ("pin", .pin(pin), false, record),
            ("pin-named", .pin(pin), true, record),
        ]
        if let first = model.earnedInOrder.first, first.id != pin.id {
            keepsakes.append(("pin-first", .pin(first), false, record))
        }
        keepsakes.append(("pin-overland", .pin(EarnedBadge(id: .overland, date: pin.date, pubName: pin.pubName)), false, record))
        keepsakes.append(("pin-fit", .pin(EarnedBadge(id: .boxingTheCompass, date: pin.date, pubName: longGoogle,
                                                      pubSource: .googlePlaces)), true, record))
        if let promotion = model.currentPromotion {
            keepsakes.append(("promotion", .promotion(promotion), false, record))
            if let chief {
                let cpo = Promotion(rank: chief, date: promotion.date, pubName: promotion.pubName,
                                    timeZoneIdentifier: promotion.timeZoneIdentifier)
                keepsakes.append(("promotion-cpo", .promotion(cpo), false, record))
            }
        }
        keepsakes.append(("service-record", .serviceRecord, false, record))
        if let chief {
            let full = ServiceRecord(rank: chief, countries: 104, pins: BadgeID.allCases, patina: record.patina,
                                     serial: record.serial, commissionedOn: record.commissionedOn)
            keepsakes.append(("record-fit", .serviceRecord, false, full))
        }

        var meets: [(name: String, pub: Pub)] = []
        if let meet = Demo.pubs(now: Date()).first {
            meets.append(("rendezvous", meet))
            func pub(_ id: String, _ name: String, _ address: String, _ source: Pub.Source) -> Pub {
                Pub(id: id, name: name, coordinate: meet.coordinate, address: address, source: source)
            }
            // 40 characters, with "and" for the joining word's line.
            meets.append(("rendezvous-fit", pub("google:ci-fit", "The Commercial Hotel and Lounge Bar, Ayr",
                                                "Sandgate, Ayr KA7 1BX", .googlePlaces)))
            meets.append(("rendezvous-apple", pub("ci-apple", "Café de Kade", "Westerkade 2, Rotterdam", .appleMaps)))
            meets.append(("rendezvous-numbered", pub("google:ci-numbered", "The Old Customs House",
                                                     "11 Commercial Quay, Leith, Edinburgh EH6 6LX", .googlePlaces)))
        }

        var jobs: [CIJob] = []
        for format in KeepsakeFormat.allCases {
            for card in keepsakes {
                jobs.append(CIJob(name: card.name, format: format) {
                    render(card.keepsake, format: format, namePub: card.namePub, record: card.record)
                })
            }
            for meet in meets {
                jobs.append(CIJob(name: meet.name, format: format) {
                    RendezvousSheet.render(Rendezvous(pub: meet.pub), format: format)
                })
            }
        }
        // The compass pair: the cards' compass, drawn with its Metal shaders
        // (ImageRenderer draws them, run 50236439048), and the painted one it
        // replaced, kept as the fallback. The first matches `service-record`
        // byte for byte while `CardLayout.compassShaders` is on (run
        // 50274972688); a change that breaks the shaders on paper shows here.
        for (name, shaders) in [("compass-shaders", true), ("compass-painted", false)] {
            jobs.append(CIJob(name: name, format: .story) {
                render(.serviceRecord, format: .story, namePub: false, record: record, compassShaders: shaders)
            })
        }
        return jobs
    }
}

// MARK: - The cards

/// One keepsake's card at its format's size in points, laid out by the
/// core's `CardPlan` and drawn from the pieces in CardSheet.swift: the lit
/// ground and its grain, the rules, the hero (the pin on its rose ring, the
/// paper, or the compass), the words, for a Google pub Google's credit
/// under its name, and the sign-off. No frame.
struct KeepsakeCard: View {
    let keepsake: Keepsake
    let format: KeepsakeFormat
    var namePub = false
    let record: ServiceRecord
    /// The compass's Metal shaders on the record (the CI probe forces each way).
    var compassShaders = CardLayout.compassShaders

    var lines: CardLines {
        switch keepsake {
        case .pin(let badge): .pin(badge, namePub: namePub, serial: record.serial)
        case .promotion(let promotion): .promotion(promotion, serial: record.serial)
        case .serviceRecord: record.lines
        }
    }

    /// Every child's layout frame stays inside the card: words are placed by
    /// `baseline(_:)`, and pictures by `offset`, which moves what's drawn but
    /// leaves the frame at the top, no taller than the card. A frame past the
    /// card's edge would grow the stack, and the fixed frame below would
    /// re-centre it.
    var body: some View {
        ZStack(alignment: .top) {
            switch keepsake {
            case .pin(let badge): pin(badge)
            case .promotion(let promotion): self.promotion(promotion)
            case .serviceRecord: serviceRecord
            }
        }
        .frame(width: format.width, height: format.height)
        .clipped()
        // A card is a picture: the same under Bold Text as without it, on
        // the sheet and in the file.
        .environment(\.legibilityWeight, .regular)
    }

    /// A pin: the header and the lubber mark, the approved piece on its rose
    /// ring (none behind a star), the title, the citation, the pub only when
    /// named with Google's credit under it for a Google pub, and the sign-off.
    @ViewBuilder
    private func pin(_ badge: EarnedBadge) -> some View {
        let plan = CardLayout.pin(lines, badge: badge.id, format: format)
        CardGround(format: format, lightY: plan.lightY)
        CardLinework(plan: plan)
        if let hero = plan.hero {
            PinView(badge: badge.id, size: CGFloat(hero.size * CardMetrics.pieceFill), light: .studio,
                    height: CardLayout.height(lift: CardMetrics.lift.pin))
                .cardHero(hero)
        }
        CardWords(plan: plan)
    }

    /// A promotion: the paper alone, at its stock's own colour, its ink
    /// printed into it, and the sign-off under it. No header: the paper's kind
    /// opens the card.
    @ViewBuilder
    private func promotion(_ promotion: Promotion) -> some View {
        let plan = CardLayout.promotion(lines, format: format)
        CardGround(format: format, lightY: plan.lightY)
        CardLinework(plan: plan)
        CardPaper(plan: plan, tier: promotion.rank.tier)
        CardWords(plan: plan)
    }

    /// The service record: the header, the compass with the user's patina and
    /// serial, the rank, how many countries and pins, a Story's rows of every
    /// pin earned, the sign-off and the commission year under it. No
    /// insignia, no pub tally, no ribbon rack.
    @ViewBuilder
    private var serviceRecord: some View {
        let plan = CardLayout.serviceRecord(lines, pins: record.pins.count, format: format)
        let k = CardMetrics(format)
        CardGround(format: format, lightY: plan.lightY)
        CardLinework(plan: plan)
        if let hero = plan.hero {
            CardCompass(pose: .still(card: k.recordCard, pointer: nil), patina: record.patina, serial: record.serial,
                        usesShaders: compassShaders, size: hero.size)
                .cardHero(hero)
        }
        ForEach(plan.pins, id: \.index) { slot in
            if record.pins.indices.contains(slot.index) {
                PinView(badge: record.pins[slot.index], size: CGFloat(slot.frame * CardMetrics.pieceFill), light: .studio,
                        height: CardLayout.height(lift: CardMetrics.lift.rowPin))
                    .frame(width: CGFloat(slot.frame), height: CGFloat(slot.frame))
                    .offset(x: CGFloat(slot.x - format.width / 2), y: CGFloat(slot.y - slot.frame / 2))
            }
        }
        CardWords(plan: plan)
    }
}

extension View {
    /// A card's hero in its frame, centred on the axis at the plan's height.
    func cardHero(_ hero: CardPlan.Hero) -> some View {
        frame(width: CGFloat(hero.size), height: CGFloat(hero.size))
            .offset(y: CGFloat(hero.y - hero.size / 2))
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
            if let pub = Demo.pubs(now: Date()).first {
                RendezvousCard(rendezvous: Rendezvous(pub: pub), format: .story)
            }
        }
    }
}
