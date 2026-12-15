import Foundation

/// One arrival at a pub. The log records places and times, never drinks.
public struct LogEntry: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var pubID: String
    public var pubName: String
    public var coordinate: Coordinate
    public var date: Date
    /// The time zone at the pub, so "evening" and "season" mean what they meant there.
    public var timeZoneIdentifier: String
    public var countryCode: String?
    /// First-level region in English, e.g. "Scotland".
    public var region: String?
    public var locality: String?
    /// How far off the pub was when the compass first took its bearing, metres.
    public var setOffDistance: Double?

    public init(
        id: UUID = UUID(),
        pubID: String,
        pubName: String,
        coordinate: Coordinate,
        date: Date,
        timeZoneIdentifier: String,
        countryCode: String? = nil,
        region: String? = nil,
        locality: String? = nil,
        setOffDistance: Double? = nil
    ) {
        self.id = id
        self.pubID = pubID
        self.pubName = pubName
        self.coordinate = coordinate
        self.date = date
        self.timeZoneIdentifier = timeZoneIdentifier
        self.countryCode = countryCode
        self.region = region
        self.locality = locality
        self.setOffDistance = setOffDistance
    }

    public var timeZone: TimeZone { TimeZone(identifier: timeZoneIdentifier) ?? .current }
}

/// The logbook's defaults: choices made along the way, which the owner can
/// change (CLAUDE.md). Kept in one place so they are easy to read and to test.
public enum ServiceRules {
    /// Visits before this hour go in the log but earn nothing.
    public static let eveningStartHour = 17
    /// A night runs until this hour the next morning.
    public static let nightEndHour = 6
    /// Only the first pubs of a night count toward rank and pins.
    public static let countedPubsPerNight = 2
    /// You have to be this close to log an arrival, metres.
    public static let arrivalRadius = 60.0
    /// A fix any less certain than this can't say you're at the door, metres.
    public static let arrivalAccuracy = 65.0
    /// How far a fix must put you from the pub you arrived at before the
    /// compass screen gives the arrival room back to the dial, metres: twice
    /// `arrivalRadius`, so a fix that wanders at the door doesn't open and
    /// shut it (a default).
    public static let arrivalRoomRadius = 2 * arrivalRadius   // 120 m
    /// A fix older than this when it arrives says where the phone was, not
    /// where it is (Core Location often hands over a cached one first), seconds.
    public static let freshFixAge: TimeInterval = 10

    /// Whether a fix taken at `takenAt`, arriving at `now`, says where you are.
    public static func isFresh(fixTakenAt takenAt: Date, now: Date) -> Bool {
        now.timeIntervalSince(takenAt) <= freshFixAge
    }

    /// Whether a fix `age` seconds old when it arrives is taken as where you
    /// are, to survey and pick from. With Precise Location on, only a fresh
    /// one: a stale one is a cached fix, and a fresh one follows within
    /// seconds. With it off (`reducedAccuracy`), fixes are approximate and
    /// come only now and then, so any is taken, as it's all there will be for
    /// a while. Logging an arrival still needs a fresh one (`arrival`), and
    /// an approximate fix shouldn't pass its accuracy gate anyway: Apple puts
    /// it usually 1–20 km from where you are (unchecked on a phone).
    public static func acceptsFix(age: TimeInterval, reducedAccuracy: Bool) -> Bool {
        reducedAccuracy || age <= freshFixAge
    }

    /// The pub you're standing at, if the fix is good enough to say so: a
    /// fresh fix (`isFresh`) taken since the compass was opened, and certain
    /// to `arrivalAccuracy`. Always the straight line: neither the passage
    /// nor where the needle points plays any part.
    public static func arrival(in bearings: [Bearing], accuracy: Double?, fresh: Bool) -> Bearing? {
        guard fresh, let accuracy, accuracy >= 0, accuracy <= arrivalAccuracy else { return nil }
        return bearings
            .filter { $0.distance <= arrivalRadius }
            .min { $0.distance < $1.distance }
    }

    /// Whether the arrival room stays open for the pub you arrived at
    /// (`pubID`). A fresh fix lets it go once it finds that pub gone from the
    /// bearings, or puts it farther than `arrivalRoomRadius`: a fix certain to
    /// `arrivalAccuracy` by its distance alone, a less certain one (indoors,
    /// say) only once its whole circle of accuracy lies past that radius. A
    /// stale fix never closes it, and another pub nearby doesn't keep it. The
    /// straight line, as `arrival` is (a default).
    public static func keepsArrivalRoom(for pubID: String, in bearings: [Bearing], accuracy: Double?, fresh: Bool) -> Bool {
        guard fresh, let accuracy, accuracy >= 0 else { return true }
        guard let held = bearings.first(where: { $0.pub.id == pubID }) else { return false }
        let nearest = accuracy <= arrivalAccuracy ? held.distance : held.distance - accuracy
        return nearest <= arrivalRoomRadius
    }

    public static func calendar(in timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    public static func isEvening(_ date: Date, in timeZone: TimeZone) -> Bool {
        let hour = calendar(in: timeZone).component(.hour, from: date)
        return hour >= eveningStartHour || hour < nightEndHour
    }

    /// The night a moment belongs to: 01:30 on Saturday is Friday night.
    public static func night(of date: Date, in timeZone: TimeZone) -> NightDate {
        let shifted = date.addingTimeInterval(-Double(nightEndHour) * 3600)
        let parts = calendar(in: timeZone).dateComponents([.year, .month, .day], from: shifted)
        return NightDate(year: parts.year ?? 0, month: parts.month ?? 0, day: parts.day ?? 0)
    }

    /// Identifies the night a moment belongs to: 01:30 on Saturday is Friday night.
    public static func nightKey(_ date: Date, in timeZone: TimeZone) -> String {
        night(of: date, in: timeZone).key
    }
}

/// A night, named by the day it began on, in the time zone it was spent in.
/// Nights compare by that day.
public struct NightDate: Hashable, Comparable, Sendable {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public static func < (a: NightDate, b: NightDate) -> Bool {
        (a.year, a.month, a.day) < (b.year, b.month, b.day)
    }

    /// "2026-12-11", the logbook's key for the night.
    public var key: String { String(format: "%04d-%02d-%02d", year, month, day) }
}

public struct Logbook: Codable, Hashable, Sendable {
    public var entries: [LogEntry]
    public var commissionedOn: Date
    /// Engraved on the bezel. Every compass has its own.
    public var serialNumber: Int

    public init(entries: [LogEntry] = [], commissionedOn: Date = Date(), serialNumber: Int = Int.random(in: 1...9_999)) {
        self.entries = entries.sorted { $0.date < $1.date }
        self.commissionedOn = commissionedOn
        self.serialNumber = serialNumber
    }

    public mutating func append(_ entry: LogEntry) {
        entries.append(entry)
        entries.sort { $0.date < $1.date }
    }

    /// Entries that count toward rank and pins: evening visits, at most two
    /// different pubs a night.
    public var countedEntries: [LogEntry] {
        var perNight: [String: Set<String>] = [:]
        var counted: [LogEntry] = []
        for entry in entries {
            let zone = entry.timeZone
            guard ServiceRules.isEvening(entry.date, in: zone) else { continue }
            let night = ServiceRules.nightKey(entry.date, in: zone)
            var pubs = perNight[night, default: []]
            guard !pubs.contains(entry.pubID), pubs.count < ServiceRules.countedPubsPerNight else { continue }
            pubs.insert(entry.pubID)
            perNight[night] = pubs
            counted.append(entry)
        }
        return counted
    }

    public func counts(_ entry: LogEntry) -> Bool {
        countedEntries.contains { $0.id == entry.id }
    }

    public var distinctPubCount: Int {
        Set(countedEntries.map(\.pubID)).count
    }

    /// The first pub that ever counted. Distances for pins are measured from here.
    public var homePort: Coordinate? { countedEntries.first?.coordinate }

    public func hasLogged(pubID: String, onNightOf date: Date, in timeZone: TimeZone) -> Bool {
        let night = ServiceRules.nightKey(date, in: timeZone)
        return entries.contains { $0.pubID == pubID && ServiceRules.nightKey($0.date, in: $0.timeZone) == night }
    }

    /// Entries grouped by night, newest night first.
    public var nights: [Night] {
        let grouped = Dictionary(grouping: entries) { ServiceRules.nightKey($0.date, in: $0.timeZone) }
        return grouped
            .map { Night(id: $0.key, entries: $0.value.sorted { $0.date < $1.date }) }
            .sorted { $0.id > $1.id }
    }
}

/// One night's entries. `id` is the night key, e.g. "2026-12-11".
public struct Night: Hashable, Identifiable, Sendable {
    public let id: String
    public let entries: [LogEntry]
}

/// Reads and writes the logbook as a small JSON file.
public struct LogbookFile: Sendable {
    public let url: URL

    public init(url: URL) { self.url = url }

    public func load() throws -> Logbook? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let data = try Data(contentsOf: url)
        return try Self.decoder.decode(Logbook.self, from: data)
    }

    public func save(_ logbook: Logbook) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try Self.encoder.encode(logbook)
        try data.write(to: url, options: .atomic)
    }

    static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
