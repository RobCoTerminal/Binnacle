import SwiftUI
import UIKit

/// The widgets' type: the app's own, at fixed sizes, as the share cards set
/// theirs. Words in Suffix Serif when the app's bundled fonts registered
/// (`FontShelf`), else the system serif at the same size and weight, as a
/// build without the licensed fonts shows the app. Figures in Charter, lining
/// and tabular, as the app's `Readout` sets live figures (`docs/type.md`).
enum WidgetType {
    enum Weight { case light, regular, medium, semibold }

    /// Bold Text steps each face up one weight, as it steps the app's.
    static func words(_ size: CGFloat, _ weight: Weight = .regular, italic: Bool = false, bolder: Bool = false) -> Font {
        let stepped: Weight = bolder ? (weight == .light ? .regular : weight == .regular ? .medium : .semibold) : weight
        let name: String
        switch (stepped, italic) {
        case (.light, false): name = "SuffixSerif-Light"
        case (.light, true): name = "SuffixSerif-LightItalic"
        case (.regular, false): name = "SuffixSerif-Regular"
        case (.regular, true): name = "SuffixSerif-Italic"
        case (.medium, false): name = "SuffixSerif-Medium"
        case (.medium, true): name = "SuffixSerif-MediumItalic"
        case (.semibold, false): name = bolder ? "SuffixSerif-Bold" : "SuffixSerif-Semibold"
        case (.semibold, true): name = bolder ? "SuffixSerif-BoldItalic" : "SuffixSerif-SemiboldItalic"
        }
        if UIFont(name: name, size: size) != nil { return .custom(name, fixedSize: size) }
        let system: Font.Weight = switch stepped {
        case .light: .light
        case .regular: .regular
        case .medium: .medium
        case .semibold: bolder ? .bold : .semibold
        }
        let font = Font.system(size: size, weight: system, design: .serif)
        return italic ? font.italic() : font
    }

    /// Charter's figures; Roman, or Bold (Black under Bold Text).
    static func figures(_ size: CGFloat, bold: Bool = false, bolder: Bool = false) -> Font {
        let name = bold ? (bolder ? "Charter-Black" : "Charter-Bold") : (bolder ? "Charter-Bold" : "Charter-Roman")
        return .custom(name, fixedSize: size)
    }
}
