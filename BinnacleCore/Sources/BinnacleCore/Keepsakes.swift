import Foundation

// Keepsakes: the pins, the papers that go with a rank, and the pictures of
// them people share. Every word on a shared card comes from `CardLines`,
// which is where the privacy rules live: a card never shows home port, a
// date or time of a night, a precise place, any entry from the log, or
// anything about drinks. A pin's citation may name a region ("A pub in
// Orkney"), and the service record shows how many countries and pins, never
// how many pubs. A pin's pub is named only when the user says so.

/// The two shapes a card is rendered in, at 3x.
public enum KeepsakeFormat: String, CaseIterable, Identifiable, Sendable {
    /// 9:16, for Instagram and WhatsApp stories and the phone's own photos.
    case story
    /// 4:5, for chats and feed posts.
    case post

    public var id: String { rawValue }

    public var label: String { self == .story ? "Story" : "Post" }

    /// Under the picker.
    public var caption: String { self == .story ? "9:16 · for stories" : "4:5 · for chats and feeds" }

    /// Points; rendered at `scale`.
    public var width: Double { 360 }
    public var height: Double { self == .story ? 640 : 450 }
    public static let scale = 3.0
    public var pixelWidth: Int { Int(width * Self.scale) }
    public var pixelHeight: Int { Int(height * Self.scale) }

    /// Words and the pin stay inside this, in points from the card's edges.
    /// Claude's defaults, the owner's to change (docs/cards.md has the cards'
    /// design). Story: the header's caps top at about 95 pt (286 px) clears
    /// Meta's 14% top zone for story ads (269 px); the sign-off's baseline at
    /// 524 pt keeps the key ink 113 pt (340 px) clear of the foot, the stricter
    /// of the bands third-party guides give for organic stories (Meta
    /// publishes none). One small line may sit under the sign-off, inside that
    /// band but clear of the roughly 250 px a reply field covers: the service
    /// record's commission year, about 96 pt from the card's foot. (Google's
    /// logo sat there too until it moved up under the Google content it
    /// credits, `CardMetrics.creditGap`.) Post: inside the centred 3:4 a
    /// profile grid crops to.
    public var safe: (top: Double, bottom: Double, side: Double) {
        switch self {
        case .story: (top: 95, bottom: 113, side: 24)
        case .post: (top: 24, bottom: 24, side: 24)
        }
    }
}

/// Every word of the keepsakes, in one place like `PassageText`.
public enum KeepsakeCopy {
    public static let pinAwarded = "Pin awarded"
    public static let sealedOpened = "Sealed orders opened"
    public static let promoted = "Promoted"
    public static let serviceRecord = "Service record"
    public static let sealedOrders = "Sealed orders"

    public static func paperTitle(_ kind: PaperKind) -> String {
        switch kind {
        case .rating: "Certificate of Service"
        case .warrant: "Warrant"
        case .commission: "Commission"
        }
    }

    /// The last word of the body, before the rank in large type.
    public static func verb(_ rank: Rank) -> String {
        switch rank.tier {
        case 1...5: "rated"
        case 6: "appointed"
        case 7: "commissioned"
        default: "promoted"
        }
    }

    /// "This is to certify that the keeper of this compass, having kept a true
    /// log, is rated", and the same for every paper but its last word: no
    /// paper counts the pubs it took. The app knows no names and asks for none.
    public static func paperBody(_ rank: Rank) -> String {
        "This is to certify that the keeper of this compass, having kept a true log, is \(verb(rank))"
    }

    /// The paper's foot, in the app only, never on a card. `date` comes
    /// formatted ("24 November 2026").
    public static func entered(date: String, pub: String) -> [String] {
        ["Entered \(date)", "at \(pub)"]
    }

    /// "Binnacle · No. 0417", as a medal is named on its rim.
    public static func serial(_ number: Int) -> String {
        "Binnacle · No. " + String(format: "%04d", number)
    }

    public static func at(_ pub: String) -> String { "At \(pub)" }

    /// A pub's name (or street) as a card prints it: every straight apostrophe
    /// the data carries turned typographic, U+0027 to U+2019 ("The Ship’s
    /// Lantern"), as the cards' type is set. Only for what's drawn: the share
    /// sheet's words and the map link keep the data's own string, so a search
    /// for it still finds the pub.
    public static func display(_ name: String) -> String {
        name.replacingOccurrences(of: "'", with: "\u{2019}")
    }

    public static func commissioned(year: Int) -> String { "Commissioned \(year)" }

    public static let namePub = "Name the pub"
    /// Under Name the pub. True of every pin's card: a citation may name a
    /// region (Orkney, Scotland), never a pub, a town or a street.
    public static let shareNote = "The card shows no date or time, and names the pub only if you ask. Your home port is never on it."
    public static let share = "Share…"
    public static let sheetTitle = "Share"

    /// The award sheet's buttons.
    public static let nextPin = "Next pin"
    public static let yourPapers = "Your papers"
    public static let stow = "Stow in the logbook"
    /// Stow's label where the whole won't fit on one line beside Share (an
    /// iPhone SE at the default text size). VoiceOver still says `stow`, and
    /// Voice Control answers to both.
    public static let stowShort = "Stow it"
    /// The logbook's insignia, as a button to the paper.
    public static func showPapers(_ rank: Rank) -> String { "\(rank.title). Show your papers" }

    /// A file name with no date in it: "Binnacle Scapa Flow.png".
    public static func fileName(_ title: String) -> String { "Binnacle \(title).png" }

    /// What VoiceOver says once a pin is revealed on the award sheet (the
    /// app's own record, so it names the pub; never on a card): "Sealed orders
    /// opened. Scapa Flow. A pub in Orkney, where the fleet once lay. Struck in
    /// brass: the Old Man of Hoy, a sea stack. Awarded at The Ferry Inn."
    public static func spokenPin(_ definition: BadgeDefinition, pub: String) -> String {
        [definition.isSealed ? sealedOpened : pinAwarded, definition.title, definition.citation,
         "Struck in brass: \(definition.emblem)", "Awarded at \(pub)"].sentences
    }

    /// What VoiceOver says for a promotion: "Promoted. Certificate of Service.
    /// Petty Officer. The keeper of this compass has kept a true log." Nothing
    /// about the pubs it took or the pubs still to go.
    public static func spokenPromotion(_ rank: Rank) -> String {
        ([promoted] + [rank.paper.map(paperTitle)].compactMap { $0 }
            + [rank.title, "The keeper of this compass has kept a true log"]).sentences
    }

    /// "Binnacle number 0417": the serial as VoiceOver should read it.
    public static func spokenSerial(_ number: Int) -> String {
        "Binnacle number " + String(format: "%04d", number)
    }

    /// What VoiceOver says for the paper in the app, where it shows its foot:
    /// the promotion, then "Entered 24 November 2026 at Café de Kade." and the
    /// serial. Never for a card, which has no foot. `date` comes formatted.
    public static func spokenPaper(_ rank: Rank, date: String, pub: String, serial: Int) -> String {
        spokenPromotion(rank) + " " + [entered(date: date, pub: pub).joined(separator: " "), spokenSerial(serial)].sentences
    }

    /// Every fixed line and a sample of each made one, for the test that keeps them clean.
    public static var all: [String] {
        var lines = [pinAwarded, sealedOpened, promoted, serviceRecord, sealedOrders, namePub, shareNote, share, sheetTitle,
                     nextPin, yourPapers, stow, stowShort, serial(417), at("The Ferry Inn"), display("The Ship's Lantern"),
                     commissioned(year: 2025), fileName("Scapa Flow")]
        lines += PaperKind.allCases.map(paperTitle)
        lines += RankLadder.ranks.dropFirst().map(paperBody)
        lines += RankLadder.ranks.dropFirst().map(showPapers)
        lines += KeepsakeFormat.allCases.flatMap { [$0.label, $0.caption] }
        lines += BadgeCatalog.all.map { spokenPin($0, pub: "The Ferry Inn") }
        lines += RankLadder.ranks.dropFirst().map(spokenPromotion)
        lines += RankLadder.ranks.dropFirst().map { spokenPaper($0, date: "24 November 2026", pub: "The Ferry Inn", serial: 417) }
        return lines
    }
}

/// The words on one card, and the only way words get onto a card.
public struct CardLines: Hashable, Sendable {
    public struct Figure: Hashable, Sendable {
        public var value: Int
        public var unit: String
    }

    /// Caps over the picture: "Sealed orders opened". None on a promotion:
    /// its paper's kind ("Certificate of Service") already says it.
    public var label: String?
    /// The pin's title, or the rank.
    public var title: String
    /// A pin's citation, or the paper's body.
    public var body: String?
    /// The paper's kind ("Certificate of Service").
    public var kind: String?
    /// "At The Ferry Inn", only when the user names the pub.
    public var pubLine: String?
    /// The service record's figures: countries and pins.
    public var figures: [Figure]
    /// "Commissioned 2025", the service record's only date: the year the
    /// compass was commissioned, so it's printed under the compass's serial
    /// (the sign-off), not under the rank, where it would read as the rank's
    /// commission. Ratings and the boatswain are rated and appointed.
    public var footnote: String?
    /// "Binnacle · No. 0417": the sign-off on its rule at the card's foot.
    public var serial: String
    /// "Google Maps", directly under the pub line, when the card names a pub
    /// that came from Google (Google's terms, `docs/google.md`); nil for
    /// Apple's pubs and whenever the pub isn't named.
    public var credit: String?

    /// Everything printed, in the order it's read on the card, top to bottom;
    /// also what VoiceOver says for the proof. A pin: the label, the title, the
    /// citation, the pub and Google's credit under it. A promotion: the
    /// paper's kind, its body, the rank. The service record: the label, the
    /// rank, the figures. Then the sign-off, and under it the commission year.
    public var all: [String] {
        let words: [String?] = kind != nil ? [label, kind, body, title] : [label, title, body, pubLine, credit]
        return words.compactMap { $0 }
            + figures.map { "\($0.value) \($0.unit)" }
            + [serial]
            + [footnote].compactMap { $0 }
    }

    /// What VoiceOver says for a card's proof: everything printed, in reading
    /// order, as sentences, with the serial read as "Binnacle number 0417".
    public func spoken(as format: KeepsakeFormat) -> String {
        let read = all.map { $0 == serial ? serial.replacingOccurrences(of: " · No. ", with: " number ") : $0 }
        return (["\(format.label) card"] + read).sentences
    }

    /// A pin's card. The pub is named only when the user asks, with Google's
    /// credit when the pub came from Google.
    public static func pin(_ badge: EarnedBadge, namePub: Bool, serial: Int) -> CardLines {
        let d = BadgeCatalog.definition(badge.id)
        return CardLines(
            label: d.isSealed ? KeepsakeCopy.sealedOpened : KeepsakeCopy.pinAwarded,
            title: d.title,
            body: d.citation,
            kind: nil,
            pubLine: namePub ? KeepsakeCopy.at(KeepsakeCopy.display(badge.pubName)) : nil,
            figures: [],
            footnote: nil,
            serial: KeepsakeCopy.serial(serial),
            credit: namePub && badge.pubSource == .googlePlaces ? RendezvousCopy.googleAttribution : nil
        )
    }

    /// The paper without its date line: a card never names the pub or the
    /// night. No label: the paper's kind opens the card.
    public static func promotion(_ promotion: Promotion, serial: Int) -> CardLines {
        let rank = promotion.rank
        return CardLines(
            label: nil,
            title: rank.title,
            body: KeepsakeCopy.paperBody(rank),
            kind: rank.paper.map(KeepsakeCopy.paperTitle),
            pubLine: nil,
            figures: [],
            footnote: nil,
            serial: KeepsakeCopy.serial(serial),
            credit: nil
        )
    }

    /// The service record: the rank, how many countries and pins, and the
    /// year the compass was commissioned. No pub tally: a shared count of
    /// pubs is the number people would race to raise.
    public static func serviceRecord(rank: Rank, countries: Int, pins: Int, commissionedOn: Date, in zone: TimeZone, serial: Int) -> CardLines {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        func figure(_ n: Int, _ one: String, _ many: String) -> Figure { Figure(value: n, unit: n == 1 ? one : many) }
        return CardLines(
            label: KeepsakeCopy.serviceRecord,
            title: rank.title,
            body: nil,
            kind: nil,
            pubLine: nil,
            figures: [figure(countries, "country", "countries"), figure(pins, "pin", "pins")],
            footnote: KeepsakeCopy.commissioned(year: calendar.component(.year, from: commissionedOn)),
            serial: KeepsakeCopy.serial(serial),
            credit: nil
        )
    }
}

extension Array where Element == String {
    /// The lines read as sentences: each ends in a full stop, once.
    fileprivate var sentences: String {
        map { $0.hasSuffix(".") ? $0 : $0 + "." }.joined(separator: " ")
    }
}
