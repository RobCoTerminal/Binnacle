import SwiftUI

// Shared by the app and its widgets (both targets compile Shared/), so the
// widgets' brass and wool are the app's own.

/// Navy wool, North Sea grey, brass and its verdigris. One accent, used sparingly.
enum Palette {
    static let navyDeep = Color(hex: 0x070D16)
    static let navy = Color(hex: 0x111C2E)
    static let navyLift = Color(hex: 0x1A273C)
    static let seaGrey = Color(hex: 0x8A949E)
    static let mist = Color(hex: 0xD1D5D9)
    static let ivory = Color(hex: 0xECE3CE)
    static let ivoryShade = Color(hex: 0xD6C9AE)
    static let ink = Color(hex: 0x1A1917)
    static let rose = Color(hex: 0x3B362E)
    static let roseLight = Color(hex: 0x6A6256)
    static let brassLight = Color(hex: 0xEAD59D)
    static let brass = Color(hex: 0xB89458)
    static let brassDark = Color(hex: 0x71542E)
    static let brassDeep = Color(hex: 0x3D2B16)
    /// Engraved lettering on brass: darker than `brassDeep`, so it keeps 4.5:1
    /// on the plate's darkest band when the plate is dimmed at night.
    static let engraving = Color(hex: 0x24190B)
    static let verdigris = Color(hex: 0x529581)
    static let verdigrisLight = Color(hex: 0x80B7A3)
    static let signal = Color(hex: 0xB23B2E)
    /// Signal red lightened for small text on the wool: 5:1 on navy, where
    /// `signal` itself is about 2.9:1. For words; marks and the card keep `signal`.
    static let signalText = Color(hex: 0xE06A5B)
    static let wax = Color(hex: 0x811C19)

    // Enamels for the pins
    static let oxblood = Color(hex: 0x5E1A1A)
    static let bottleGreen = Color(hex: 0x1E4636)
    static let saltire = Color(hex: 0x1D4F91)
    static let slate = Color(hex: 0x4A5560)
    static let ice = Color(hex: 0xCFE2EC)
    /// All Weathers' enamel: a storm grey dark enough that gilt on it reads (4.05:1).
    static let storm = Color(hex: 0x2F3B45)
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}
