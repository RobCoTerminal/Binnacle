import Foundation

// Crew: friends brought aboard by matching three words on both phones (the
// owner, 11 December 2026: "that's enough", at any hour, with no wait). The
// cryptography (X25519, HKDF, HMAC, ChaChaPoly) lives in the app with
// CryptoKit; this file holds what both phones must agree on: the labels fed
// to it, the words, the invite's form, the plaintexts that get sealed, and
// the rules for names.

/// The labels and lengths both phones use with CryptoKit, so two phones
/// derive the same keys, words and tags.
public enum HarbourCrypto {
    /// HKDF info for the pair key, followed by A's then B's public key; the
    /// salt is the slot's 16 bytes.
    public static let pairKeyInfo = Array("binnacle crew v1".utf8)
    /// HKDF info for the words' bytes, from the pair key. Take `PairingWords.byteCount` bytes.
    /// v2: the list was cleared of rhymes, so both phones must use the same one.
    public static let wordsInfo = Array("binnacle words v2".utf8)
    /// A tag is the first 16 bytes of HMAC-SHA256(pair key, `tagMessage`).
    public static let tagLength = 16
    /// An X25519 public key, bytes.
    public static let publicKeyLength = 32
    /// A bring-aboard slot, bytes.
    public static let slotLength = 16

    /// What a crew tag is the HMAC of: the label, the sender's public key and
    /// the night (noon local, `HarbourClock.tagNight`). The writer uses its
    /// own key; the reader the friend's. Tags change every noon, and readers
    /// ask only for the current night's.
    public static func tagMessage(senderKey: [UInt8], night: String) -> [UInt8] {
        var m = Array("binnacle tag v1".utf8)
        m.reserveCapacity(m.count + 2 + senderKey.count + night.utf8.count)
        m.append(0)
        m += senderKey
        m.append(0)
        m += night.utf8
        return m
    }

    /// HKDF's info for the pair key: `pairKeyInfo`, then the public key of
    /// the phone that showed the code or made the link (A), then the one that
    /// scanned it (B). Both phones put them in this order.
    public static func pairInfo(opener: [UInt8], asker: [UInt8]) -> [UInt8] {
        pairKeyInfo + opener + asker
    }

    /// What a crew note's sealed box authenticates besides its contents
    /// (ChaChaPoly's additional data): its own label, a zero byte and the
    /// tag it's filed under, so a box can't be replayed under another tag.
    public static func noteContext(tag: [UInt8]) -> [UInt8] {
        Array("binnacle note v1".utf8) + [0] + tag
    }

    /// The three sealed boxes of a bring-aboard exchange.
    public enum AboardPart: String, CaseIterable, Sendable {
        /// B's offered name, with B's key.
        case ask
        /// A's offered name and answer.
        case reply
        /// B's answer.
        case confirm
    }

    /// What a bring-aboard box authenticates: its label, a zero byte, the
    /// slot, a zero byte and the part, so a box can't be moved to another
    /// slot or passed off as another part of the exchange.
    public static func aboardContext(slot: [UInt8], part: AboardPart) -> [UInt8] {
        Array("binnacle aboard v1".utf8) + [0] + slot + [0] + Array(part.rawValue.utf8)
    }
}

// MARK: - The three words

/// The three words both phones show while bringing aboard ("GALE · OAR ·
/// TIDE"). They come from bytes the app derives from the pair key, one byte a
/// word from a fixed list of 256, so the same pair key shows the same words
/// on both phones, and a key someone else stepped in with shows different
/// ones (all three match by chance about once in 16.8 million). The list is
/// short, plain words of the sea, the shore and the country, read aloud on a
/// call for a link, so no two rhyme or sound alike in British, Scottish or
/// American speech (so not both dawn and swan, or hawk and loch), and none is
/// a drink. Changing it means a new `HarbourCrypto.wordsInfo`.
public enum PairingWords {
    public static let byteCount = 3

    public static let list: [String] = [
        "acorn", "agate", "alder", "anvil", "apple", "arch", "ash", "aspen",
        "aurora", "badger", "bank", "barge", "barn", "basin", "bay", "beach",
        "beacon", "bell", "birch", "bluff", "bothy", "bracken", "bramble", "breeze",
        "bridge", "brook", "bunting", "burrow", "cabin", "cairn", "calm", "candle",
        "canoe", "cape", "castle", "cedar", "chart", "chestnut", "cinder", "cliff",
        "cloud", "clover", "coast", "cobalt", "cobble", "comet", "compass", "conker",
        "copper", "coral", "cormorant", "cove", "crab", "croft", "curlew", "dawn",
        "deck", "delta", "dinghy", "dolphin", "dory", "dove", "drift", "dunlin",
        "dusk", "eagle", "east", "ebb", "eider", "ember", "estuary", "falcon",
        "fern", "ferry", "field", "finch", "firth", "flag", "flint", "float",
        "foam", "ford", "forest", "forge", "fox", "frost", "fulmar", "gale",
        "garden", "glen", "gloaming", "gorse", "granite", "grebe", "guillemot", "gull",
        "gust", "haddock", "halyard", "hamlet", "hare", "harp", "harrier", "harvest",
        "hatch", "hazel", "headland", "heather", "hedge", "helm", "holly", "icicle",
        "inlet", "iron", "island", "ivy", "jade", "jetty", "jib", "kayak",
        "kelp", "kestrel", "ketch", "kingfisher", "kite", "kittiwake", "knot", "lamp",
        "lantern", "lapwing", "lark", "lichen", "lighthouse", "lily", "limpet", "ling",
        "linnet", "lobster", "loch", "lugger", "lupin", "lynx", "mackerel", "magpie",
        "maple", "marble", "marsh", "mast", "meadow", "merlin", "meteor", "mill",
        "mist", "moon", "moss", "mussel", "myrtle", "narwhal", "nettle", "newt",
        "north", "oak", "oar", "ocean", "onyx", "opal", "orca", "orchid",
        "osprey", "otter", "owl", "oyster", "path", "pearl", "pebble", "pennant",
        "pier", "pilchard", "pilot", "pine", "plum", "pond", "poppy", "porpoise",
        "primrose", "prow", "puffin", "quartz", "raft", "rain", "raven", "razorbill",
        "reef", "rigging", "ripple", "river", "robin", "rope", "rowan", "rudder",
        "sage", "salmon", "sand", "scallop", "seal", "sextant", "shearwater", "shingle",
        "silver", "skua", "sky", "sleet", "sloop", "snow", "solstice", "south",
        "spruce", "squall", "squirrel", "stack", "star", "stile", "stone", "storm",
        "stream", "summit", "sun", "surf", "tempest", "thistle", "thunder", "tide",
        "tiller", "timber", "torch", "tower", "trout", "tug", "tundra", "turbot",
        "twilight", "valley", "village", "violet", "vole", "walrus", "warren", "wave",
        "west", "wharf", "whelk", "willow", "wisp", "wolf", "wood", "yarrow",
    ]

    /// The three words for these bytes (the first three are used), or nil if
    /// there are fewer than three.
    public static func words(from bytes: [UInt8]) -> [String]? {
        guard bytes.count >= byteCount else { return nil }
        return (0..<byteCount).map { list[Int(bytes[$0])] }
    }

    /// As both screens show them: "GALE · OAR · TIDE".
    public static func line(_ words: [String]) -> String {
        words.map { $0.uppercased() }.joined(separator: " · ")
    }

    /// As VoiceOver reads them: "Gale, oar, tide."
    public static func spoken(_ words: [String]) -> String {
        guard let first = words.first else { return "" }
        return ([first.prefix(1).uppercased() + first.dropFirst()] + words.dropFirst()).joined(separator: ", ") + "."
    }
}

// MARK: - The code and the link

/// What A's code or link carries: version 1, A's X25519 public key and a
/// random slot, and nothing else. In a link it rides after `#`, which never
/// reaches a server: `https://harbour.<domain>/aboard#v1.<key>.<slot>`.
public struct HarbourInvite: Hashable, Sendable {
    public let publicKey: [UInt8]
    public let slot: [UInt8]

    public init?(publicKey: [UInt8], slot: [UInt8]) {
        guard publicKey.count == HarbourCrypto.publicKeyLength, slot.count == HarbourCrypto.slotLength else { return nil }
        self.publicKey = publicKey
        self.slot = slot
    }

    /// "v1.<key>.<slot>", base64url: the code's whole content, and a link's fragment.
    public var fragment: String {
        "v1." + Base64URL.encode(publicKey) + "." + Base64URL.encode(slot)
    }

    /// Reads a code or a link's fragment (with or without the "#"). Anything
    /// else, or another version, is nil.
    public init?(fragment raw: String) {
        let s = raw.hasPrefix("#") ? raw.dropFirst() : Substring(raw)
        let parts = s.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0] == "v1",
              let key = Base64URL.decode(String(parts[1])), let slot = Base64URL.decode(String(parts[2])) else { return nil }
        self.init(publicKey: key, slot: slot)
    }

    /// The slot as the API's path carries it.
    public var slotID: String { Base64URL.encode(slot) }
}

// MARK: - Bringing aboard

/// One side's answer once the words have been compared.
public enum AboardAnswer: String, Codable, CaseIterable, Sendable {
    case bringAboard
    case notThem
}

/// Where a bring-aboard stands on one phone.
public enum AboardOutcome: Hashable, Sendable {
    case waiting
    /// Both tapped Bring aboard: each phone makes the other crew once it has
    /// seen the other's answer. At any hour, with no wait.
    case crew
    /// "Not them" on either phone, or the slot lapsed first.
    case ended
}

public enum BringAboard {
    /// The rule both phones follow: crew only when both people tapped Bring
    /// aboard after seeing the same three words; "Not them" on either side
    /// ends it on both.
    public static func outcome(mine: AboardAnswer?, theirs: AboardAnswer?, slotLapsed: Bool) -> AboardOutcome {
        if mine == .notThem || theirs == .notThem { return .ended }
        if mine == .bringAboard && theirs == .bringAboard { return .crew }
        return slotLapsed ? .ended : .waiting
    }

    /// Whether another friend can be brought aboard.
    public static func hasRoom(crew: Int) -> Bool { crew < HarbourRules.maxCrew }

    /// Seconds a slot lives: 5 minutes for a code, 15 for a link.
    public static func ttl(link: Bool) -> Int { link ? HarbourRules.linkLifetime : HarbourRules.codeLifetime }
}

/// The plaintext of a bring-aboard box: B's ask carries B's offered name; A's
/// reply carries A's offered name and answer; B's confirm carries B's answer.
/// Padded to `paddedSize` before sealing, so boxes don't tell names apart by length.
public struct AboardNote: Codable, Hashable, Sendable {
    public static let paddedSize = 128

    public var version: Int
    /// The name offered, once. Later changes are never sent.
    public var name: String?
    public var answer: AboardAnswer?

    public init(name: String? = nil, answer: AboardAnswer? = nil) {
        version = 1
        self.name = name
        self.answer = answer
    }

    enum CodingKeys: String, CodingKey {
        case version = "v", name = "n", answer = "a"
    }

    public func plaintext() -> [UInt8]? { HarbourPlaintext.pad(self, to: Self.paddedSize) }

    public init?(plaintext: [UInt8]) {
        guard let note = HarbourPlaintext.open(AboardNote.self, plaintext), note.version == 1 else { return nil }
        if let name = note.name, HarbourName.clean(name) != name { return nil }
        self = note
    }
}

// MARK: - Crew notes

/// What crew see of you, sealed for each of them: the state, the pub (its
/// Place ID, name and coordinate, to show and to steer for), the riding light
/// and Moving on as the times they lower, the night's end, and the callsign as
/// list indices. No name and nothing typed. Padded to 256 bytes.
///
/// The server serves a note only while your state is live, so the note needn't
/// say when the state lapses, and a renewal leaves it unchanged: seal and send
/// it again only when this value changes, or for new crew. The plaintext is
/// the same for every crew member, so make it once per write.
public struct CrewNote: Codable, Hashable, Sendable {
    public static let version = 1
    public static let paddedSize = 256
    /// A pub's name is cut to this many characters to keep within the padding.
    public static let pubNameLimit = 60
    /// A note is shown for at most this long after the look that brought it.
    /// Looks with crew come every 90–270 s, so only failed looks reach it;
    /// then the row reads "No word from the harbour", like the plate.
    public static let heardFor: TimeInterval = 600

    public var way: HarbourWay
    public var place: String
    public var pubName: String
    /// The pub's coordinate in 1e-5 degrees (about a metre).
    public var latitudeE5: Int
    public var longitudeE5: Int
    /// The writer's 06:00, seconds since 1970: the note means nothing after
    /// it, whatever the server does.
    public var expiresAt: Int
    public var ridingUntil: Int?
    public var movingOnUntil: Int?
    public var callsign: Callsign?

    enum CodingKeys: String, CodingKey {
        case v, way = "s", place = "p", pubName = "n", latitudeE5 = "la", longitudeE5 = "lo",
             expiresAt = "e", ridingUntil = "r", movingOnUntil = "m", callsign = "c"
    }

    public init(way: HarbourWay, pub: HarbourPub, expiresAt: Date, ridingUntil: Date?, movingOnUntil: Date?, callsign: Callsign?) {
        self.way = way
        place = pub.place
        pubName = HarbourPubName.clean(pub.name)
        latitudeE5 = Int((min(max(pub.coordinate.latitude, -90), 90) * 100_000).rounded())
        longitudeE5 = Int((min(max(pub.coordinate.longitude, -180), 180) * 100_000).rounded())
        self.expiresAt = HarbourClock.seconds(expiresAt)
        self.ridingUntil = ridingUntil.map(HarbourClock.seconds)
        self.movingOnUntil = movingOnUntil.map(HarbourClock.seconds)
        self.callsign = callsign
    }

    /// The note for your state at `now`, or nil while dark (crew who are
    /// dark have no note).
    public init?(_ me: HarbourSelf, callsign: Callsign?, now: Date, in zone: TimeZone) {
        let s = me.settled(at: now)
        guard let m = s.mooring else { return nil }
        self.init(way: m.way, pub: m.pub, expiresAt: HarbourClock.nightEnd(after: now, in: zone),
                  ridingUntil: s.ridingLight(at: now), movingOnUntil: s.movingOn(at: now), callsign: callsign)
    }

    /// Reads a note, refusing anything this build's phones wouldn't write: an
    /// unknown version, a place that isn't a Place ID, a coordinate off the
    /// map, or a pub name that isn't name-like (`HarbourPubName.isClean`), so
    /// a changed app can't pass free text or a phone number to crew.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func refuse(_ key: CodingKeys, _ why: String) -> DecodingError {
            DecodingError.dataCorruptedError(forKey: key, in: c, debugDescription: why)
        }
        guard try c.decode(Int.self, forKey: .v) == Self.version else { throw refuse(.v, "Unknown note version") }
        way = try c.decode(HarbourWay.self, forKey: .way)
        place = try c.decode(String.self, forKey: .place)
        guard HarbourAPI.isPlaceID(place) else { throw refuse(.place, "Not a Place ID") }
        pubName = try c.decode(String.self, forKey: .pubName)
        guard HarbourPubName.isClean(pubName) else { throw refuse(.pubName, "Not a pub's name") }
        latitudeE5 = try c.decode(Int.self, forKey: .latitudeE5)
        longitudeE5 = try c.decode(Int.self, forKey: .longitudeE5)
        guard abs(latitudeE5) <= 9_000_000 else { throw refuse(.latitudeE5, "Off the map") }
        guard abs(longitudeE5) <= 18_000_000 else { throw refuse(.longitudeE5, "Off the map") }
        expiresAt = try c.decode(Int.self, forKey: .expiresAt)
        ridingUntil = try c.decodeIfPresent(Int.self, forKey: .ridingUntil)
        movingOnUntil = try c.decodeIfPresent(Int.self, forKey: .movingOnUntil)
        // A callsign from lists this build doesn't know is left out, not fatal.
        callsign = try? c.decodeIfPresent(Callsign.self, forKey: .callsign)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(Self.version, forKey: .v)
        try c.encode(way, forKey: .way)
        try c.encode(place, forKey: .place)
        try c.encode(pubName, forKey: .pubName)
        try c.encode(latitudeE5, forKey: .latitudeE5)
        try c.encode(longitudeE5, forKey: .longitudeE5)
        try c.encode(expiresAt, forKey: .expiresAt)
        try c.encodeIfPresent(ridingUntil, forKey: .ridingUntil)
        try c.encodeIfPresent(movingOnUntil, forKey: .movingOnUntil)
        try c.encodeIfPresent(callsign, forKey: .callsign)
    }

    /// The bytes to seal: the note's JSON padded with spaces to 256. A pub
    /// name too long in bytes (non-Latin scripts) is cut by as many characters
    /// as it overshoots, at once, rather than one at a time. Nil only for a
    /// place that isn't a valid Place ID.
    public func plaintext() -> [UInt8]? {
        guard HarbourAPI.isPlaceID(place) else { return nil }
        var note = self
        while true {
            guard let json = HarbourPlaintext.json(note) else { return nil }
            if json.count <= Self.paddedSize { return HarbourPlaintext.pad(json, to: Self.paddedSize) }
            if note.pubName.isEmpty { return nil }
            // Drop characters from the end until at least the overshoot in
            // bytes is gone; one pass, and a second only if escaping surprises.
            var over = json.count - Self.paddedSize
            while over > 0, let last = note.pubName.last {
                over -= String(last).utf8.count
                note.pubName.removeLast()
            }
        }
    }

    /// Reads an opened box. Nil for anything that isn't a note this build reads.
    public init?(plaintext: [UInt8]) {
        guard let note = HarbourPlaintext.open(CrewNote.self, plaintext) else { return nil }
        self = note
    }

    /// The pub to steer for: its coordinate, never the friend's. The app
    /// looks the Place ID up itself and prefers what it finds
    /// (`pub(lookedUp:)`).
    public var pub: HarbourPub {
        HarbourPub(place: place, name: pubName,
                   coordinate: Coordinate(latitude: Double(latitudeE5) / 100_000, longitude: Double(longitudeE5) / 100_000))
    }

    /// The pub to show and steer for, given the app's own lookup of the note's
    /// Place ID: the looked-up name and coordinate when it found that place,
    /// the note's otherwise. A note can't steer anyone anywhere but the place
    /// its ID names, once the lookup has answered.
    public func pub(lookedUp: HarbourPub?) -> HarbourPub {
        guard let found = lookedUp, found.place == place else { return pub }
        return found
    }

    /// What a crew row shows at `now`, from a note a look brought at `heardAt`:
    /// "No word" once it's older than `heardFor`, and dark after the writer's
    /// 06:00.
    public func reading(at now: Date, heardAt: Date) -> CrewReading {
        guard now.timeIntervalSince(heardAt) <= Self.heardFor else { return .noWord }
        let t = HarbourClock.seconds(now)
        guard t < expiresAt else { return .dark }
        let riding = way == .anchored && (ridingUntil.map { t < $0 } ?? false)
        let movingOn = movingOnUntil.map { t < $0 } ?? false
        return .showing(way: way, pub: pub, riding: riding, movingOn: movingOn)
    }
}

/// A crew member's row. Dark reads the same as staying in.
public enum CrewReading: Hashable, Sendable {
    case dark
    case showing(way: HarbourWay, pub: HarbourPub, riding: Bool, movingOn: Bool)
    /// No look has answered for a while, so nothing is known.
    case noWord
}

/// Padding and reading the JSON plaintexts that get sealed.
enum HarbourPlaintext {
    static func json<T: Encodable>(_ value: T) -> [UInt8]? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try? Array(encoder.encode(value))
    }

    static func pad(_ bytes: [UInt8], to size: Int) -> [UInt8]? {
        guard bytes.count <= size else { return nil }
        return bytes + repeatElement(UInt8(ascii: " "), count: size - bytes.count)
    }

    static func pad<T: Encodable>(_ value: T, to size: Int) -> [UInt8]? {
        json(value).flatMap { pad($0, to: size) }
    }

    static func open<T: Decodable>(_ type: T.Type, _ bytes: [UInt8]) -> T? {
        try? JSONDecoder().decode(type, from: Data(bytes))
    }
}

// MARK: - Names

/// The name you offer new crew, and the labels you give them: 1 to 20
/// characters of letters (any script), spaces, hyphens, apostrophes and full
/// stops, in at most 90 bytes, with at most 4 combining marks on a letter. No
/// digits, so no phone numbers or handles; nothing else, so no links or
/// addresses; and no towers of accents. A name is offered once, sealed, and
/// the other side can relabel it, so it carries nothing later.
public enum HarbourName {
    public static let length = 1...20
    /// UTF-8 bytes: an offered name rides in a 128-byte box.
    public static let maxBytes = 90
    /// Combining marks on one character.
    public static let maxMarks = 4

    /// The name tidied (trimmed, runs of spaces made one), or nil if it isn't allowed.
    public static func clean(_ raw: String) -> String? {
        let words = raw.split(whereSeparator: { $0.isWhitespace })
        let name = words.joined(separator: " ")
        guard length.contains(name.count), name.utf8.count <= maxBytes else { return nil }
        for ch in name.unicodeScalars {
            switch ch {
            case " ", "-", "'", "\u{2019}", ".": continue
            default:
                guard ch.properties.isAlphabetic || ch.properties.generalCategory == .nonspacingMark
                        || ch.properties.generalCategory == .spacingMark else { return nil }
            }
        }
        guard name.unicodeScalars.contains(where: { $0.properties.isAlphabetic }),
              name.allSatisfy({ HarbourPubName.marks($0) <= maxMarks }) else { return nil }
        return name
    }
}

/// A pub's name as crew notes carry it: letters (any script), digits,
/// spaces and the punctuation pub names use (`& ' ’ . , - – ( ) !`), at most
/// 60 characters, 4 digits and 4 combining marks on a letter. Names come from
/// the map, so the writer cleans them to this and the reader refuses anything
/// else: no phone number, email address or web address with its slashes can
/// ride in one. A few plain words still could, so the app shows the name and
/// steers for the coordinate from its own lookup of the Place ID
/// (`CrewNote.pub(lookedUp:)`) once it has one.
public enum HarbourPubName {
    public static let maxDigits = 4

    static func allowed(_ u: Unicode.Scalar) -> Bool {
        switch u {
        case " ", "&", "'", "\u{2019}", ".", ",", "-", "\u{2013}", "(", ")", "!": return true
        default:
            let p = u.properties
            return p.isAlphabetic || p.generalCategory == .decimalNumber
                || p.generalCategory == .nonspacingMark || p.generalCategory == .spacingMark
        }
    }

    /// Combining marks on one character.
    static func marks(_ ch: Character) -> Int {
        ch.unicodeScalars.reduce(0) { n, u in
            let c = u.properties.generalCategory
            return n + (c == .nonspacingMark || c == .enclosingMark ? 1 : 0)
        }
    }

    /// The map's name made fit to carry: other characters dropped, spaces
    /// tidied, digits past the fourth dropped, marks past the fourth on a
    /// letter dropped, cut to 60 characters. Possibly empty.
    public static func clean(_ raw: String) -> String {
        var out = ""
        var digits = 0
        var space = false
        for ch in raw {
            if ch.isWhitespace {
                space = !out.isEmpty
                continue
            }
            var kept = String.UnicodeScalarView()
            var markCount = 0
            for u in ch.unicodeScalars where allowed(u) {
                let c = u.properties.generalCategory
                if c == .decimalNumber {
                    guard digits < maxDigits else { continue }
                    digits += 1
                }
                if c == .nonspacingMark || c == .enclosingMark {
                    guard markCount < HarbourName.maxMarks else { continue }
                    markCount += 1
                }
                kept.append(u)
            }
            guard !kept.isEmpty else { continue }
            if space { out += " " }
            space = false
            out += String(kept)
        }
        return String(out.prefix(CrewNote.pubNameLimit))
    }

    /// Whether a name read from a note is one this build would write: allowed
    /// characters only, within the limits. Empty is allowed (a map name of
    /// nothing but emoji, say); the app shows its own lookup then.
    public static func isClean(_ name: String) -> Bool {
        guard name.count <= CrewNote.pubNameLimit, name.unicodeScalars.allSatisfy(allowed) else { return false }
        let digits = name.unicodeScalars.filter { $0.properties.generalCategory == .decimalNumber }.count
        return digits <= maxDigits && name.allSatisfy { marks($0) <= HarbourName.maxMarks }
    }
}
