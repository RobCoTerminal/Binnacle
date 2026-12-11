import Foundation

/// The 32 points of the compass, for the plate's heading in north mode.
public enum CompassPoint {
    public static let names = [
        "North", "North by East", "North-north-east", "North-east by North",
        "North-east", "North-east by East", "East-north-east", "East by North",
        "East", "East by South", "East-south-east", "South-east by East",
        "South-east", "South-east by South", "South-south-east", "South by East",
        "South", "South by West", "South-south-west", "South-west by South",
        "South-west", "South-west by West", "West-south-west", "West by South",
        "West", "West by North", "West-north-west", "North-west by West",
        "North-west", "North-west by North", "North-north-west", "North by West",
    ]

    public static let abbreviations = [
        "N", "NbE", "NNE", "NEbN", "NE", "NEbE", "ENE", "EbN",
        "E", "EbS", "ESE", "SEbE", "SE", "SEbS", "SSE", "SbE",
        "S", "SbW", "SSW", "SWbS", "SW", "SWbW", "WSW", "WbS",
        "W", "WbN", "WNW", "NWbW", "NW", "NWbN", "NNW", "NbW",
    ]

    /// The nearest point: 11.25° apart, each owning 5.625° either side.
    public static func index(of degrees: Double) -> Int {
        Int((Geo.normalize(degrees) / 11.25).rounded()) % 32
    }

    public static func name(of degrees: Double) -> String { names[index(of: degrees)] }
    public static func abbreviation(of degrees: Double) -> String { abbreviations[index(of: degrees)] }

    /// The heading under the lubber line, in whole degrees 0…359, for a card
    /// turned `card` degrees (the instrument's pose: the card turns against the heading).
    public static func lubber(card: Double) -> Int {
        Int(Geo.normalize(-card).rounded()) % 360
    }

    /// Declination as a mariner says it: "Variation 2° W". Under half a degree
    /// reads "No variation"; unknown reads nothing.
    public static func variation(_ declination: Double?) -> String? {
        guard let declination, declination.isFinite else { return nil }
        let whole = Int(abs(declination).rounded())
        if whole == 0 { return "No variation" }
        return "Variation \(whole)° \(declination < 0 ? "W" : "E")"
    }

    /// Names a wavering heading without flicker: the name holds until the
    /// heading is `hysteresis` degrees past the edge of its point.
    public struct Reader: Sendable {
        public private(set) var index: Int?
        public var hysteresis: Double

        public init(hysteresis: Double = 1.5) {
            self.hysteresis = hysteresis
        }

        public mutating func read(_ heading: Double) -> String {
            let raw = CompassPoint.index(of: heading)
            if let current = index, current != raw {
                let off = abs(Geo.signedDelta(from: Double(current) * 11.25, to: heading))
                if off <= 11.25 / 2 + hysteresis { return CompassPoint.names[current] }
            }
            index = raw
            return CompassPoint.names[raw]
        }
    }
}
