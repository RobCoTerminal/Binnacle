import Foundation

/// The 32 points of the compass, for the plate's heading in north mode, in
/// sentence case like the rest of the app's words: "North-east by north".
public enum CompassPoint {
    public static let names = [
        "North", "North by east", "North-north-east", "North-east by north",
        "North-east", "North-east by east", "East-north-east", "East by north",
        "East", "East by south", "East-south-east", "South-east by east",
        "South-east", "South-east by south", "South-south-east", "South by east",
        "South", "South by west", "South-south-west", "South-west by south",
        "South-west", "South-west by west", "West-south-west", "West by south",
        "West", "West by north", "West-north-west", "North-west by west",
        "North-west", "North-west by north", "North-north-west", "North by west",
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

    /// The sixteen points a Lock Screen can carry: N, NNE … NNW, 22.5° apart.
    public static let sixteen = [
        "N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE",
        "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW",
    ]

    public static func sixteenPoint(of degrees: Double) -> String {
        sixteen[Int((Geo.normalize(degrees) / 22.5).rounded()) % 16]
    }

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
