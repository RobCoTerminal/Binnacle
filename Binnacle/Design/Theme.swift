import CoreText
import OSLog
import SwiftUI
import UIKit
import BinnacleCore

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

enum Brass {
    /// Spun brass: the light catches the lathe rings at two angles.
    static let spun = AngularGradient(
        colors: [
            Palette.brassLight, Palette.brass, Palette.brassDark, Palette.brass,
            Palette.brassLight, Palette.brass, Palette.brassDark, Palette.brass,
            Palette.brassLight,
        ],
        center: .center
    )

    /// A plate's face, lit from above.
    static let plate = LinearGradient(
        colors: [Color(hex: 0xDCC28A), Color(hex: 0xC6A468), Color(hex: 0xB08D57), Color(hex: 0xC2A06A)],
        startPoint: .top,
        endPoint: .bottom
    )

    static let rim = LinearGradient(
        colors: [Palette.brassLight, Palette.brass, Palette.brassDark],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let edgeLit = LinearGradient(colors: [Palette.brassLight, Palette.brassDeep], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let edgeShaded = LinearGradient(colors: [Palette.brassDeep, Palette.brassLight], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let glyph = LinearGradient(colors: [Palette.brassLight, Palette.brass], startPoint: .top, endPoint: .bottom)

    /// Struck relief's face, lit from `angle` as `edge(toward:)` is: polished
    /// gilt, brighter on the side toward the light. Pins, the rank's anchor and
    /// the lettering on a pin's reverse.
    static func relief(toward angle: Double) -> LinearGradient {
        let a = angle * Double.pi / 180
        let dx = CGFloat(0.5 * cos(a))
        let dy = CGFloat(0.5 * sin(a))
        return LinearGradient(
            colors: [Color(hex: 0xDEC58C), Color(hex: 0x9F7E49)],   // brassLight→brass 25 %, brass→brassDark 35 %
            startPoint: UnitPoint(x: 0.5 + dx, y: 0.5 + dy),
            endPoint: UnitPoint(x: 0.5 - dx, y: 0.5 - dy)
        )
    }

    /// An edge lit from `angle` (degrees clockwise from three o'clock on screen,
    /// as `SurfaceLight.lightAngle` gives it): bright on the light's side, in
    /// shadow on the far side.
    static func edge(toward angle: Double) -> LinearGradient {
        let a = angle * Double.pi / 180
        let dx = CGFloat(0.5 * cos(a))
        let dy = CGFloat(0.5 * sin(a))
        return LinearGradient(
            colors: [Palette.brassLight, Palette.brassDeep],
            startPoint: UnitPoint(x: 0.5 + dx, y: 0.5 + dy),
            endPoint: UnitPoint(x: 0.5 - dx, y: 0.5 - dy)
        )
    }
}

// MARK: - Type

/// The faces the app's words are set in. `suffix`, the owner's Suffix Serif,
/// is the app's type (his call of 17 December 2026, `docs/decisions.md`).
/// `now` is the type the app had before it: SF Pro, SF Pro Expanded caps and
/// New York, much of it left to the system, and still what a build without
/// the licensed fonts shows. `a`, `b` and `c` are the type study's three
/// pairings, faces iOS ships. `-type now|a|b|c`, with `-demo` only and never
/// saved, shows the others to compare. Each face is set by its PostScript name.
enum TypePairing: String, CaseIterable, Sendable {
    /// The system's type the app had before Suffix Serif, and what a build
    /// without the licensed fonts shows.
    case now
    /// Charter throughout, the bezel's own face.
    case a
    /// Charter, with Gill Sans caps.
    case b
    /// Georgia, Carter's Scotch Roman, with Charter caps.
    case c
    /// Suffix Serif (Jen Wagner Co.), the owner's licensed family: the app's
    /// type. Its files aren't in the repo in the clear: CI decrypts them from
    /// `fonts/` into `Binnacle/Fonts/` (`fonts/README.md`), and they're
    /// registered for this launch only (`FontShelf`). A build without them
    /// keeps `now`'s type. Its figures are proportional old-style, with no
    /// tabular set, and its 1 is drawn like a small capital I, so the live
    /// readouts set their figures in Charter's lining, tabular ones
    /// (`Readout`), and the compass card stays in Charter, the bezel's face.
    case suffix

    /// This launch's pairing: Suffix Serif, unless the demo asks for another.
    static let current: TypePairing = LaunchOptions.typePairing ?? .suffix

    /// The pairing's faces; none for `now`.
    var faces: TypeFaces? {
        switch self {
        case .now:
            return nil
        case .a:
            return Self.charter
        case .b:
            var faces = Self.charter
            faces.caps = "GillSans-SemiBold"
            faces.capsBold = "GillSans-Bold"
            faces.capsTracking = 0.16
            return faces
        case .c:
            var faces = Self.charter
            faces.roman = "Georgia"
            faces.italic = "Georgia-Italic"
            faces.bold = "Georgia-Bold"
            faces.boldItalic = "Georgia-BoldItalic"
            faces.black = nil   // Georgia has none; Bold Text keeps Georgia-Bold
            return faces
        case .suffix:
            return Self.suffixSerif
        }
    }

    private static let charter = TypeFaces(
        roman: "Charter-Roman",
        italic: "Charter-Italic",
        bold: "Charter-Bold",
        boldItalic: "Charter-BoldItalic",
        black: "Charter-Black",
        caps: "Charter-Bold",
        capsBold: "Charter-Black",
        capsTracking: 0.14,
        cardNumerals: "Charter-Roman",
        cardPoints: "Charter-Bold"
    )

    /// Suffix Serif's weights as the old type used SF and New York's:
    /// Regular for words, Semibold where it was semibold, Medium for small
    /// words on dark grounds, and Bold Text a weight up from each. Thin and
    /// Light are registered too but no role uses them. The names are the
    /// fonts' own (name ID 6). The compass card and the live readouts'
    /// figures are Charter's, the bezel's face: Suffix's old-style figures
    /// won't line up around a ring (in `compass-type-suffix`, run 49672612135,
    /// 120 sat small, 60 rose and 330 hung), and a readout's figures must
    /// hold still and read as figures (`docs/type.md`, section 4).
    private static let suffixSerif = TypeFaces(
        roman: "SuffixSerif-Regular",
        italic: "SuffixSerif-Italic",
        medium: "SuffixSerif-Medium",
        mediumItalic: "SuffixSerif-MediumItalic",
        bold: "SuffixSerif-Semibold",
        boldItalic: "SuffixSerif-SemiboldItalic",
        black: "SuffixSerif-Bold",
        blackItalic: "SuffixSerif-BoldItalic",
        small: "SuffixSerif-Medium",
        smallBold: "SuffixSerif-Semibold",
        caps: "SuffixSerif-Semibold",
        capsBold: "SuffixSerif-Bold",
        capsTracking: 0.14,
        cardNumerals: "Charter-Roman",
        cardPoints: "Charter-Bold",
        figures: "Charter-Roman",
        figuresBold: "Charter-Bold",
        figuresBlack: "Charter-Black"
    )
}

/// One pairing's faces, by PostScript name. In `a`, `b` and `c` every one is
/// a system font on iOS in Apple's list (developer.apple.com/fonts/system-fonts),
/// and the names are as `UIFont` gives them on iOS 17.4. The bezel isn't
/// here: it stays Charter-Bold in every pairing (`CompassView`).
struct TypeFaces: Sendable {
    /// Words: menu rows and prose, notes, the board's answer line, the
    /// plate's small row.
    var roman: String?
    /// The standing line and the logbook's italics.
    var italic: String?
    /// Bold Text's step up from `roman` and `italic`, where the family has
    /// a weight between them and `bold`; without it, `bold` and `boldItalic`.
    var medium: String?
    var mediumItalic: String?
    /// Headings, names, button labels, the plate's title and big figure:
    /// every role today's type sets semibold or heavier.
    var bold: String?
    var boldItalic: String?
    /// Bold Text's step up from `bold` and `boldItalic`, where the family has one.
    var black: String?
    var blackItalic: String?
    /// Small words on dark grounds, 13 pt and below: notes, footers, the
    /// log's times (`docs/type.md`, section 7). Without it, `roman`.
    var small: String?
    /// Bold Text's small words. Without it, `medium`.
    var smallBold: String?
    /// Caps: section heads, the board's labels, the plate's caps row and
    /// every other `capsLabel`.
    var caps: String?
    /// Bold Text's caps.
    var capsBold: String?
    /// The caps' letter-spacing, as a fraction of their size.
    var capsTracking: CGFloat
    /// The compass card's numerals, and its N, E, S and W.
    var cardNumerals: String?
    var cardPoints: String?
    /// Lining, tabular figures for the live readouts (`Readout`), in a family
    /// whose own figures are old-style: for words, for bold words, and Bold
    /// Text's step up from bold. Without them, the readouts keep the words'
    /// own figures.
    var figures: String?
    var figuresBold: String?
    var figuresBlack: String?

    /// The face for words of a weight and slant. `bolder` is Bold Text,
    /// which steps each face up one, as it does the system's.
    func words(bold isBold: Bool, italic isItalic: Bool, bolder: Bool) -> String? {
        switch (isBold, isItalic) {
        case (false, false): return bolder ? (medium ?? bold) : roman
        case (false, true): return bolder ? (mediumItalic ?? boldItalic) : italic
        case (true, false): return bolder ? (black ?? bold) : bold
        case (true, true): return bolder ? (blackItalic ?? boldItalic) : boldItalic
        }
    }

    func capsFace(bolder: Bool) -> String? { bolder ? (capsBold ?? caps) : caps }

    /// The face for small words; a family without one keeps its words' face.
    func smallWords(bolder: Bool) -> String? {
        bolder ? (smallBold ?? medium ?? bold) : (small ?? roman)
    }

    /// The readouts' figures, for words of a weight; nil keeps the words' own.
    func figureFace(bold isBold: Bool, bolder: Bool) -> String? {
        switch (isBold, bolder) {
        case (false, false): return figures
        case (false, true), (true, false): return figuresBold
        case (true, true): return figuresBlack ?? figuresBold
        }
    }

    /// These faces less any name this phone can't find, logged. A role whose
    /// face is missing keeps today's font, where SwiftUI would quietly set
    /// SF Pro in its place.
    func checked() -> TypeFaces {
        var faces = self
        let names: [WritableKeyPath<TypeFaces, String?>] = [
            \.roman, \.italic, \.medium, \.mediumItalic, \.bold, \.boldItalic, \.black, \.blackItalic,
            \.small, \.smallBold, \.caps, \.capsBold, \.cardNumerals, \.cardPoints,
            \.figures, \.figuresBold, \.figuresBlack,
        ]
        for key in names {
            guard let name = faces[keyPath: key], UIFont(name: name, size: 12) == nil else { continue }
            Typography.log.warning("No font named \(name, privacy: .public); its roles keep today's type")
            faces[keyPath: key] = nil
        }
        return faces
    }
}

/// Where words sit, by role: today's font for each, and its face in a
/// pairing. "Today" is the type before Suffix Serif (`TypePairing.now`),
/// which a build without the licensed fonts still shows. A pairing's face
/// is sized as the system's text style is at the default text size, and
/// scales with Dynamic Type through `Font.custom(_:size:relativeTo:)`. Caps
/// (section heads, the board's labels, the plate's caps row) are
/// `capsLabel`'s, in `TypeFaces.caps`. Set a role with `.typeface(_:)`.
enum TypeRole {
    // The menus: Settings, the terms, the logbook and the keepsake sheet.

    /// A menu's rows, toggles and pickers. Today the system's body, left unset.
    case menuBody
    /// A form section's footer, in the small face. Today the system's, left unset.
    case menuFooter
    /// Small print, in the small face: notes, the log's times, the terms'
    /// version line, the passenger order's note, the first launch's promise.
    /// Today SF Pro footnote.
    case menuNote
    /// A menu's title in the navigation bar. Today the system's (`navigationTitle`).
    case menuTitle
    /// A large heading at a size of its own, mostly already scaled by
    /// `@ScaledMetric`: the logbook's rank, a pin's name, the award's title;
    /// onboarding's name at a fixed 46 pt. Today New York semibold.
    case menuHeading(size: CGFloat)
    /// Words New York sets today, at their text style and weight: the
    /// logbook's lines, Settings' note on the logbook, the terms, the keepsake's switch,
    /// the rank on the logbook button, the passenger order and the plate's
    /// Open Settings. Semibold and up take the pairing's bold face.
    case serif(Font.TextStyle, weight: Font.Weight? = nil, italic: Bool = false)
    /// Words SF Pro sets today, at their text style: the first launch's house
    /// rules. The pairing's words face.
    case text(Font.TextStyle)
    /// Words at a size of their own, fixed or already scaled by
    /// `@ScaledMetric`: the share cards, the promotion paper, the specimen
    /// tray. Today New York at that weight. Semibold and
    /// up take the pairing's bold face, and `italic` its italic (today's
    /// italic is the caller's `.italic()`, as with `serif`).
    case fixed(size: CGFloat, weight: Font.Weight? = nil, italic: Bool = false)
    /// Caps at a size of their own, which keep their own tracking: the share
    /// cards' and the paper's. Today SF Pro Expanded semibold.
    case fixedCaps(size: CGFloat)
    /// Brass and ghost button labels. Today New York headline.
    case button(bold: Bool)

    // The board.

    /// The answer line under the grabber, with the heading in north mode. Today New York callout.
    case boardReadout
    /// The standing line under the switches. Today New York footnote.
    case standingLine(italic: Bool)

    // The plate.

    /// The pub's name, or the point under the lubber line. Today New York title 2 semibold.
    case plateTitle
    /// The distance or the heading. Today New York title 3 semibold.
    case plateFigure
    /// The small row and the short states. Today New York footnote.
    case plateSmall

    // The compass card: fixed sizes, as part of the object.

    case cardNumerals(size: CGFloat)
    case cardPoints(size: CGFloat)

    /// The font the app sets today; nil where it leaves the system's.
    var today: Font? {
        switch self {
        case .menuBody, .menuFooter, .menuTitle: return nil
        case .menuNote: return Font.footnote
        case .menuHeading(let size): return Font.system(size: size, weight: .semibold, design: .serif)
        case .serif(let style, let weight, _): return Font.system(style, design: .serif, weight: weight)
        case .text(let style): return Font.system(style)
        case .fixed(let size, let weight, _): return Font.system(size: size, weight: weight ?? .regular, design: .serif)
        case .fixedCaps(let size): return Font.system(size: size, weight: .semibold).width(.expanded)
        case .button(let bold): return Font.system(.headline, design: .serif, weight: bold ? .semibold : .regular)
        case .boardReadout: return Font.system(.callout, design: .serif)
        case .standingLine: return Font.system(.footnote, design: .serif)
        case .plateTitle: return Font.system(.title2, design: .serif, weight: .semibold)
        case .plateFigure: return Font.system(.title3, design: .serif, weight: .semibold)
        case .plateSmall: return Font.system(.footnote, design: .serif)
        case .cardNumerals(let size): return Font.system(size: size, weight: .medium, design: .serif)
        case .cardPoints(let size): return Font.system(size: size, weight: .bold, design: .serif)
        }
    }

    /// The font in this launch's pairing: today's for `now`, and today's too
    /// where the pairing's face isn't on the phone. `bolder` is Bold Text.
    func font(bolder: Bool) -> Font? {
        guard let faces = Typography.faces, let font = font(in: faces, bolder: bolder) else { return today }
        return font
    }

    private func font(in faces: TypeFaces, bolder: Bool) -> Font? {
        func scaled(_ name: String?, _ style: Font.TextStyle) -> Font? {
            name.map { Font.custom($0, size: Self.size(of: style), relativeTo: style) }
        }
        func words(bold: Bool = false, italic: Bool = false) -> String? {
            faces.words(bold: bold, italic: italic, bolder: bolder)
        }
        switch self {
        case .menuBody: return scaled(words(), .body)
        case .menuFooter, .menuNote: return scaled(faces.smallWords(bolder: bolder), .footnote)
        case .menuTitle: return scaled(words(bold: true), .headline)
        case .menuHeading(let size): return words(bold: true).map { Font.custom($0, fixedSize: size) }
        case .serif(let style, let weight, let italic): return scaled(words(bold: weight.map(Self.isBold) ?? false, italic: italic), style)
        case .text(let style): return scaled(words(), style)
        case .fixed(let size, let weight, let italic):
            return words(bold: weight.map(Self.isBold) ?? false, italic: italic).map { Font.custom($0, fixedSize: size) }
        case .fixedCaps(let size): return faces.capsFace(bolder: bolder).map { Font.custom($0, fixedSize: size) }
        case .button(let bold): return scaled(words(bold: bold), .headline)
        case .boardReadout: return scaled(words(), .callout)
        case .standingLine(let italic): return scaled(words(italic: italic), .footnote)
        case .plateTitle: return scaled(words(bold: true), .title2)
        case .plateFigure: return scaled(words(bold: true), .title3)
        case .plateSmall: return scaled(words(), .footnote)
        case .cardNumerals(let size): return faces.cardNumerals.map { Font.custom($0, fixedSize: size) }
        case .cardPoints(let size): return faces.cardPoints.map { Font.custom($0, fixedSize: size) }
        }
    }

    private static func isBold(_ weight: Font.Weight) -> Bool {
        [Font.Weight.semibold, .bold, .heavy, .black].contains(weight)
    }

    /// A text style's size at the default text size (Large), from the iOS
    /// table in Apple's Human Interface Guidelines, Typography.
    static func size(of style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: return 34
        case .title: return 28
        case .title2: return 22
        case .title3: return 20
        case .headline, .body: return 17
        case .callout: return 16
        case .subheadline: return 15
        case .footnote: return 13
        case .caption: return 12
        case .caption2: return 11
        default: return 17
        }
    }
}

/// This launch's faces.
enum Typography {
    /// The pairing's faces, every name checked on the phone; nil for `now`.
    /// `suffix` registers the bundled fonts first. A pairing whose words face
    /// isn't on the phone (a build without the licensed fonts) is nil too, so
    /// the whole app keeps `now`'s type, the card and the readouts with it,
    /// rather than mixing Charter's figures into the system's words.
    static let faces: TypeFaces? = {
        guard let faces = TypePairing.current.faces else { return nil }
        if TypePairing.current == .suffix { FontShelf.registerBundled() }
        let checked = faces.checked()
        guard checked.roman != nil else {
            log.warning("No words face for \(TypePairing.current.rawValue, privacy: .public); keeping the system's type")
            return nil
        }
        return checked
    }()

    static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Binnacle", category: "type")

    /// The words UIKit draws itself and SwiftUI's fonts don't reach: the
    /// segmented pickers (Settings' units, the keepsake's format). 13 pt,
    /// as UIKit's own, growing a little with the text size, and the chosen
    /// segment in the bold face, as UIKit sets it a step heavier, also while
    /// it's held down (a state left unset takes `.normal`'s). Nothing for
    /// `now`. Call once, before any view is made.
    @MainActor static func dressUIKit() {
        guard let faces else { return }
        let bolder = UIAccessibility.isBoldTextEnabled
        let metrics = UIFontMetrics(forTextStyle: .footnote)
        let states: [(UIControl.State, Bool)] = [(.normal, false), (.selected, true), ([.selected, .highlighted], true)]
        for (state, bold) in states {
            guard let name = faces.words(bold: bold, italic: false, bolder: bolder),
                  let font = UIFont(name: name, size: 13) else { continue }
            UISegmentedControl.appearance().setTitleTextAttributes([.font: metrics.scaledFont(for: font, maximumPointSize: 16)], for: state)
        }
    }
}

/// The licensed fonts a build carries: whatever OpenType files CI decrypted
/// into `Binnacle/Fonts/` (`fonts/README.md`). The synchronized folder copies
/// them into the bundle; a build without them (a fork, a local build) has
/// none, and nothing here fails.
enum FontShelf {
    /// Registers every bundled `.otf` for this process only, until it quits,
    /// so `UIFont(name:size:)` and `Font.custom` find them by PostScript
    /// name. Nothing is installed on the phone. Logs what it registers.
    static func registerBundled() {
        let found: [URL] = (Bundle.main.urls(forResourcesWithExtension: "otf", subdirectory: nil) ?? [])
            + (Bundle.main.urls(forResourcesWithExtension: "otf", subdirectory: "Fonts") ?? [])
        var registered = 0
        for url in found {
            if CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil) {
                registered += 1
            } else {
                Typography.log.warning("Couldn't register \(url.lastPathComponent, privacy: .public)")
            }
        }
        Typography.log.info("Registered \(registered) of \(found.count) bundled fonts")
    }
}

/// A role's face on a view and the words in it. Bold Text steps a pairing's
/// face up, as it steps up the system's.
private struct Typeface: ViewModifier {
    let role: TypeRole
    @Environment(\.legibilityWeight) private var legibility

    @ViewBuilder func body(content: Content) -> some View {
        if let font = role.font(bolder: legibility == .bold) {
            content.font(font)
        } else {
            content
        }
    }
}

/// A menu's inline title in the pairing's heading face, in the title's own
/// place in the bar (`ToolbarItemPlacement.title`), since UIKit draws the
/// title and takes no SwiftUI font. Nothing for `now`: `navigationTitle`
/// and the system's title stand.
private struct TypesetTitle: ViewModifier {
    let title: String
    @Environment(\.legibilityWeight) private var legibility

    @ViewBuilder func body(content: Content) -> some View {
        if let font = TypeRole.menuTitle.font(bolder: legibility == .bold) {
            content.toolbar {
                ToolbarItem(placement: .title) {
                    Text(title)
                        .font(font)
                        .lineLimit(1)
                        // As the system's title: it grows a little, not with the page.
                        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                        .accessibilityAddTraits(.isHeader)
                }
            }
        } else {
            content
        }
    }
}

extension Text {
    /// A role's face on these words, set as `Text.font` sets it, for where
    /// the words must stay Text: to join other Text, or where Text is the
    /// type asked for. Today's font for `now`. Bold Text as UIKit reports it
    /// when the words are made, so a change while the app is open reaches
    /// them only when they're made again. Disfavoured, so wherever a view
    /// will do, `View.typeface(_:)` is chosen instead, and its face follows
    /// the environment's `legibilityWeight` as the system's fonts do.
    @_disfavoredOverload
    @MainActor func typeface(_ role: TypeRole) -> Text {
        guard let font = role.font(bolder: UIAccessibility.isBoldTextEnabled) else { return self }
        return self.font(font)
    }
}

/// Engraved caps: section heads, the board's labels, the plate's caps row
/// and the rest. Today SF Pro Expanded semibold, 1.4 pt apart; in a pairing,
/// its caps face, spaced by a fraction of its size.
struct CapsLabel: ViewModifier {
    var style: Font.TextStyle
    /// Below 1, the caps set smaller, letters and spacing together, so a row
    /// of several words can shrink as one (the plate's harbour row).
    var scale: CGFloat = 1

    func body(content: Content) -> some View {
        content
            .modifier(CapsFace(style: style, scale: scale))
            .textCase(.uppercase)
            // Engraved labels are secondary; past AX1 they crowd out what they label.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

/// The caps' face and spacing. Inside `CapsLabel`'s AX1 limit, so the
/// spacing stops growing where the letters do.
private struct CapsFace: ViewModifier {
    let style: Font.TextStyle
    let scale: CGFloat
    /// The caps' size at the current text size.
    @ScaledMetric private var size: CGFloat
    @Environment(\.legibilityWeight) private var legibility

    init(style: Font.TextStyle, scale: CGFloat) {
        self.style = style
        self.scale = scale
        _size = ScaledMetric(wrappedValue: TypeRole.size(of: style), relativeTo: style)
    }

    @ViewBuilder func body(content: Content) -> some View {
        if let faces = Typography.faces, let name = faces.capsFace(bolder: legibility == .bold) {
            content
                .font(.custom(name, size: TypeRole.size(of: style) * scale, relativeTo: style))
                .tracking(size * faces.capsTracking * scale)
        } else if scale < 1 {
            // The style's size now, scaled: the same face, smaller.
            content
                .font(.system(size: size * scale, weight: .semibold).width(.expanded))
                .tracking(1.4 * scale)
        } else {
            content
                .font(.system(style, weight: .semibold).width(.expanded))
                .tracking(1.4)
        }
    }
}

/// Words with figures in them that are read off the instrument: the plate's
/// caps row, big figure, small row and harbour row, and the board's answer
/// line. In a pairing with readout figures (Suffix Serif), the figures are
/// set in Charter's, which are lining and tabular, so a heading or a
/// distance holds still as it changes, sits on the line, and its 1 never
/// reads as an I (`docs/type.md`, section 4). The words around them keep
/// the face the environment gives them (`typeface`, `capsLabel`). Without
/// readout figures (`now`, a build without the licensed fonts), plain Text,
/// exactly as before: callers that held their figures to even widths then
/// still add `.monospacedDigit()` (the caps row's right side, the big
/// figure), which does nothing to Charter's. Which characters are figures:
/// `FigureRuns` in the core.
struct Readout: View {
    let text: String
    /// The text style the words are set at, and below 1 the caps' scale
    /// (`CapsLabel`), so the figures grow and shrink with them; or a fixed size.
    private let size: Size
    /// Whether the words are a bold face (the caps, the big figure).
    let bold: Bool
    @Environment(\.legibilityWeight) private var legibility

    private enum Size {
        case style(Font.TextStyle, scale: CGFloat)
        case fixed(CGFloat)
    }

    init(_ text: String, style: Font.TextStyle, bold: Bool = false, scale: CGFloat = 1) {
        self.text = text
        self.size = .style(style, scale: scale)
        self.bold = bold
    }

    /// At a size of its own, as the cards and the paper set their words.
    init(_ text: String, fixedSize: CGFloat, bold: Bool = false) {
        self.text = text
        self.size = .fixed(fixedSize)
        self.bold = bold
    }

    var body: some View {
        if let face = Typography.faces?.figureFace(bold: bold, bolder: legibility == .bold) {
            let font = figureFont(face)
            FigureRuns.split(text).reduce(Text(verbatim: "")) { line, run in
                let piece = Text(verbatim: run.text)
                return Text("\(line)\(run.isFigure ? piece.font(font) : piece)")
            }
        } else {
            Text(text)
        }
    }

    private func figureFont(_ face: String) -> Font {
        switch size {
        case .style(let style, let scale): .custom(face, size: TypeRole.size(of: style) * scale, relativeTo: style)
        case .fixed(let points): .custom(face, fixedSize: points)
        }
    }
}

/// Text cut into brass: dark in the groove, and a hairline of light where the
/// groove's far wall faces the light. That wall is on the side away from the
/// light, so the hairline sits along the shadow's direction. It takes the
/// brass's own light and fades as the light falls lower across the plate.
/// With the light overhead it settles just below the letters.
struct Engraved: ViewModifier {
    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?

    func body(content: Content) -> some View {
        let light = instrument?.plate ?? .studio
        let lip = Self.lip(light)
        content
            .foregroundStyle(Palette.engraving)
            .shadow(color: Color(rgb: light.brassLight, opacity: 0.38 * light.facing), radius: 0, x: lip.width, y: lip.height)
    }

    /// The hairline's offset on screen, 0.8 pt away from the light.
    static func lip(_ light: SurfaceLight) -> CGSize {
        let away = light.shadow(height: 1)
        let lean = smoothstep(0.05, 0.3, away.length)
        let direction = (away.normalized * lean + Vector2(0, -1) * (1 - lean)).normalized
        return direction.screen(0.8)
    }
}

/// Lays its one subview, a centred paragraph, out at the narrowest width that
/// needs no more lines than the widest would: lines of even length, and no
/// last line left with one word. Citations and the paper's body.
struct Balanced: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let text = subviews.first else { return .zero }
        let width = Self.width(for: text, within: proposal.width)
        let size = text.sizeThatFits(ProposedViewSize(width: width, height: nil))
        // Take the whole width offered, so the paragraph stays centred in it.
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        return CGSize(width: offered ?? size.width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let text = subviews.first else { return }
        let width = Self.width(for: text, within: bounds.width)
        text.place(at: CGPoint(x: bounds.midX, y: bounds.minY), anchor: .top, proposal: ProposedViewSize(width: width, height: nil))
    }

    /// The narrowest width at which the paragraph is no taller than at the
    /// widest: a few measurements, halving the range each time.
    private static func width(for text: LayoutSubview, within available: CGFloat?) -> CGFloat {
        let widest = available.flatMap { $0.isFinite ? $0 : nil } ?? text.sizeThatFits(.unspecified).width
        let height = text.sizeThatFits(ProposedViewSize(width: widest, height: nil)).height
        var low = widest * 0.4, high = widest
        for _ in 0..<10 {
            let middle = (low + high) / 2
            if text.sizeThatFits(ProposedViewSize(width: middle, height: nil)).height <= height + 0.5 {
                high = middle
            } else {
                low = middle
            }
        }
        return high.rounded(.up)
    }
}

extension View {
    func capsLabel(_ style: Font.TextStyle = .caption2, scale: CGFloat = 1) -> some View {
        modifier(CapsLabel(style: style, scale: scale))
    }
    func engraved() -> some View { modifier(Engraved()) }
    /// A role's face (`TypeRole`) on this view and the words in it.
    func typeface(_ role: TypeRole) -> some View { modifier(Typeface(role: role)) }
    /// A menu's title in the pairing's heading face, beside `navigationTitle`. Nothing for `now`.
    func typesetTitle(_ title: String) -> some View { modifier(TypesetTitle(title: title)) }
}

// MARK: - Surfaces

/// Navy wool: a deep vignette with the faintest twill, in the room's light.
/// The bright middle leans a little toward the key light, and the whole cloth
/// lifts or dims a few percent with the light from everywhere. The cloth's own
/// colours are scaled rather than greyed, so at night it stays navy. `lift`
/// scales them further: the board's cloth is lifted 6 % off the room's.
struct WoolBackground: View {
    var fillsScreen = true
    var room: SurfaceLight = .studio
    var lift: Double = 1

    var body: some View {
        let level = Self.level(in: room) * lift
        let lean = Self.lean(in: room)
        ZStack {
            RadialGradient(
                colors: Self.cloth.map { Color(rgb: $0 * level) },
                center: UnitPoint(x: CGFloat(0.5 + lean.x), y: CGFloat(0.36 - lean.y)),
                startRadius: 10,
                endRadius: 720
            )
            WoolTwill()
        }
        .allowsHitTesting(false)
        .ignoresSafeArea(edges: fillsScreen ? .all : [])
    }

    /// `Palette.navyLift`, `navy` and `navyDeep`, centre to edge, as light
    /// levels the room can scale.
    private static let cloth = [
        RGB(0x1A / 255, 0x27 / 255, 0x3C / 255),
        RGB(0x11 / 255, 0x1C / 255, 0x2E / 255),
        RGB(0x07 / 255, 0x0D / 255, 0x16 / 255),
    ]

    /// 1 under the studio light, a few percent darker under a night sky and a
    /// touch brighter by day.
    private static func level(in room: SurfaceLight) -> Double {
        let change = 0.3 * (room.ambient.luma - SurfaceLight.studio.ambient.luma)
        return min(1.05, max(0.93, 1 + change))
    }

    /// How far the bright middle leans toward the light: device space (y up),
    /// fractions of the screen, never more than 6 %. A faint key light hardly
    /// moves it.
    private static func lean(in room: SurfaceLight) -> Vector2 {
        room.light.xy.clamped(to: 1) * (0.06 * min(1, max(0, room.keyIntensity)))
    }
}

/// The twill on its own, with nothing to change, so a new light doesn't redraw it.
private struct WoolTwill: View {
    var body: some View {
        Canvas { context, size in
            var twill = Path()
            var x = -size.height
            while x < size.width {
                twill.move(to: CGPoint(x: x, y: 0))
                twill.addLine(to: CGPoint(x: x + size.height, y: size.height))
                x += 3
            }
            context.stroke(twill, with: .color(.white.opacity(0.017)), lineWidth: 0.5)
        }
    }
}

/// The wool in the driver's slow room light. Without a driver (previews,
/// still pictures) it takes the studio light.
struct LitWool: View {
    var fillsScreen: Bool

    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?

    init(fillsScreen: Bool = true) {
        self.fillsScreen = fillsScreen
    }

    var body: some View {
        WoolBackground(fillsScreen: fillsScreen, room: instrument?.room ?? .studio)
    }
}

/// Fine horizontal brushing for plates.
struct BrushedLines: View {
    var body: some View {
        Canvas { context, size in
            var light = Path(), dark = Path()
            var y: CGFloat = 0
            var flip = false
            while y < size.height {
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y))
                line.addLine(to: CGPoint(x: size.width, y: y))
                if flip { light.addPath(line) } else { dark.addPath(line) }
                flip.toggle()
                y += 1.4
            }
            context.stroke(light, with: .color(.white.opacity(0.07)), lineWidth: 0.5)
            context.stroke(dark, with: .color(.black.opacity(0.05)), lineWidth: 0.5)
        }
        .allowsHitTesting(false)
    }
}

/// The flat brass around the compass: how far it stands off the wool, and how
/// dark it may get. Heights are fractions of `scale` points, about the
/// compass's own radius, so a plate's shadow falls the same way and as far as
/// the compass's would at that height.
enum Relief {
    static let scale: CGFloat = 180
    /// The nameplate's height is the one in "Heights" in docs/instrument.md.
    static let plate = 0.05
    static let button = 0.033
    static let pressedButton = 0.012
    static let screw = 0.003
    /// The switchboard's cloth over the room's, a switch's shoe over its
    /// slot's floor, and how deep the slot is cut.
    static let board = 0.02
    static let shoe = 0.02
    static let slotDepth = 0.012

    /// Keepsakes aren't at the compass's scale: their heights are fractions of
    /// the pin's (or the seal's) own width, the second table under "Heights" in
    /// docs/instrument.md.
    enum Pin {
        /// The pin over the wool; the reveal lifts it from `lifting`.
        static let pin = 0.04
        static let lifting = 0.01
        /// A star pin's medallion over its rays.
        static let medallion = 0.012
        /// The emblem over the enamel.
        static let emblem = 0.02
        /// The cloison over the enamel.
        static let cloison = 0.006
        /// The enamel's cell, below the gilt.
        static let cell = 0.008
        /// The seal over the wool or the paper.
        static let seal = 0.03
        /// An empty place, pressed into the wool.
        static let emptyPlace = 0.03
        /// A ribbon over the wool, as a fraction of its width.
        static let ribbon = 0.02
    }

    /// What to multiply flat brass by. The nameplate and the buttons carry
    /// engraved text, so like the card they're never lit below a floor that
    /// keeps it readable at night; the bezel, which carries none, can go darker.
    static func tint(_ light: SurfaceLight) -> Color {
        Color(rgb: light.brassLight.clamped(0.9, 1.15))
    }
}

struct ScrewHead: View {
    var slotAngle: Double
    var size: CGFloat = 9
    var light: SurfaceLight = .studio

    var body: some View {
        // The domed head's highlight sits on the side facing the light.
        let toward = light.light.xy.clamped(to: 1)
        let highlight = UnitPoint(x: CGFloat(0.5 + 0.3 * toward.x), y: CGFloat(0.5 - 0.3 * toward.y))
        let shadow = light.shadow(height: Relief.screw).screen(Relief.scale)
        Circle()
            .fill(EllipticalGradient(colors: [Palette.brassLight, Palette.brass, Palette.brassDark], center: highlight, startRadiusFraction: 0, endRadiusFraction: 0.7))
            .overlay(Circle().strokeBorder(Palette.brassDeep.opacity(0.6), lineWidth: 0.6))
            .overlay(
                Capsule()
                    .fill(Palette.brassDeep.opacity(0.75))
                    .frame(width: size * 0.78, height: max(1, size * 0.13))
                    .rotationEffect(.degrees(slotAngle))
            )
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(0.46 * (0.35 + 0.65 * light.shadowStrength)), radius: 0.5, x: shadow.width, y: shadow.height)
    }
}

/// A brass edge lit by `light`: bright where it faces the light, dark
/// opposite, and lit all round when the light is straight overhead.
struct PlateEdge<EdgeShape: InsettableShape>: View {
    var shape: EdgeShape
    var light: SurfaceLight
    var lineWidth: CGFloat = 1.2

    var body: some View {
        let contrast = smoothstep(0.05, 0.45, light.light.xy.length)
        ZStack {
            shape.strokeBorder(Palette.brass, lineWidth: lineWidth)
            shape.strokeBorder(Brass.edge(toward: light.lightAngle), lineWidth: lineWidth)
                .opacity(contrast)
        }
    }
}

/// A screwed-on brass nameplate, in the same light as the compass. Brushing
/// across the grain spreads a highlight along it, so the plate shows a soft
/// upright band of light on the light's side, fading as the light moves off
/// toward its edge. The edge facing the light catches it, and the shadow falls
/// on the wool the way the compass's does.
struct BrassPlate: View {
    var cornerRadius: CGFloat = 18
    var light: SurfaceLight = .studio

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let shadow = light.shadow(height: Relief.plate).screen(Relief.scale)
        shape
            .fill(Brass.plate)
            .overlay(BrushedLines().clipShape(shape))
            .overlay(Self.sheen(light).clipShape(shape))
            .overlay(shape.inset(by: 7).stroke(Palette.brassDark.opacity(0.55), lineWidth: 0.8))
            .overlay(shape.inset(by: 7.8).stroke(Palette.brassLight.opacity(0.45), lineWidth: 0.5))
            .overlay(PlateEdge(shape: shape, light: light))
            .overlay(alignment: .topLeading) { ScrewHead(slotAngle: 35, light: light).padding(12) }
            .overlay(alignment: .topTrailing) { ScrewHead(slotAngle: -20, light: light).padding(12) }
            .overlay(alignment: .bottomLeading) { ScrewHead(slotAngle: 80, light: light).padding(12) }
            .overlay(alignment: .bottomTrailing) { ScrewHead(slotAngle: 10, light: light).padding(12) }
            .colorMultiply(Relief.tint(light))
            .shadow(
                color: .black.opacity(0.66 * (0.35 + 0.65 * light.shadowStrength)),
                radius: CGFloat(10 + 12 * light.softness),
                x: shadow.width,
                y: shadow.height
            )
    }

    /// The band of light across the brushing, in the key light's colour. It
    /// slides toward the light and needs the light in front of the plate.
    static func sheen(_ light: SurfaceLight) -> LinearGradient {
        let across = min(1, max(-1, light.light.x))
        let centre = 0.5 + 0.4 * across
        let strength = max(0, light.keyIntensity) * (1 - abs(across)) * smoothstep(-0.05, 0.25, light.light.z)
        return LinearGradient(
            colors: [
                Color(rgb: light.keyColor, opacity: 0),
                Color(rgb: light.keyColor, opacity: 0.3 * strength),
                Color(rgb: light.keyColor, opacity: 0),
            ],
            startPoint: UnitPoint(x: CGFloat(centre - 0.22), y: 0.5),
            endPoint: UnitPoint(x: CGFloat(centre + 0.22), y: 0.5)
        )
    }
}

/// The nameplate in the compass's own light, so its sheen and shadow move with
/// the instrument's. The driver republishes that light only when it visibly
/// changes, so the plate isn't redrawn for every frame. Without a driver, the
/// studio light.
struct LitPlate: View {
    var cornerRadius: CGFloat

    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?

    init(cornerRadius: CGFloat = 18) {
        self.cornerRadius = cornerRadius
    }

    var body: some View {
        BrassPlate(cornerRadius: cornerRadius, light: light)
    }

    private var light: SurfaceLight {
        guard let instrument else { return .studio }
        return instrument.plate
    }
}

// MARK: - Buttons

struct BrassButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        BrassButtonBody(configuration: configuration)
    }

    /// A brass push button in the room's light. Pressed, it sinks toward the
    /// wool: it moves down, its shadow shortens and tightens, it darkens a
    /// little, and a light tap is felt as it goes down.
    private struct BrassButtonBody: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var isEnabled
        @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?
        @AppStorage(DefaultsKey.haptics) private var hapticsOn = true

        var body: some View {
            let pressed = configuration.isPressed
            let light = instrument?.room ?? .studio
            let height = pressed ? Relief.pressedButton : Relief.button
            let shadow = light.shadow(height: height).screen(Relief.scale)
            let blur = pressed ? 2.5 + 3 * light.softness : 6 + 8 * light.softness
            let darkness = (pressed ? 0.7 : 0.6) * (0.35 + 0.65 * light.shadowStrength)
            let feel = hapticsOn
            configuration.label
                .typeface(.button(bold: true))
                // A label that wraps at large sizes stays centred in the capsule.
                .multilineTextAlignment(.center)
                .engraved()
                .padding(.horizontal, 24)
                .padding(.vertical, 15)
                .frame(maxWidth: .infinity)
                .background(
                    Capsule()
                        .fill(Brass.plate)
                        .overlay(BrushedLines().clipShape(Capsule()))
                        .overlay(Capsule().inset(by: 4).stroke(Palette.brassDark.opacity(0.5), lineWidth: 0.7))
                        .overlay(PlateEdge(shape: Capsule(), light: light))
                        .colorMultiply(Relief.tint(light))
                )
                .brightness(pressed ? -0.06 : 0)
                .offset(y: pressed ? 1.5 : 0)
                .saturation(isEnabled ? 1 : 0.15)
                .opacity(isEnabled ? 1 : 0.45)
                .shadow(color: .black.opacity(darkness), radius: CGFloat(blur), x: shadow.width, y: shadow.height)
                .animation(.easeOut(duration: 0.14), value: pressed)
                .sensoryFeedback(.impact(weight: .light), trigger: pressed, condition: { _, isDown in isDown && feel })
        }
    }
}

/// A quieter button: brass hairline on navy. `compact` is the harbour
/// sheet's row button (Steer for): its own width, in the subheadline serif.
struct GhostButtonStyle: ButtonStyle {
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        GhostButtonBody(configuration: configuration, compact: compact)
    }

    private struct GhostButtonBody: View {
        let configuration: ButtonStyleConfiguration
        let compact: Bool
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .typeface(compact ? .serif(.subheadline) : .button(bold: false))
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.brassLight)
                .padding(.horizontal, compact ? 14 : 20)
                .padding(.vertical, compact ? 8 : 15)
                .frame(maxWidth: compact ? nil : .infinity)
                .background(Capsule().strokeBorder(Palette.brass.opacity(0.6), lineWidth: 0.9))
                .contentShape(Capsule())
                .opacity(configuration.isPressed ? 0.6 : isEnabled ? 1 : 0.45)
        }
    }
}

// MARK: - The switchboard's brass

/// A switch's shoe: a flat brass block that slides in its slot, the same
/// brass as the nameplate and the push buttons, in the room's light. Its lit
/// edge faces the light and its shadow lies on the slot's floor away from it.
/// Three engraved grip lines. The harbour's short toggles take a narrower
/// shoe with one (`BrassToggle`).
struct BrassShoe: View {
    static let size = CGSize(width: 88, height: 26)
    var width: CGFloat = BrassShoe.size.width
    var grips = 3

    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let light = instrument?.room ?? .studio
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        let shadow = light.shadow(height: Relief.shoe).screen(Relief.scale)
        ZStack {
            shape
                .fill(Brass.plate)
                .overlay(BrushedLines().clipShape(shape))
                .overlay(BrassPlate.sheen(light).clipShape(shape))
                .overlay(PlateEdge(shape: shape, light: light, lineWidth: 1))
                .overlay {
                    if contrast == .increased {
                        shape.inset(by: 1.5).stroke(Palette.engraving, lineWidth: 1)
                    }
                }
                .colorMultiply(Relief.tint(light))
                .shadow(
                    color: .black.opacity(0.6 * (0.35 + 0.65 * light.shadowStrength)),
                    radius: 2.5,
                    x: shadow.width,
                    y: shadow.height
                )
            HStack(spacing: 3.8) {
                ForEach(0..<grips, id: \.self) { _ in
                    Rectangle().frame(width: 1.2, height: 12)
                }
            }
            .engraved()
        }
        .frame(width: width, height: Self.size.height)
        .accessibilityHidden(true)
    }
}

/// The slot a switch's shoe runs in, cut 0.012 r into the board: a dark
/// floor, a brass hairline round it, and a centre mark where the detent gives
/// way. The walls on the light's side shade the floor beside them; the far
/// walls catch a hairline of light.
struct EngravedSlot: View {
    static let height: CGFloat = 30

    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let light = instrument?.room ?? .studio
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        // How far the near walls' shadow reaches across the floor, and which way.
        let reach = CGFloat(light.shadow(height: Relief.slotDepth).length) * Relief.scale
        let away = Engraved.lip(light)   // 0.8 pt, away from the light
        let unit = CGSize(width: away.width / 0.8, height: away.height / 0.8)
        let wall = max(0.6, reach)
        shape
            .fill(Color(hex: 0x0A111D))
            .overlay(
                shape
                    .stroke(Color.black.opacity(0.55), lineWidth: wall)
                    .offset(x: unit.width * wall, y: unit.height * wall)
                    .blur(radius: 0.6)
                    .clipShape(shape)
            )
            .overlay(
                shape
                    .stroke(Palette.brassLight.opacity(0.10), lineWidth: 1)
                    .offset(x: -unit.width, y: -unit.height)
                    .clipShape(shape)
            )
            .overlay(alignment: .top) { centreMark }
            .overlay(alignment: .bottom) { centreMark }
            .overlay(shape.strokeBorder(Palette.brass.opacity(contrast == .increased ? 1 : 0.38), lineWidth: 0.8))
            .frame(height: Self.height)
            .accessibilityHidden(true)
    }

    private var centreMark: some View {
        Rectangle()
            .fill(Palette.brass.opacity(contrast == .increased ? 0.8 : 0.38))
            .frame(width: 0.8, height: 6)
    }
}

/// The board's top edge: a brass hairline, bright where it faces the light
/// and brass deep opposite, as `PlateEdge` lights an edge.
struct BrassHairline: View {
    var light: SurfaceLight

    var body: some View {
        let contrast = smoothstep(0.05, 0.45, light.light.xy.length)
        ZStack {
            Rectangle().fill(Palette.brass)
            Rectangle().fill(Brass.edge(toward: light.lightAngle)).opacity(contrast)
        }
        .frame(height: 0.8)
        .accessibilityHidden(true)
    }
}

struct SectionTitle: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        // The words take the width they need and the rule takes what's left,
        // so a heading wraps only when it's wider than the row.
        HStack(spacing: 12) {
            Text(text).capsLabel(.caption).foregroundStyle(Palette.brass)
                .layoutPriority(1)
            Rectangle().fill(Palette.brass.opacity(0.25))
                .frame(height: 0.7)
                .frame(minWidth: 24)
        }
    }
}

// MARK: - Chrome

/// The floating header buttons share one Liquid Glass container, so their
/// glass is rendered together.
struct ChromeGlassGroup<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        GlassEffectContainer { content }
    }
}

enum ChromeShape {
    case circle, capsule
}

/// System glass for a floating header button, untinted.
private struct ChromeGlass: ViewModifier {
    var shape: ChromeShape

    func body(content: Content) -> some View {
        content.glassEffect(.regular.interactive(), in: shape == .circle ? AnyShape(Circle()) : AnyShape(Capsule()))
    }
}

extension View {
    func chromeGlass(_ shape: ChromeShape) -> some View { modifier(ChromeGlass(shape: shape)) }
}
