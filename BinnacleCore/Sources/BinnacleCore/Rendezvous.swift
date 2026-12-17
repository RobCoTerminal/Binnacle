import Foundation

// The Rendezvous card: a pub to meet at, sent by you through the share sheet
// to friends you pick. It names the pub and its street, and nothing about you:
// no position of yours, no time, nothing from the log, no callsign. It needs
// no server and no harbour. Friends without the app get a map link with the
// words; a link that opens Binnacle with the needle on the pub waits for the
// owner's domain (a universal link), since a custom scheme isn't tappable in
// most chats.
//
// Google's terms: a Google pub's name on a card carries the Google Maps
// attribution (the white logo where possible, else the words in a sans), and
// its link is Google's own (`query_place_id`), never Apple's with Google's
// coordinate (`docs/google.md`, section 3).

public struct Rendezvous: Hashable, Sendable {
    /// Caps over the picture.
    public var label: String
    /// The pub's name, large.
    public var name: String
    /// The first line of the address ("12 The Shore"), when there is one.
    public var street: String?
    /// The rest of it ("Leith"), in caps, when there is one.
    public var town: String?
    /// "Google Maps" for Google's pubs; nil for Apple's.
    public var attribution: String?
    /// For friends without the app: the pub in Google Maps or Apple Maps.
    public var mapsURL: URL?
    public var serial: String

    public init(pub: Pub, serial: Int) {
        label = RendezvousCopy.label
        name = pub.name
        let parts = Self.addressParts(pub.address)
        street = parts.street
        town = parts.town
        attribution = pub.source == .googlePlaces ? RendezvousCopy.googleAttribution : nil
        mapsURL = Self.mapsURL(for: pub)
        self.serial = KeepsakeCopy.serial(serial)
    }

    /// Everything printed, in reading order; also what VoiceOver says for the proof.
    public var all: [String] {
        [label, name, street, town, attribution].compactMap { $0 } + [serial]
    }

    /// The words that go with the picture in the share sheet: the pub, its
    /// address and the map link, so a friend can find it without the app.
    public var shareText: String {
        let place = [name, [street, town].compactMap { $0 }.joined(separator: ", ")]
            .filter { !$0.isEmpty }.joined(separator: ", ")
        return [RendezvousCopy.shareLead(place), mapsURL?.absoluteString].compactMap { $0 }.joined(separator: "\n")
    }

    /// "12 The Shore, Leith, Edinburgh EH6 6QW" gives the first part as the
    /// street and the second as the town; the parts after it, and postcodes,
    /// are left off the card. An address of one part is the street alone.
    static func addressParts(_ address: String?) -> (street: String?, town: String?) {
        guard let address else { return (nil, nil) }
        let parts = address.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard let first = parts.first else { return (nil, nil) }
        guard parts.count > 1 else { return (first, nil) }
        // The town: the second part with its postcode words dropped, before
        // or after it ("Edinburgh EH6 6QW", "10115 Berlin").
        let town = parts[1].split(separator: " ").filter { !Self.looksLikePostcode(String($0)) }.joined(separator: " ")
        return (first, town.isEmpty ? nil : town)
    }

    /// A word with a digit in it ("EH6", "6QW", "10115"): a postcode or zip
    /// code, in the town's part of an address.
    private static func looksLikePostcode(_ word: String) -> Bool {
        word.contains(where: \.isNumber)
    }

    /// Google's pubs by their place ID in a Google Maps URL (no key, no
    /// charge: developers.google.com/maps/documentation/urls); Apple's by name
    /// and coordinate in an Apple Maps link, which opens Maps on an iPhone and
    /// the web elsewhere.
    static func mapsURL(for pub: Pub) -> URL? {
        let query = [pub.name, pub.address].compactMap { $0 }.joined(separator: ", ")
        switch pub.source {
        case .googlePlaces:
            var c = URLComponents(string: "https://www.google.com/maps/search/")!
            var items = [URLQueryItem(name: "api", value: "1"), URLQueryItem(name: "query", value: query)]
            if pub.id.hasPrefix("google:") {
                items.append(URLQueryItem(name: "query_place_id", value: String(pub.id.dropFirst("google:".count))))
            }
            c.queryItems = items
            return c.url
        case .appleMaps:
            var c = URLComponents(string: "https://maps.apple.com/")!
            c.queryItems = [
                URLQueryItem(name: "q", value: pub.name),
                URLQueryItem(name: "ll", value: String(format: "%.6f,%.6f", pub.coordinate.latitude, pub.coordinate.longitude)),
            ]
            return c.url
        }
    }
}

/// Every word of the Rendezvous card, in one place like `KeepsakeCopy`.
public enum RendezvousCopy {
    public static let label = "Rendezvous"
    public static let googleAttribution = "Google Maps"
    /// The button that makes one, on the plate's pub.
    public static let action = "Send a Rendezvous"
    public static let actionHint = "Shares a card naming this pub, with a map link, to friends you choose."
    /// Beside it in the plate's menu.
    public static let openInMaps = "Open in Maps"
    /// Under the card on the sheet.
    public static let note = "Names the pub and its street. Nothing about you."

    /// The share sheet's words before the link.
    public static func shareLead(_ place: String) -> String {
        "Rendezvous at \(place)."
    }

    /// Every fixed line and a sample of each made one, for the test that keeps them clean.
    public static var all: [String] {
        [label, googleAttribution, action, actionHint, openInMaps, note, shareLead("The Ship's Lantern, The Shore, Leith")]
    }
}
