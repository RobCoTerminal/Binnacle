import Foundation

/// Pins are earned for places, passages and years in the log. None of them
/// counts drinks, and none can be earned in the daytime or past the second
/// pub of a night, because they are worked out from `Logbook.countedEntries`.
/// The raw values aren't stored anywhere (pins are worked out afresh from the
/// log), so a case can be renamed freely before release.
public enum BadgeID: String, Codable, CaseIterable, Hashable, Identifiable, Sendable {
    public var id: String { rawValue }

    case firstWatch
    case chartedWaters
    case oldHand
    case shoreLeave
    case overland
    case boxingTheCompass
    case allWeathers
    case courtesyFlag
    case northernWaters
    case scapaFlow
    case sixtyNorth
    case arcticCircle
}

public struct BadgeDefinition: Hashable, Identifiable, Sendable {
    public let id: BadgeID
    public let title: String
    /// What it was awarded for, written like a citation.
    public let citation: String
    /// Sealed orders: the pin stays a secret until it's earned.
    public let isSealed: Bool
    /// What's struck on the pin, in words, for VoiceOver: "a ship's bell
    /// under a crescent moon". The picture is a stand-in until the engraver's.
    public let emblem: String
}

public struct EarnedBadge: Codable, Hashable, Sendable {
    public let id: BadgeID
    public let date: Date
    public let pubName: String
    /// Where the pub that earned it came from, so a card that names the pub
    /// carries Google's credit when it's Google's (`docs/google.md`). Taken
    /// from the log entry's pub ID (`Pub.Source(pubID:)`).
    public let pubSource: Pub.Source

    public init(id: BadgeID, date: Date, pubName: String, pubSource: Pub.Source = .appleMaps) {
        self.id = id
        self.date = date
        self.pubName = pubName
        self.pubSource = pubSource
    }

    private enum CodingKeys: String, CodingKey { case id, date, pubName, pubSource }

    /// Pins are worked out afresh from the log at each launch, so none is
    /// stored today; a pin saved before the source was kept reads as Apple's,
    /// the only source of the logs made before Google's (17 December 2026).
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(BadgeID.self, forKey: .id)
        date = try c.decode(Date.self, forKey: .date)
        pubName = try c.decode(String.self, forKey: .pubName)
        pubSource = try c.decodeIfPresent(Pub.Source.self, forKey: .pubSource) ?? .appleMaps
    }
}

public enum BadgeCatalog {
    public static let all: [BadgeDefinition] = [
        .init(id: .firstWatch, title: "First Watch", citation: "Entered a first pub in the log.", isSealed: false,
              emblem: "a ship's bell under a crescent moon"),
        .init(id: .chartedWaters, title: "Charted Waters", citation: "Pubs in five different towns.", isSealed: false,
              emblem: "a pair of chart dividers"),
        .init(id: .oldHand, title: "Old Hand", citation: "Five years since the first entry.", isSealed: false,
              emblem: "a sextant"),
        .init(id: .shoreLeave, title: "Shore Leave", citation: "A pub fifty kilometres or more from home port.", isSealed: false,
              emblem: "a quayside bollard with a line made fast"),
        .init(id: .overland, title: "Overland", citation: "Three kilometres to the nearest pub, and you walked.", isSealed: true,
              emblem: "a cairn beside a hill path"),
        .init(id: .boxingTheCompass, title: "Boxing the Compass", citation: "Pubs to the north, east, south and west of home port.", isSealed: true,
              emblem: "an eight-point compass rose"),
        .init(id: .allWeathers, title: "All Weathers", citation: "A pub logged in every season of the year.", isSealed: true,
              emblem: "a sou'wester in the rain"),
        .init(id: .courtesyFlag, title: "Courtesy Flag", citation: "A pub in a second country.", isSealed: true,
              emblem: "a small flag flown under a spreader"),
        .init(id: .northernWaters, title: "Northern Waters", citation: "A pub in Scotland.", isSealed: true,
              emblem: "a saltire"),
        .init(id: .scapaFlow, title: "Scapa Flow", citation: "A pub in Orkney, where the fleet once lay.", isSealed: true,
              emblem: "the Old Man of Hoy, a sea stack"),
        .init(id: .sixtyNorth, title: "Sixty North", citation: "A pub north of the sixtieth parallel.", isSealed: true,
              emblem: "a lighthouse on its rock, the sixtieth parallel behind it"),
        .init(id: .arcticCircle, title: "Arctic Circle", citation: "A pub north of the Arctic Circle.", isSealed: true,
              emblem: "an ice crystal"),
    ]

    /// What the wax of sealed orders is pressed with.
    public static let sealEmblem = "a binnacle pressed into red wax"

    public static func definition(_ id: BadgeID) -> BadgeDefinition {
        all.first { $0.id == id }!
    }
}

public enum BadgeEvaluator {
    static let overlandDistance = 3_000.0
    static let shoreLeaveDistance = 50_000.0
    static let compassBoxDistance = 1_000.0
    static let arcticCircleLatitude = 66.5634
    /// Charted Waters: pubs in this many different towns.
    static let chartedWatersTowns = 5
    /// Old Hand: this many years since the first entry.
    static let oldHandYears = 5

    /// The town an entry was made in, for Charted Waters: its locality, with
    /// case and surrounding spaces ignored, and its country, so Perth in
    /// Scotland and Perth in Australia are two towns. The app stores the
    /// map's locality for the pub or, where the map names none, its district
    /// or county (`PlaceLookup` in the app), so a pub out in the country
    /// counts its county as its town, once. An entry with no locality at all
    /// (reverse geocoding found nothing, or failed) names no town and doesn't
    /// count.
    static func town(of entry: LogEntry) -> String? {
        guard let locality = entry.locality?.trimmingCharacters(in: .whitespacesAndNewlines), !locality.isEmpty else { return nil }
        return (entry.countryCode?.uppercased() ?? "") + "|" + locality.lowercased()
    }

    /// The night Old Hand falls due: the fifth anniversary of the night of
    /// the first counted entry, counted in nights as the log counts them
    /// (01:30 on Saturday is Friday night), each in its own entry's time
    /// zone. A first night of 29 February falls due on 1 March, as no year
    /// five on is a leap year: five full years have passed by then.
    static func oldHandNight(after first: LogEntry) -> NightDate {
        let night = ServiceRules.night(of: first.date, in: first.timeZone)
        if night.month == 2 && night.day == 29 { return NightDate(year: night.year + oldHandYears, month: 3, day: 1) }
        return NightDate(year: night.year + oldHandYears, month: night.month, day: night.day)
    }

    /// Orkney's islands, roughly. Starts north of Stroma and Dunnet Head so
    /// the Caithness coast doesn't count.
    static func isInOrkney(_ c: Coordinate) -> Bool {
        (58.69...59.42).contains(c.latitude) && (-3.50 ... -2.35).contains(c.longitude)
    }

    /// Meteorological seasons, flipped south of the equator. 0 winter … 3 autumn.
    static func season(of entry: LogEntry) -> Int {
        let month = ServiceRules.calendar(in: entry.timeZone).component(.month, from: entry.date)
        let northern = (month % 12) / 3 // Dec–Feb 0, Mar–May 1, Jun–Aug 2, Sep–Nov 3
        return entry.coordinate.latitude >= 0 ? northern : (northern + 2) % 4
    }

    /// Works through the counted entries in order and notes when each pin was first earned.
    public static func evaluate(_ logbook: Logbook) -> [BadgeID: EarnedBadge] {
        var earned: [BadgeID: EarnedBadge] = [:]
        var towns = Set<String>()
        var countries = Set<String>()
        var quarters = Set<Int>()
        var seasons = Set<Int>()
        var home: Coordinate?
        var oldHandDue: NightDate?

        for entry in logbook.countedEntries {
            func award(_ id: BadgeID) {
                if earned[id] == nil {
                    earned[id] = EarnedBadge(id: id, date: entry.date, pubName: entry.pubName, pubSource: Pub.Source(pubID: entry.pubID))
                }
            }

            let port = home ?? entry.coordinate
            home = port

            award(.firstWatch)
            if let town = town(of: entry) {
                towns.insert(town)
                if towns.count >= chartedWatersTowns { award(.chartedWaters) }
            }
            let due = oldHandDue ?? oldHandNight(after: entry)
            oldHandDue = due
            if ServiceRules.night(of: entry.date, in: entry.timeZone) >= due { award(.oldHand) }

            let fromHome = Geo.distance(from: port, to: entry.coordinate)
            if fromHome >= shoreLeaveDistance { award(.shoreLeave) }
            if fromHome >= compassBoxDistance {
                quarters.insert(Geo.quarter(of: Geo.bearing(from: port, to: entry.coordinate)))
                if quarters.count == 4 { award(.boxingTheCompass) }
            }

            if (entry.setOffDistance ?? 0) >= overlandDistance { award(.overland) }

            seasons.insert(season(of: entry))
            if seasons.count == 4 { award(.allWeathers) }

            if let code = entry.countryCode?.uppercased(), !code.isEmpty {
                countries.insert(code)
                if countries.count >= 2 { award(.courtesyFlag) }
            }
            if entry.region?.caseInsensitiveCompare("Scotland") == .orderedSame { award(.northernWaters) }
            if isInOrkney(entry.coordinate) { award(.scapaFlow) }
            if entry.coordinate.latitude >= 60 { award(.sixtyNorth) }
            if entry.coordinate.latitude >= arcticCircleLatitude { award(.arcticCircle) }
        }
        return earned
    }

    /// Pins earned by `after` that `before` didn't have, in catalogue order.
    public static func newlyEarned(before: Logbook, after: Logbook) -> [EarnedBadge] {
        let old = evaluate(before)
        let new = evaluate(after)
        return BadgeCatalog.all.compactMap { old[$0.id] == nil ? new[$0.id] : nil }
    }
}
