import Foundation

// The callsign: opt-in, offered each night, redrawn at will, or kept from night
// to night (the owner, 11 December 2026: "You can change your name or choose
// to keep the same one going on"). It's a qualifier and a name from two
// curated lists, so nobody can type one and strangers never see free text.
// It's drawn at random, never from a key, so it says nothing about who you
// are. It travels only to crew, inside the sealed note, as the list version
// and two indices; strangers see it only on your stand view, in the room.
//
// The lists are seabirds and the Northern Isles' names for them, ships'
// gear, the sea and its weather, colours, and Scotland's islands and sea
// areas. They hold no digits, drink, bodies, nationalities or insults, and
// left out words with a second meaning in English or Scots slang (a drink, a
// body part, a sexual or drug sense, an insult such as "gannet", a weapon, a
// rank), whisky islands, and given names. A person reads them again before
// release.

/// A callsign, such as "Grey Fulmar". Stored as the lists' version and two
/// indices; the words come from the lists of that version.
public struct Callsign: Hashable, Sendable {
    /// Bumped whenever either list changes, so an old pair of indices is never
    /// read against new words. 2: "Gannet" (British slang for a greedy eater)
    /// became "Grebe".
    public static let listVersion = 2

    /// 64 qualifiers.
    public static let qualifiers: [String] = [
        // Colours, stones and metals
        "Grey", "Silver", "Slate", "Cobalt", "Indigo", "Azure", "Sable", "Russet",
        "Bracken", "Granite", "Flint", "Steel", "Bronze", "Ochre", "Umber", "Sepia",
        // Wind and weather
        "Northern", "Easterly", "Westerly", "Southerly", "Leeward", "Windward", "Seaward", "Offshore",
        "Inshore", "Gusty", "Squally", "Breezy", "Brisk", "Wintry", "Starry", "Moonlit",
        // Bearing
        "Steady", "Canny", "Douce", "Braw", "Trusty", "Hardy", "Watchful", "Patient",
        "Quiet", "Nimble", "Swift", "Keen", "Bold", "Steadfast", "Couthy", "Blithe",
        // Islands and sea areas
        "Cromarty", "Malin", "Rockall", "Hebrides", "Pentland", "Solway", "Minch", "Noss",
        "Hirta", "Fetlar", "Unst", "Stroma", "Sula", "Hoy", "Staffa", "Tiree",
    ]

    /// 64 names.
    public static let names: [String] = [
        // Seabirds, with Shetland and Orkney names
        "Fulmar", "Maalie", "Grebe", "Solan", "Puffin", "Kittiwake", "Guillemot", "Tystie",
        "Razorbill", "Auk", "Bonxie", "Skua", "Tern", "Tirrick", "Petrel", "Alamootie",
        "Shearwater", "Eider", "Dunter", "Diver", "Cormorant", "Scart", "Merganser", "Scoter",
        "Smew", "Shelduck", "Wigeon", "Erne", "Osprey", "Merlin", "Sandpiper", "Pipit",
        // Shore birds
        "Curlew", "Whaup", "Whimbrel", "Shalder", "Plover", "Lapwing", "Dunlin", "Sanderling",
        "Turnstone", "Knot", "Godwit", "Phalarope", "Stint", "Bunting", "Corncrake", "Ruff",
        // Ships' gear and seamarks
        "Halyard", "Bowline", "Topsail", "Mizzen", "Spinnaker", "Tiller", "Rudder", "Lanyard",
        "Pennant", "Burgee", "Beacon", "Skerry", "Fathom", "Davit", "Hawser", "Cleat",
    ]

    /// How many callsigns there are: 64 × 64.
    public static var count: Int { qualifiers.count * names.count }

    public let version: Int
    public let qualifier: Int
    public let name: Int

    /// Nil unless the version is this build's and both indices are in range.
    public init?(version: Int = Callsign.listVersion, qualifier: Int, name: Int) {
        guard version == Self.listVersion, Self.qualifiers.indices.contains(qualifier), Self.names.indices.contains(name) else { return nil }
        self.version = version
        self.qualifier = qualifier
        self.name = name
    }

    /// The callsign at `index` in 0 ..< `count`, qualifier-major.
    init(index: Int) {
        version = Self.listVersion
        qualifier = index / Self.names.count
        name = index % Self.names.count
    }

    var index: Int { qualifier * Self.names.count + name }

    /// "Grey Fulmar".
    public var text: String { Self.qualifiers[qualifier] + " " + Self.names[name] }

    /// A callsign at random.
    public static func draw<R: RandomNumberGenerator>(using rng: inout R) -> Callsign {
        Callsign(index: Int.random(in: 0..<count, using: &rng))
    }

    /// The same callsign every time for the same seed: for the demo and tests.
    public static func draw(seed: UInt64) -> Callsign {
        var rng = SeededRandom(seed: seed)
        return draw(using: &rng)
    }

    /// Another callsign at random, never this one: "New callsign".
    public func redrawn<R: RandomNumberGenerator>(using rng: inout R) -> Callsign {
        var i = Int.random(in: 0..<(Self.count - 1), using: &rng)
        if i >= index { i += 1 }
        return Callsign(index: i)
    }
}

/// On the wire, inside a sealed note: `[version, qualifier, name]`. A
/// callsign from lists this build doesn't know doesn't decode.
extension Callsign: Codable {
    public init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        let v = try c.decode(Int.self), q = try c.decode(Int.self), n = try c.decode(Int.self)
        guard c.isAtEnd, let callsign = Callsign(version: v, qualifier: q, name: n) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unknown callsign \(v).\(q).\(n)"))
        }
        self = callsign
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.unkeyedContainer()
        try c.encode(version)
        try c.encode(qualifier)
        try c.encode(name)
    }
}

/// Settings → Harbour → Callsign.
public enum CallsignSetting: String, Codable, CaseIterable, Sendable {
    /// No callsign (where everyone starts).
    case off
    /// A new one the first time it's needed after 06:00.
    case newEachNight
    /// The same one past 06:00, until you draw another or turn it off.
    case kept
}

/// The phone's callsign and its setting, saved between launches.
public struct CallsignLog: Codable, Hashable, Sendable {
    public private(set) var setting: CallsignSetting
    public private(set) var callsign: Callsign?
    /// The 06:00 that ends the night the callsign was drawn or last kept for
    /// (`HarbourClock.nightEnd`). Stored as a time so that reading the
    /// callsign, which the stand view may do every frame, is one comparison.
    public private(set) var until: Date?

    public init(setting: CallsignSetting = .off, callsign: Callsign? = nil, until: Date? = nil) {
        self.setting = setting
        self.callsign = setting == .off ? nil : callsign
        self.until = setting == .off ? nil : until
    }

    /// The callsign at `now` without drawing: nil while off, and nil for
    /// "New each night" once the night it was drawn for has ended. A
    /// comparison only.
    public func current(at now: Date) -> Callsign? {
        switch setting {
        case .off: return nil
        case .kept: return callsign
        case .newEachNight:
            guard let until, now < until else { return nil }
            return callsign
        }
    }

    /// Tonight's callsign, drawing one the first time it's needed in a night
    /// (on showing yourself, or opening the sheet). Nil while off.
    public mutating func tonight<R: RandomNumberGenerator>(now: Date, in zone: TimeZone, using rng: inout R) -> Callsign? {
        guard setting != .off else { return nil }
        if let c = current(at: now) { return c }
        let c = Callsign.draw(using: &rng)
        callsign = c
        until = HarbourClock.nightEnd(after: now, in: zone)
        return c
    }

    /// "New callsign": another at random, at any time. Nil while off.
    @discardableResult
    public mutating func redraw<R: RandomNumberGenerator>(now: Date, in zone: TimeZone, using rng: inout R) -> Callsign? {
        guard setting != .off else { return nil }
        let c = callsign?.redrawn(using: &rng) ?? Callsign.draw(using: &rng)
        callsign = c
        until = HarbourClock.nightEnd(after: now, in: zone)
        return c
    }

    /// Changes the setting. Off forgets the callsign. Otherwise the one shown
    /// tonight stays for tonight (Kept carries it on from there), and with
    /// none shown, one is drawn on first need.
    public mutating func set(_ newSetting: CallsignSetting, now: Date, in zone: TimeZone) {
        let shown = current(at: now)
        setting = newSetting
        guard newSetting != .off, let shown else {
            callsign = nil
            until = nil
            return
        }
        callsign = shown
        until = HarbourClock.nightEnd(after: now, in: zone)
    }

    /// Custom decoding so a callsign from lists this build doesn't know is
    /// dropped (and redrawn on need) rather than failing the whole log.
    enum CodingKeys: String, CodingKey { case setting, callsign, until }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let setting = (try? c.decode(CallsignSetting.self, forKey: .setting)) ?? .off
        self.init(setting: setting,
                  callsign: try? c.decodeIfPresent(Callsign.self, forKey: .callsign),
                  until: try? c.decodeIfPresent(Date.self, forKey: .until))
    }
}
