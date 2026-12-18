import SwiftUI
import UIKit
import CoreText
import BinnacleCore

// The share cards' sheet: the faces they're set in, the layout worked out from
// them, and the pieces every card is drawn from. Where everything sits is the
// core's `CardPlan` (BinnacleCore/CardSheet.swift, tested on Linux), from
// `CardMetrics`; this file measures the words for it and draws what it plans.
// Every value is Claude's default, the owner's to change.

// MARK: - Faces

/// The cards' faces, each resolved once to a font that is both measured (with
/// CoreText) and drawn (SwiftUI's `Font(CTFont)` of the same font), so the
/// layout measures exactly what's drawn, mixed runs and all. Suffix Serif by
/// the app's pairing (`Typography.faces`); in a build without the licensed
/// fonts, the faces `TypeRole` falls back to (New York, SF Pro Expanded caps),
/// measured just the same.
struct CardFaces: CardMeasure {
    /// One run of a line: its text, its font, and how far it's raised.
    struct Piece {
        var text: String
        var font: UIFont
        var rise: CGFloat
    }

    /// Charter's figures, for a run of figures in Suffix: lining and tabular
    /// (Suffix has one set, old-style, and its 1 is drawn like a small capital I).
    private enum Charter {
        static let roman = "Charter-Roman"
        static let bold = "Charter-Bold"
        static let italic = "Charter-Italic"
    }

    /// The face for a style's words.
    static func font(_ face: CardStyle.Face, size: Double) -> UIFont {
        let faces = Typography.faces
        let name: String? = switch face {
        case .caps: faces?.caps
        case .title: faces?.bold
        case .italic: faces?.italic
        case .figures: faces?.figures
        case .sans: nil
        }
        if let name, let font = UIFont(name: name, size: CGFloat(size)) { return font }
        return fallback(face, size: CGFloat(size))
    }

    /// What `TypeRole` sets without the pairing's faces: SF Pro Expanded
    /// semibold caps, New York for words, SF Pro for the credit.
    private static func fallback(_ face: CardStyle.Face, size: CGFloat) -> UIFont {
        switch face {
        case .caps: return UIFont.systemFont(ofSize: size, weight: .semibold, width: .expanded)
        case .title: return serif(UIFont.systemFont(ofSize: size, weight: .semibold), italic: false)
        case .italic: return serif(UIFont.systemFont(ofSize: size, weight: .regular), italic: true)
        case .figures: return serif(UIFont.systemFont(ofSize: size, weight: .regular), italic: false)
        case .sans: return UIFont.systemFont(ofSize: size, weight: .regular)
        }
    }

    private static func serif(_ font: UIFont, italic: Bool) -> UIFont {
        var descriptor = font.fontDescriptor
        if let serif = descriptor.withDesign(.serif) { descriptor = serif }
        if italic, let slanted = descriptor.withSymbolicTraits(.traitItalic) { descriptor = slanted }
        return UIFont(descriptor: descriptor, size: font.pointSize)
    }

    /// The font for a run of figures in a style, or nil to keep the words'.
    /// Caps take Charter Bold's, as every caps line with figures does
    /// (`Readout`). Elsewhere Suffix keeps its own old-style figures, as the
    /// design asks ("Commissioned 2026"), unless the run holds a 1, which
    /// Suffix draws like a small capital I: then Charter's, in the line's
    /// weight and slant ("Commissioned 2031", a pub called "The 1820 Bar").
    /// Claude's default, the owner's to change. Without the pairing's
    /// figures (a build without the fonts), the words' own, as `Readout`.
    private static func figureFont(_ style: CardStyle, run: String) -> UIFont? {
        guard Typography.faces?.figures != nil else { return nil }
        let size = CGFloat(style.size)
        switch style.face {
        case .caps: return UIFont(name: Typography.faces?.figuresBold ?? Charter.bold, size: size)
        case .title where run.contains("1"): return UIFont(name: Charter.bold, size: size)
        case .italic where run.contains("1"): return UIFont(name: Charter.italic, size: size)
        case .figures: return UIFont(name: Typography.faces?.figures ?? Charter.roman, size: size)
        default: return nil
        }
    }

    /// A line as it's set: caps upper-cased, figures in their own face, and
    /// each middle dot in caps raised onto the capitals' middle.
    static func pieces(_ text: String, _ style: CardStyle) -> [Piece] {
        let set = style.face == .caps ? text.uppercased() : text
        let words = font(style.face, size: style.size)
        let rise = style.face == .caps ? CGFloat(CardMetrics(.story).middleDotRise * style.size) : 0
        var pieces: [Piece] = []
        for run in FigureRuns.split(set) {
            if run.isFigure {
                pieces.append(Piece(text: run.text, font: figureFont(style, run: run.text) ?? words, rise: 0))
                continue
            }
            // The words, cut round each middle dot so it can be raised.
            var current = ""
            for c in run.text {
                if c == "·" && rise != 0 {
                    if !current.isEmpty { pieces.append(Piece(text: current, font: words, rise: 0)) }
                    pieces.append(Piece(text: "·", font: words, rise: rise))
                    current = ""
                } else {
                    current.append(c)
                }
            }
            if !current.isEmpty { pieces.append(Piece(text: current, font: words, rise: 0)) }
        }
        return pieces
    }

    /// The line for CoreText: each piece's font, its tracking and the dots'
    /// rise, under CoreText's own keys. Its tracking (`kCTTrackingAttributeName`)
    /// is documented to behave as the tracking SwiftUI's `tracking(_:)` draws
    /// with: trailing whitespace after each letter, and nonessential ligatures
    /// off when it isn't 0. The line was measured with `kern` until run
    /// 50274972688; CoreText's reference says a kern of 0 does no kerning at
    /// all, so lines with no tracking were measured without the font's pair
    /// kerning and drawn with it. Neither UIKit's tracking key nor its
    /// baseline offset is listed among the attributes CoreText reads.
    private static let trackingKey = NSAttributedString.Key(kCTTrackingAttributeName as String)
    private static let riseKey = NSAttributedString.Key(kCTBaselineOffsetAttributeName as String)

    private static func line(_ text: String, _ style: CardStyle) -> CTLine {
        let attributed = NSMutableAttributedString()
        for piece in pieces(text, style) {
            var attributes: [NSAttributedString.Key: Any] = [.font: piece.font, trackingKey: CGFloat(style.tracking)]
            if piece.rise != 0 { attributes[riseKey] = piece.rise }
            attributed.append(NSAttributedString(string: piece.text, attributes: attributes))
        }
        // An immutable copy, bridged to CoreText (CFAttributedString is NSAttributedString's toll-free twin).
        return CTLineCreateWithAttributedString(NSAttributedString(attributedString: attributed) as CFAttributedString)
    }

    func width(_ text: String, _ style: CardStyle) -> Double {
        guard !text.isEmpty else { return 0 }
        return CTLineGetTypographicBounds(Self.line(text, style), nil, nil, nil) - style.tracking
    }

    func ink(_ text: String, _ style: CardStyle) -> CardInk {
        guard !text.isEmpty else { return CardInk(ascent: 0, descent: 0, width: 0) }
        // The glyphs' outlines, not their typographic boxes; CoreText's y is up.
        let bounds = CTLineGetBoundsWithOptions(Self.line(text, style), .useGlyphPathBounds)
        return CardInk(ascent: Double(bounds.maxY), descent: Double(-bounds.minY), width: Double(bounds.width))
    }

    /// Where to draw a line so its ink, not its frame, is centred on `x`
    /// (the card's points), with its start on a whole pixel: the width of a
    /// frame to set the line in from its leading edge, and how far to move
    /// that frame from the axis it is centred on. Both are whole pixels, so
    /// SwiftUI's own rounding has nothing left to move. Centring the line's
    /// own frame left it to SwiftUI, which rounds the frame and its place to
    /// the pixel grid: every line moved by whole pixels in run 50274972688.
    /// The first and last letters' side bearings differ, and a tracked line's
    /// frame runs on past its ink by the tracking, so the plan measures ink
    /// (`ink(_:_:)`) and the line is placed by its ink too: the ink as it's
    /// drawn (`drawnInk`). Placed by CoreText's glyph-path bounds, 62 to 65
    /// of 169 line measurements still sat more than half a pixel left of the
    /// axis in run 50366107284 (eight at −0.50; down to 1.56 px, "Café de Kade").
    static func placement(_ text: String, _ style: CardStyle, centre x: CGFloat, axis: CGFloat, scale: CGFloat)
        -> (frame: CGFloat, offset: CGFloat) {
        guard !text.isEmpty else { return (0, x - axis) }
        let line = Self.line(text, style)
        let pixel = 1 / max(scale, 1)
        // The frame: the typographic width, trailing tracking and all, and a
        // pixel or two to spare, in an even count of pixels so its centre lies on one.
        let advance = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        let frame = ((advance / pixel + 2) / 2).rounded(.up) * 2 * pixel
        // The line's start, on the nearest pixel to where its drawn ink is centred on x.
        let ink = drawnInk(line, pixel: pixel) ?? {
            let glyphs = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
            return (glyphs.minX, glyphs.maxX)
        }()
        let start = ((x - (ink.minX + ink.maxX) / 2) / pixel).rounded() * pixel
        return (frame, start - (axis - frame / 2))
    }

    /// The line's ink from its start as it's drawn there on a whole pixel: each
    /// glyph's outline at its origin brought down to a whole pixel, the outline
    /// measured by its own points (`boundingBoxOfPath`), not its curves'
    /// control points. Run 50366107284's cards bear out both. Each glyph sat
    /// where its origin floored to a whole pixel puts it (six tracked caps
    /// lines fit at 0.07 to 0.12 px, against 0.39 to 0.51 rounded), so a
    /// line's ink lost up to a pixel at its end against CoreText's measure.
    /// And CoreText's glyph-path bounds behaved as the outlines' control
    /// points (inference), which run 2 px past the curve of Suffix's "e" at
    /// the cards' 40 pt. This model, run on the real fonts with HarfBuzz,
    /// gave 117 of that run's line centres to 0.06 px (sd; at most 0.18) and,
    /// with the start chosen by it, leaves 2 to 6 of them more than half a
    /// pixel out (four sit on a tie at exactly half a pixel), by 0.53 at
    /// most, against 33. Whole-pixel starts can't do better than half a
    /// pixel. A glyph drawn with no outline, such as a colour emoji's bitmap
    /// in a pub's name, counts by the font's own box for it. nil if no glyph
    /// has either.
    private static func drawnInk(_ line: CTLine, pixel: CGFloat) -> (minX: CGFloat, maxX: CGFloat)? {
        var low = CGFloat.infinity, high = -CGFloat.infinity
        let runs = CTLineGetGlyphRuns(line) as! [CTRun]
        for run in runs {
            let count = CTRunGetGlyphCount(run)
            guard count > 0, let face = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] else { continue }
            let font = face as! CTFont
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var origins = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: 0), &origins)
            for (glyph, origin) in zip(glyphs, origins) {
                var box = CTFontCreatePathForGlyph(font, glyph, nil)?.boundingBoxOfPath ?? .null
                if box.isNull || box.width <= 0 {
                    var one = glyph
                    box = CTFontGetBoundingRectsForGlyphs(font, .default, &one, nil, 1)
                }
                // A space has neither.
                guard !box.isNull, box.width > 0 else { continue }
                // A thousandth of a pixel for float noise at a whole pixel.
                let x = (origin.x / pixel + 0.001).rounded(.down) * pixel
                low = min(low, x + box.minX)
                high = max(high, x + box.maxX)
            }
        }
        return low <= high ? (low, high) : nil
    }

    /// The line for SwiftUI, from the same pieces and fonts.
    static func text(_ text: String, _ style: CardStyle) -> Text {
        pieces(text, style).reduce(Text(verbatim: "")) { line, piece in
            var run = Text(verbatim: piece.text).font(Font(piece.font as CTFont)).tracking(CGFloat(style.tracking))
            if piece.rise != 0 { run = run.baselineOffset(piece.rise) }
            return Text("\(line)\(run)")
        }
    }
}

// MARK: - Layout

/// Each card's plan, measured with the cards' faces: what the card views draw.
@MainActor
enum CardLayout {
    static let faces = CardFaces()

    static func pin(_ lines: CardLines, badge: BadgeID, format: KeepsakeFormat) -> CardPlan {
        .pin(lines, form: badge.pin.form.onCard, format: format, measure: faces)
    }

    static func serviceRecord(_ lines: CardLines, pins: Int, format: KeepsakeFormat) -> CardPlan {
        .serviceRecord(lines, pins: pins, format: format, measure: faces)
    }

    static func promotion(_ lines: CardLines, format: KeepsakeFormat) -> CardPlan {
        .promotion(lines, format: format, measure: faces)
    }

    static func rendezvous(_ rendezvous: Rendezvous, format: KeepsakeFormat) -> CardPlan {
        .rendezvous(rendezvous, format: format, measure: faces)
    }

    /// A piece's height over the card for its lift (`CardMetrics.lift`): its
    /// shadows grow with it.
    static func height(lift: Double) -> Double { Relief.Pin.pin * lift }

    /// Whether the cards' compass is drawn with its Metal shaders (turned
    /// brass, the crystal), as on the compass screen, or painted. CI's probe
    /// pair (`story-compass-shaders.png` beside `story-compass-painted.png`,
    /// `ShareCards.exportForCI`) showed ImageRenderer draws the shaders in run
    /// 50236439048: the turned bezel, the turned crown with its jewel, the
    /// crystal's glint. So the cards have the real compass. Claude's default,
    /// the owner's to change: false puts the painted one back.
    nonisolated static let compassShaders = true
}

extension PinStyle.Form {
    /// The form as the card's ring reads it.
    var onCard: CardPinForm {
        switch self {
        case .roundel: .roundel
        case .shield: .shield
        case .lozenge: .lozenge
        case .star: .star
        }
    }
}

// MARK: - Words

/// The colour of each kind of line (the design's colour table): ivory at 100%
/// for titles and figures, 86% for the pub line and the address, 82% for
/// italics; sea grey for the sign-off, units and the commission year; brass
/// for the header only; ink and rose on the paper.
enum CardColour {
    static func of(_ role: CardPlan.Role) -> Color {
        switch role {
        case .header: Palette.brass
        case .signOff, .unit, .commissioned: Palette.seaGrey
        case .title, .figure: Palette.ivory
        case .smallItalic, .italic: Palette.ivory.opacity(0.82)
        case .pubLine: Palette.ivory.opacity(0.86)
        case .paperKind, .paperRank: Palette.ink
        case .paperBody: Palette.rose
        }
    }
}

/// One line of a plan at its baseline and centre, in its face and colour.
/// For a `ZStack(alignment: .top)` the card's size (`baseline(_:)`).
struct CardText: View {
    let line: CardPlan.Line
    var colour: Color?
    /// The card's axis, a whole pixel: the frame is centred on it, then moved.
    var axis: CGFloat = 180
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let place = CardFaces.placement(line.text, line.style, centre: CGFloat(line.x), axis: axis, scale: displayScale)
        CardFaces.text(line.text, line.style)
            .foregroundStyle(colour ?? CardColour.of(line.role))
            .lineLimit(1)
            .fixedSize()
            .frame(width: place.frame, alignment: .leading)
            .baseline(CGFloat(line.baseline))
            .offset(x: place.offset)
    }
}

/// A title, rank or pub name as `CardTitle` broke it: its big lines and its
/// small italic ones, each at its own baseline.
struct CardTitleView: View {
    let lines: [CardPlan.Line]

    init(plan: CardPlan) {
        lines = plan.lines.filter { $0.role == .title || $0.role == .smallItalic }
    }

    var body: some View {
        ForEach(Array(lines.enumerated()), id: \.offset) { _, line in CardText(line: line) }
    }
}

/// The sign-off on its imprint rule (the rule is `CardLinework`'s).
struct CardSignOff: View {
    let plan: CardPlan

    var body: some View {
        ForEach(Array(plan.lines.filter { $0.role == .signOff }.enumerated()), id: \.offset) { _, line in CardText(line: line) }
    }
}

/// Every word of a plan on the card's ground: the title, the rest of the
/// lines, Google's credit directly under the Google content it credits (when
/// the card names a Google pub), and the sign-off. The paper's words are
/// `CardPaper`'s, printed into its stock.
struct CardWords: View {
    let plan: CardPlan

    /// Drawn by someone else: the title (`CardTitleView`), the sign-off
    /// (`CardSignOff`) and the paper's words (`CardPaper`).
    private static let elsewhere: Set<CardPlan.Role> = [.title, .smallItalic, .signOff, .paperKind, .paperBody, .paperRank]

    var body: some View {
        CardTitleView(plan: plan)
        ForEach(Array(plan.lines.filter { !Self.elsewhere.contains($0.role) }.enumerated()), id: \.offset) { _, line in
            CardText(line: line)
        }
        if let credit = plan.credit { CardCredit(credit: credit) }
        CardSignOff(plan: plan)
    }
}

/// Google's attribution, centred directly under the last line of the Google
/// content it credits, where the plan puts it (`CardPlan.Credit`): a pin
/// card's pub line, the Rendezvous's address. Google's own white Google Maps
/// logo, unmodified, 16 pt high, with 10 pt clear above it and 5 pt below
/// before the flow's gap to the sign-off; without the logo in the bundle,
/// the words "Google Maps" as Google allows them: a sans, regular, 12 pt,
/// white, on one line, in the logo's place. Google's policy, quoted in
/// docs/google.md (developers.google.com/maps/documentation/places/web-service/policies,
/// "Last updated 2026-12-16 UTC", read 18 December 2026): "Attribution
/// should take the form of the Google Maps logo whenever possible"; "Use
/// the non-outlined logo on a plain background, like a solid color or
/// subtle gradient"; "Minimum logo height: 16dp"; "Minimum logo clear
/// space: 10dp on left, right and top, 5dp on the bottom"; "Don't modify
/// the logo in any way"; "Position attribution near the top or bottom of
/// the content, and within the same visual container"; "It must always be
/// clear to end users which content is provided by Google Maps"; for
/// words, "Font color: White, black (#1F1F1F), or gray (#5E5E5E)",
/// "Minimum font size: 12sp", "Font weight: 400". That's Claude's reading,
/// not a lawyer's, and the placement is Claude's default, the owner's to
/// change.
struct CardCredit: View {
    let credit: CardPlan.Credit

    /// Google's file, from the policy page's "Google Maps attribution assets".
    static let logo = "Cards/GoogleMapsLogoWhite"

    var body: some View {
        if UIImage(named: Self.logo) != nil {
            Image(Self.logo)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: CGFloat(credit.height))
                .offset(y: CGFloat(credit.top))
                .accessibilityLabel(Text(verbatim: credit.text))
        } else {
            let style = CardMetrics(.story).creditText
            Text(verbatim: credit.text)
                .font(Font(CardFaces.font(.sans, size: style.size) as CTFont))
                .foregroundStyle(Color.white)
                .lineLimit(1)
                .fixedSize()
                .baseline(CGFloat(credit.top + CardLayout.faces.ink("G", style).ascent))
        }
    }
}

// MARK: - Ground

/// The card's ground, lit by its one light: a pool of light over the hero,
/// leaning toward the key light as the pieces' shadows lean away from it, in
/// a field that falls to navyDeep at the corners; then the grain over it. A
/// gradient's 112% stop (the design's CSS) is kept by drawing the field's
/// ellipse 1.12 times larger with its stops drawn in by as much.
struct CardGround: View {
    let format: KeepsakeFormat
    /// The light's height: `CardPlan.lightY`.
    var lightY: Double

    var body: some View {
        let k = CardMetrics(format)
        ZStack {
            Canvas { context, size in
                let w = size.width, h = size.height
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Palette.navyDeep))
                let far = 1.12
                let field = Gradient(stops: [
                    .init(color: Color(hex: 0x1D2C43), location: 0),
                    .init(color: Palette.navyLift, location: 0.22 / far),
                    .init(color: Palette.navy, location: 0.60 / far),
                    .init(color: Color(hex: 0x0B1422), location: 0.86 / far),
                    .init(color: Palette.navyDeep, location: 1),
                ])
                Self.ellipse(field, in: context, size: size, centre: CGPoint(x: w / 2, y: CGFloat(lightY)),
                             radii: CGSize(width: w * k.field.width * far, height: h * k.field.height * far))
                let lean = PinLight.studio.toward
                let pool = Gradient(colors: [Color(.sRGB, red: 36 / 255, green: 52 / 255, blue: 78 / 255, opacity: 0.55),
                                             Color(.sRGB, red: 36 / 255, green: 52 / 255, blue: 78 / 255, opacity: 0)])
                Self.ellipse(pool, in: context, size: size,
                             centre: CGPoint(x: w / 2 + lean.dx * k.poolLean, y: CGFloat(lightY) + lean.dy * k.poolLean),
                             radii: CGSize(width: w * k.pool.width, height: h * k.pool.height))
            }
            CardGrain()
                .blendMode(.softLight)
                .opacity(k.grainOpacity)
        }
        .frame(width: format.width, height: format.height)
        .compositingGroup()
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// A radial gradient on an ellipse: a circle's, squashed.
    private static func ellipse(_ gradient: Gradient, in context: GraphicsContext, size: CGSize, centre: CGPoint, radii: CGSize) {
        guard radii.width > 0, radii.height > 0 else { return }
        var c = context
        c.translateBy(x: centre.x, y: centre.y)
        c.scaleBy(x: 1, y: radii.height / radii.width)
        let squash = radii.width / radii.height
        let cover = CGRect(x: -centre.x - 1, y: (-centre.y - 1) * squash, width: size.width + 2, height: (size.height + 2) * squash)
        c.fill(Path(cover), with: .radialGradient(gradient, center: .zero, startRadius: 0, endRadius: radii.width))
    }
}

/// The cards' grain: a 128 pt tile of fine grey noise with a faint twill
/// (design/art/tools/grain.py writes it), tiled. Grey 128 is neutral under
/// soft light and overlay, so it only grains.
struct CardGrain: View {
    static let tile = "Cards/grain"

    var body: some View {
        Image(Self.tile)
            .resizable(resizingMode: .tile)
            .accessibilityHidden(true)
    }
}

// MARK: - The compass

/// The compass on a card, at its lift (`CardMetrics.lift.compass`): the
/// instrument casts its own key shadow from the studio light, and under it
/// the light's broad ambient pass (`PinLight.ambient`), as every other piece
/// on a card has. Painted or with its shaders (`CardLayout.compassShaders`).
struct CardCompass: View {
    var pose: Instrument.Pose
    var patina: Double
    var serial: Int?
    var usesShaders: Bool
    /// Its diameter.
    var size: Double

    var body: some View {
        let d = CGFloat(size)
        ZStack {
            if let ambient = PinLight.studio.ambient(height: CardLayout.height(lift: CardMetrics.lift.compass), frame: d) {
                Circle()
                    .fill(Color.black.opacity(ambient.opacity))
                    .frame(width: d * 0.96, height: d * 0.96)
                    .offset(ambient.offset)
                    .blur(radius: ambient.blur)
                    .accessibilityHidden(true)
            }
            CompassView(pose: pose, patina: patina, serial: serial, usesShaders: usesShaders, forPicture: true)
                .frame(width: d, height: d)
        }
        .frame(width: d, height: d)
        .accessibilityHidden(true)
    }
}

// MARK: - Linework

/// Every line on a card but the words' and the pictures', in one Canvas: the
/// title and imprint rules broken round their caps, the lubber mark, the rose
/// ring, the compass's parallel, the bearing and the record's divider. The
/// hairlines are a third of a point on a pixel's middle at 3x, so each is one
/// pixel.
struct CardLinework: View {
    let plan: CardPlan

    var body: some View {
        let k = CardMetrics(plan.format)
        Canvas { context, _ in
            let sea = Palette.seaGrey, brass = Palette.brass
            let hair = CGFloat(k.hairline)
            let axis = CGFloat(k.axis)
            // A vertical hairline's x, on a pixel's middle.
            let column = CGFloat(CardMetrics.onPixel(k.axis))
            func line(_ a: CGPoint, _ b: CGPoint, _ colour: Color, _ width: CGFloat) {
                var path = Path()
                path.move(to: a)
                path.addLine(to: b)
                context.stroke(path, with: .color(colour), lineWidth: width)
            }
            for rule in plan.rules {
                for piece in rule.pieces {
                    line(CGPoint(x: piece.from, y: rule.y), CGPoint(x: piece.to, y: rule.y), sea.opacity(0.45), hair)
                }
            }
            if let top = plan.lubberTop {
                var mark = Path()
                let t = CGFloat(top), w = CGFloat(k.lubberWidth), h = CGFloat(k.lubberHeight)
                mark.move(to: CGPoint(x: axis - w / 2, y: t))
                mark.addLine(to: CGPoint(x: axis + w / 2, y: t))
                mark.addLine(to: CGPoint(x: axis, y: t + h))
                mark.closeSubpath()
                context.fill(mark, with: .color(brass))
            }
            if let ring = plan.ring {
                let c = CGPoint(x: axis, y: CGFloat(ring.y)), r = CGFloat(ring.radius)
                context.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)),
                               with: .color(sea.opacity(0.5)), lineWidth: 2 * hair)
                if let inner = ring.inner {
                    let q = CGFloat(inner)
                    context.stroke(Path(ellipseIn: CGRect(x: c.x - q, y: c.y - q, width: 2 * q, height: 2 * q)),
                                   with: .color(sea.opacity(0.30)), lineWidth: hair)
                }
                for degree in stride(from: 0, to: 360, by: 5) {
                    guard ring.fiveDegreeTicks || degree % 10 == 0 else { continue }
                    let length = CGFloat(degree % 30 == 0 ? k.ringTicks.thirty : degree % 10 == 0 ? k.ringTicks.ten : k.ringTicks.five)
                    let a = Double(degree) * .pi / 180
                    let dx = CGFloat(sin(a)), dy = CGFloat(-cos(a))
                    line(CGPoint(x: c.x + dx * r, y: c.y + dy * r), CGPoint(x: c.x + dx * (r - length), y: c.y + dy * (r - length)),
                         sea.opacity(0.5), degree % 30 == 0 ? 2 * hair : hair)
                }
            }
            if let parallel = plan.parallel {
                let y = CGFloat(parallel.y), gap = CGFloat(parallel.gap)
                line(CGPoint(x: k.ruleLeft, y: y), CGPoint(x: axis - gap, y: y), sea.opacity(0.30), hair)
                line(CGPoint(x: axis + gap, y: y), CGPoint(x: k.ruleRight, y: y), sea.opacity(0.30), hair)
            }
            if let bearing = plan.bearing {
                let r = CGFloat(bearing.radius), fix = CGFloat(bearing.fix)
                context.stroke(Path(ellipseIn: CGRect(x: column - r, y: fix - r, width: 2 * r, height: 2 * r)),
                               with: .color(brass.opacity(0.95)), lineWidth: 0.5)
                line(CGPoint(x: column, y: bearing.from), CGPoint(x: column, y: bearing.to), brass.opacity(0.9), 0.5)
            }
            if let divider = plan.divider {
                line(CGPoint(x: column, y: divider.top), CGPoint(x: column, y: divider.bottom), sea.opacity(0.40), hair)
            }
        }
        .frame(width: plan.format.width, height: plan.format.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
