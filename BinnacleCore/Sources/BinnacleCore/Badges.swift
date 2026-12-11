import Foundation

/// Pins are earned for places and passages. None of them counts drinks,
/// and none can be earned in the daytime or past the second pub of a night,
/// because they are worked out from `Logbook.countedEntries`.
public enum BadgeID: String, Codable, CaseIterable, Hashable, Identifiable, Sendable {
    public var id: String { rawValue }

    case firstWatch
    case chartedWaters
    case admiraltyChart
    case shoreLeave
    case longHaul
    case boxingTheCompass
    case allWeathers
    case crossingTheLine
    case northernWaters
    case scapaFlow
    case sixtyNorth
    case blueNose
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
}

public enum BadgeCatalog {
    public static let all: [BadgeDefinition] = [
        .init(id: .firstWatch, title: "First Watch", citation: "Entered a first pub in the log.", isSealed: false,
              emblem: "a ship's bell under a crescent moon"),
        .init(id: .chartedWaters, title: "Charted Waters", citation: "Ten different pubs, one bearing at a time.", isSealed: false,
              emblem: "a pair of chart dividers"),
        .init(id: .admiraltyChart, title: "Admiralty Chart", citation: "Fifty different pubs in the log.", isSealed: false,
              emblem: "a chart on its rollers, with a compass rose and rhumb lines"),
        .init(id: .shoreLeave, title: "Shore Leave", citation: "A pub fifty kilometres or more from home port.", isSealed: false,
              emblem: "a quayside bollard with a line made fast"),
        .init(id: .longHaul, title: "Long Haul", citation: "The nearest pub was three kilometres off, and the passage was made on foot.", isSealed: true,
              emblem: "a capstan with its bars shipped"),
        .init(id: .boxingTheCompass, title: "Boxing the Compass", citation: "Pubs to the north, east, south and west of home port.", isSealed: true,
              emblem: "an eight-point compass rose"),
        .init(id: .allWeathers, title: "All Weathers", citation: "A pub logged in every season of the year.", isSealed: true,
              emblem: "a sou'wester in the rain"),
        .init(id: .crossingTheLine, title: "Crossing the Line", citation: "A pub in a second country.", isSealed: true,
              emblem: "a trident over a double rule"),
        .init(id: .northernWaters, title: "Northern Waters", citation: "A pub in Scotland.", isSealed: true,
              emblem: "a saltire"),
        .init(id: .scapaFlow, title: "Scapa Flow", citation: "A pub in Orkney, where the fleet once lay.", isSealed: true,
              emblem: "the Old Man of Hoy, a sea stack"),
        .init(id: .sixtyNorth, title: "Sixty North", citation: "A pub north of the sixtieth parallel.", isSealed: true,
              emblem: "a lighthouse on its rock, the sixtieth parallel behind it"),
        .init(id: .blueNose, title: "Blue Nose", citation: "A pub north of the Arctic Circle.", isSealed: true,
              emblem: "an ice crystal"),
    ]

    /// What the wax of sealed orders is pressed with.
    public static let sealEmblem = "a binnacle pressed into red wax"

    public static func definition(_ id: BadgeID) -> BadgeDefinition {
        all.first { $0.id == id }!
    }
}

public enum BadgeEvaluator {
    static let longHaulDistance = 3_000.0
    static let shoreLeaveDistance = 50_000.0
    static let compassBoxDistance = 1_000.0
    static let arcticCircle = 66.5634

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
        var pubs = Set<String>()
        var countries = Set<String>()
        var quarters = Set<Int>()
        var seasons = Set<Int>()
        var home: Coordinate?

        for entry in logbook.countedEntries {
            func award(_ id: BadgeID) {
                if earned[id] == nil { earned[id] = EarnedBadge(id: id, date: entry.date, pubName: entry.pubName) }
            }

            let port = home ?? entry.coordinate
            home = port
            pubs.insert(entry.pubID)

            award(.firstWatch)
            if pubs.count >= 10 { award(.chartedWaters) }
            if pubs.count >= 50 { award(.admiraltyChart) }

            let fromHome = Geo.distance(from: port, to: entry.coordinate)
            if fromHome >= shoreLeaveDistance { award(.shoreLeave) }
            if fromHome >= compassBoxDistance {
                quarters.insert(Geo.quarter(of: Geo.bearing(from: port, to: entry.coordinate)))
                if quarters.count == 4 { award(.boxingTheCompass) }
            }

            if (entry.setOffDistance ?? 0) >= longHaulDistance { award(.longHaul) }

            seasons.insert(season(of: entry))
            if seasons.count == 4 { award(.allWeathers) }

            if let code = entry.countryCode?.uppercased(), !code.isEmpty {
                countries.insert(code)
                if countries.count >= 2 { award(.crossingTheLine) }
            }
            if entry.region?.caseInsensitiveCompare("Scotland") == .orderedSame { award(.northernWaters) }
            if isInOrkney(entry.coordinate) { award(.scapaFlow) }
            if entry.coordinate.latitude >= 60 { award(.sixtyNorth) }
            if entry.coordinate.latitude >= arcticCircle { award(.blueNose) }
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
