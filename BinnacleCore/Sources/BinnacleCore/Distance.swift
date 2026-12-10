import Foundation

public enum DistanceStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    /// Fathoms, cables and sea miles.
    case nautical
    case metric
    case imperial

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .nautical: "Nautical"
        case .metric: "Metric"
        case .imperial: "Imperial"
        }
    }
}

public struct DistanceReading: Hashable, Sendable {
    public var value: String
    public var unit: String
}

public enum DistanceText {
    public static let metresPerFathom = 1.8288
    /// The Royal Navy cable: a tenth of a nautical mile.
    public static let metresPerCable = 185.2
    public static let metresPerSeaMile = 1_852.0
    public static let metresPerYard = 0.9144
    public static let metresPerMile = 1_609.344

    public static func reading(_ metres: Double, style: DistanceStyle) -> DistanceReading {
        let m = max(0, metres)
        switch style {
        case .nautical:
            if m < metresPerCable {
                let fathoms = max(5, (m / metresPerFathom / 5).rounded() * 5)
                return DistanceReading(value: integer(fathoms), unit: "fathoms")
            }
            if m < metresPerSeaMile {
                let cables = (m / metresPerCable * 10).rounded() / 10
                return DistanceReading(value: oneDecimal(cables), unit: cables == 1 ? "cable" : "cables")
            }
            let miles = (m / metresPerSeaMile * 10).rounded() / 10
            return DistanceReading(value: oneDecimal(miles), unit: miles == 1 ? "sea mile" : "sea miles")
        case .metric:
            if m < 1_000 {
                return DistanceReading(value: integer(max(10, (m / 10).rounded() * 10)), unit: "m")
            }
            return DistanceReading(value: oneDecimal((m / 100).rounded() / 10), unit: "km")
        case .imperial:
            if m < metresPerMile / 4 {
                return DistanceReading(value: integer(max(10, (m / metresPerYard / 10).rounded() * 10)), unit: "yd")
            }
            return DistanceReading(value: oneDecimal((m / metresPerMile * 10).rounded() / 10), unit: "mi")
        }
    }

    public static func walkingMinutes(_ metres: Double) -> Int {
        max(1, Int((metres / PubSelector.walkingPace).rounded()))
    }

    static func integer(_ value: Double) -> String { String(Int(value)) }

    static func oneDecimal(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }
}
