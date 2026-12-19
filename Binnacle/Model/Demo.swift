import Foundation
import BinnacleCore

/// Fixed data for previews, CI screenshots and App Review. The pubs are invented.
enum Demo {
    /// The Shore, Leith.
    static let here = Coordinate(latitude: 55.97590, longitude: -3.17030)

    static func offset(_ c: Coordinate, north: Double, east: Double) -> Coordinate {
        Coordinate(
            latitude: c.latitude + north / 111_195,
            longitude: c.longitude + east / (111_195 * cos(c.latitude * .pi / 180))
        )
    }

    /// Where the demo stands. With `-screen arrival` it's at the first pub's door.
    static var start: Coordinate {
        LaunchOptions.screen == "arrival" ? offset(pubs(now: Date())[0].coordinate, north: -18, east: 6) : here
    }

    /// The demo's pubs, open until last orders at 23:30, the next 23:30 at least two
    /// hours off. So they read "Open till 11:30 PM" at whatever hour the demo runs, and
    /// none drops out: the compass passes over a pub that closes within 10 minutes of
    /// your getting there (`PubSelector`), and the plate shows only the time. They
    /// closed at 23:30 that day until run 50407458982, whose shots, taken from 23:17
    /// on the runner's clock, found no pub open, and after 23:30 read two hours on.
    static func pubs(now: Date) -> [Pub] {
        let calendar = Calendar.current
        let tonight = calendar.date(bySettingHour: 23, minute: 30, second: 0, of: now) ?? now
        let lastOrders = tonight.timeIntervalSince(now) >= 2 * 3600 ? tonight
            : calendar.date(byAdding: .day, value: 1, to: tonight) ?? now.addingTimeInterval(26 * 3600)
        func pub(_ id: String, _ name: String, north: Double, east: Double, rating: Double, reviews: Int) -> Pub {
            Pub(
                id: "demo:" + id,
                name: name,
                coordinate: offset(here, north: north, east: east),
                address: "The Shore, Leith",
                rating: rating,
                ratingCount: reviews,
                isOpen: true,
                closesAt: lastOrders,
                source: .googlePlaces,
                placeID: placeIDs["demo:" + id]
            )
        }
        return [
            pub("lantern", "The Ship's Lantern", north: 262, east: 150, rating: 4.6, reviews: 1180),
            pub("customs", "The Old Customs House", north: -180, east: -310, rating: 4.3, reviews: 640),
            pub("harbour", "The Harbour Light", north: 520, east: -90, rating: 4.4, reviews: 410),
            pub("anchor", "The Fouled Anchor", north: -420, east: 380, rating: 3.9, reviews: 220),
            pub("kelpie", "The Kelpie", north: 900, east: 640, rating: 4.7, reviews: 95),
        ]
    }

    /// Invented Apple Place IDs for the demo's pubs (`HarbourAPI.isPlaceID`),
    /// so the demo harbour can count them and crew can steer for them.
    static let placeIDs: [String: String] = [
        "demo:lantern": "I63802885C8189B2B",
        "demo:customs": "I5F1E0A7C2B9D4411",
        "demo:harbour": "I0A4B7C2D9E3F6158",
        "demo:anchor": "I7E2C5A9B1D4F8036",
        "demo:kelpie": "I3D9F1B6E8A2C5047",
    ]

    /// The demo's road detours, for its stand-in routes by road. In the invented
    /// town the Ship's Lantern is over a footbridge, so the road goes the long
    /// way round and, by road, the Old Customs House is quicker. The other pubs
    /// use the passage's own factor (`PassageMode.detourFactor`).
    static let roadDetour: [String: Double] = ["demo:lantern": 2.6]

    /// The demo's own clock. The model's heading and the instrument both read it,
    /// so the card and the on-course mark agree.
    static let epoch = Date()

    /// Seconds since the demo began.
    static var clock: Double { Date().timeIntervalSince(epoch) }

    /// Sways around the bearing to the first pub so the needle has something
    /// to do; still while the phone lies face up (`liesFaceUp`).
    static func heading(at t: Double) -> Double {
        if liesFaceUp || holdsStill { return 34 }
        return 34 + 16 * sin(t * 0.45) + 3 * sin(t * 1.9)
    }

    /// `-still`: the phone held steady at the first pub's bearing, tipped 38° to read, so the
    /// compass settles and nothing moves once it has (the UI tests: `ScreenCheck.swift`).
    static let holdsStill = LaunchOptions.isDemo && LaunchOptions.still

    /// `-screen riding-light`: the phone laid face up and still on the table,
    /// for the riding light's stand view (`HarbourStand`).
    static let liesFaceUp = LaunchOptions.isDemo && LaunchOptions.screen == "riding-light"

    /// Core Motion's gravity for a phone held to read, tipped about 38° and
    /// swaying a little in the hand, so the light and the bubble move as they
    /// would; or lying face up on a table, quite still.
    static func gravity(at t: Double) -> Vector3 {
        if liesFaceUp { return Vector3(0, 0, -1) }
        let rad = Double.pi / 180
        if holdsStill { return Vector3(0, -sin(38 * rad), -cos(38 * rad)) }
        let pitch = (38 + 4 * sin(0.37 * t) + 1.2 * sin(1.3 * t)) * rad
        let roll = (3 * sin(0.29 * t + 1) + 0.8 * sin(1.7 * t)) * rad
        return Vector3(sin(roll), -sin(pitch) * cos(roll), -cos(pitch) * cos(roll))
    }

    /// The moment the demo's sky is taken from. `-sky day` is an equinox noon
    /// (the sun 34° up in the south), `-sky dusk` just after sunset (the sun 3°
    /// down); otherwise a full moon 52° up over Leith, with the lamp lit.
    static func skyDate(_ option: String?) -> Date {
        switch option {
        case "day": return Date(timeIntervalSince1970: 1_790_077_800) // 2026-09-22 11:50 UTC
        case "dusk": return Date(timeIntervalSince1970: 1_797_004_800) // 2026-12-11 16:00 UTC
        default: return Date(timeIntervalSince1970: 1_798_062_060) // 2026-12-23 21:41 UTC
        }
    }

    /// When the demo's chart reads as surveyed in Settings: 29 minutes
    /// before its sky, in London (21:12 by night, 12:21 by day, 15:31 at dusk).
    static func surveyLabel(sky: String?) -> Date {
        skyDate(sky).addingTimeInterval(-29 * 60)
    }

    static func logbook(now: Date) -> Logbook {
        let zone = TimeZone(identifier: "Europe/London")!
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone

        func at(daysAgo: Int, hour: Int, minute: Int = 0) -> Date {
            let day = calendar.date(byAdding: .day, value: -daysAgo, to: now) ?? now
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }
        func entry(_ name: String, _ lat: Double, _ lon: Double, daysAgo: Int, hour: Int = 20, minute: Int = 15, country: String = "GB", region: String? = "Scotland", locality: String) -> LogEntry {
            LogEntry(
                pubID: "demo-log:" + name,
                pubName: name,
                coordinate: Coordinate(latitude: lat, longitude: lon),
                date: at(daysAgo: daysAgo, hour: hour, minute: minute),
                timeZoneIdentifier: zone.identifier,
                countryCode: country,
                region: region,
                locality: locality
            )
        }

        let entries = [
            entry("The Ship's Lantern", 55.97826, -3.16793, daysAgo: 96, locality: "Leith"),
            entry("The Fouled Anchor", 55.97212, -3.16420, daysAgo: 90, locality: "Leith"),
            entry("The Cooper's Rest", 55.94970, -3.19050, daysAgo: 83, locality: "Edinburgh"),
            entry("The Weigh House", 55.95300, -3.11400, daysAgo: 77, locality: "Portobello"),
            entry("The Dram Shop", 55.95850, -3.20870, daysAgo: 70, hour: 19, locality: "Stockbridge"),
            entry("The Clyde Arms", 55.86090, -4.25140, daysAgo: 61, locality: "Glasgow"),
            entry("The Ferry Inn", 58.98100, -2.96000, daysAgo: 48, minute: 40, locality: "Kirkwall"),
            entry("The Pier Bar", 58.96310, -3.29600, daysAgo: 47, hour: 21, locality: "Stromness"),
            entry("In de Wildeman", 52.37650, 4.88300, daysAgo: 30, country: "NL", region: "North Holland", locality: "Amsterdam"),
            entry("Café de Kade", 52.35400, 4.89300, daysAgo: 29, hour: 18, country: "NL", region: "North Holland", locality: "Amsterdam"),
            entry("The Ship's Lantern", 55.97826, -3.16793, daysAgo: 12, hour: 13, minute: 10, locality: "Leith"), // Sunday lunch: logged, not counted
            entry("The New Town Vaults", 55.95500, -3.19600, daysAgo: 9, locality: "Edinburgh"),
            entry("The Harbour Light", 55.98060, -3.17130, daysAgo: 4, hour: 19, minute: 30, locality: "Leith"),
            entry("The Kelpie", 55.98400, -3.16000, daysAgo: 4, hour: 21, locality: "Leith"),
            entry("The Old Customs House", 55.97430, -3.17520, daysAgo: 4, hour: 22, minute: 45, locality: "Leith"), // third of the night
        ]
        return Logbook(entries: entries, commissionedOn: at(daysAgo: 400, hour: 12), serialNumber: 417)
    }
}
