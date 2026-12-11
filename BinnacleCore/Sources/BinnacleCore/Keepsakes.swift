import Foundation

// Keepsakes: the pins, the papers that go with a rank, and the pictures of
// them people share. Every word on a shared card comes from `CardLines`,
// which is where the privacy rules live: a card never shows home port, a
// date or time of a night, a precise place, any entry from the log, or
// anything about drinks. A pin's citation may name a region ("A pub in
// Orkney"), and the service record shows counts. Its pub is named only when
// the user says so.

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
    /// Story: clear of the stories apps' own buttons (about 250 px top and
    /// bottom is the usual guidance, not Meta's). Post: inside the centred
    /// 3:4 a profile grid crops to.
    public var safe: (top: Double, bottom: Double, side: Double) {
        switch self {
        case .story: (top: 100, bottom: 100, side: 24)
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
        case .rating: "Certificate of Rating"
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

    /// The ladder's thresholds in words: a fixed table, so the locale can't change them.
    public static func pubsInWords(_ threshold: Int) -> String {
        switch threshold {
        case 1: "a first pub"
        case 3: "three different pubs"
        case 6: "six different pubs"
        case 10: "ten different pubs"
        case 16: "sixteen different pubs"
        case 25: "twenty-five different pubs"
        case 40: "forty different pubs"
        case 60: "sixty different pubs"
        case 90: "ninety different pubs"
        case 130: "a hundred and thirty different pubs"
        case 200: "two hundred different pubs"
        default: "\(threshold) different pubs"
        }
    }

    /// "This is to certify that the keeper of this compass, having entered ten
    /// different pubs in the log, one bearing at a time, is rated". The app
    /// knows no names and asks for none.
    public static func paperBody(_ rank: Rank) -> String {
        "This is to certify that the keeper of this compass, having entered \(pubsInWords(rank.threshold)) in the log, one bearing at a time, is \(verb(rank))"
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

    /// What VoiceOver says for a promotion: "Promoted. Certificate of Rating.
    /// Petty Officer. The keeper of this compass has entered ten different pubs
    /// in the log." Nothing about the pubs still to go.
    public static func spokenPromotion(_ rank: Rank) -> String {
        ([promoted] + [rank.paper.map(paperTitle)].compactMap { $0 }
            + [rank.title, "The keeper of this compass has entered \(pubsInWords(rank.threshold)) in the log"]).sentences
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
                     nextPin, yourPapers, stow, stowShort, serial(417), at("The Ferry Inn"), commissioned(year: 2025), fileName("Scapa Flow")]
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

    /// Caps over the picture: "Sealed orders opened".
    public var label: String
    /// The pin's title, or the rank.
    public var title: String
    /// A pin's citation, or the paper's body.
    public var body: String?
    /// The paper's kind ("Certificate of Rating").
    public var kind: String?
    /// "At The Ferry Inn", only when the user names the pub.
    public var pubLine: String?
    /// The service record's three figures.
    public var figures: [Figure]
    /// "Commissioned 2025", the service record's only date.
    public var footnote: String?
    public var serial: String

    /// Everything printed, in reading order; also what VoiceOver says for the proof.
    public var all: [String] {
        [label, kind, title, body, pubLine].compactMap { $0 }
            + figures.map { "\($0.value) \($0.unit)" }
            + [footnote].compactMap { $0 }
            + [serial]
    }

    /// What VoiceOver says for a card's proof: everything printed, in reading
    /// order, as sentences, with the serial read as "Binnacle number 0417".
    public func spoken(as format: KeepsakeFormat) -> String {
        (["\(format.label) card"] + all.dropLast() + [serial.replacingOccurrences(of: " · No. ", with: " number ")]).sentences
    }

    public static func pin(_ badge: EarnedBadge, namePub: Bool, serial: Int) -> CardLines {
        let d = BadgeCatalog.definition(badge.id)
        return CardLines(
            label: d.isSealed ? KeepsakeCopy.sealedOpened : KeepsakeCopy.pinAwarded,
            title: d.title,
            body: d.citation,
            kind: nil,
            pubLine: namePub ? KeepsakeCopy.at(badge.pubName) : nil,
            figures: [],
            footnote: nil,
            serial: KeepsakeCopy.serial(serial)
        )
    }

    /// The paper without its date line: a card never names the pub or the night.
    public static func promotion(_ promotion: Promotion, serial: Int) -> CardLines {
        let rank = promotion.rank
        return CardLines(
            label: KeepsakeCopy.promoted,
            title: rank.title,
            body: KeepsakeCopy.paperBody(rank),
            kind: rank.paper.map(KeepsakeCopy.paperTitle),
            pubLine: nil,
            figures: [],
            footnote: nil,
            serial: KeepsakeCopy.serial(serial)
        )
    }

    public static func serviceRecord(rank: Rank, pubs: Int, countries: Int, pins: Int, commissionedOn: Date, in zone: TimeZone, serial: Int) -> CardLines {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        func figure(_ n: Int, _ one: String, _ many: String) -> Figure { Figure(value: n, unit: n == 1 ? one : many) }
        return CardLines(
            label: KeepsakeCopy.serviceRecord,
            title: rank.title,
            body: nil,
            kind: nil,
            pubLine: nil,
            figures: [figure(pubs, "pub", "pubs"), figure(countries, "country", "countries"), figure(pins, "pin", "pins")],
            footnote: KeepsakeCopy.commissioned(year: calendar.component(.year, from: commissionedOn)),
            serial: KeepsakeCopy.serial(serial)
        )
    }
}

extension Array where Element == String {
    /// The lines read as sentences: each ends in a full stop, once.
    fileprivate var sentences: String {
        map { $0.hasSuffix(".") ? $0 : $0 + "." }.joined(separator: " ")
    }
}
