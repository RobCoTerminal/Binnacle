import BinnacleCore
import SwiftUI
import WidgetKit

// The Almanac widget's faces, shared by the widget extension and the app's
// preview page (`-demo -screen widgets`), so CI shoots exactly what the
// widget draws. Flat ink on the wool: the moon is the one drawn thing, at its
// true phase and tilt; the figures are Charter, the words Suffix Serif caps,
// and brass is the one accent. Nothing points anywhere (`AlmanacPage`).

enum AlmanacFamily: String, CaseIterable, Sendable {
    case inline, circular, rectangular, small, medium
}

/// The inks for a rendering mode. Full colour is the app's wool and brass.
/// On Clear and Tinted Home Screens (accented) the system tints everything
/// white, so hierarchy is carried by opacity. On the Lock Screen (vibrant)
/// Apple asks for opaque greys; Always On dims them further.
struct AlmanacInk {
    var label: Color
    var figure: Color
    var accent: Color
    var past: Color
    var lit: Color
    var unlit: Color
    var rim: Color
    var hairline: Color

    static func of(_ mode: WidgetRenderingMode, luminanceReduced: Bool) -> AlmanacInk {
        if mode == .vibrant {
            return AlmanacInk(label: Color(white: 0.62), figure: .white, accent: .white, past: Color(white: 0.42),
                              lit: luminanceReduced ? Color(white: 0.85) : .white,
                              unlit: luminanceReduced ? .clear : Color(white: 0.22),
                              rim: Color(white: luminanceReduced ? 0.45 : 0.5), hairline: Color(white: 0.4))
        }
        if mode == .accented {
            return AlmanacInk(label: .white.opacity(0.6), figure: .white, accent: .white, past: .white.opacity(0.4),
                              lit: .white, unlit: .white.opacity(0.2), rim: .white.opacity(0.45), hairline: .white.opacity(0.5))
        }
        return AlmanacInk(label: Palette.seaGrey, figure: Palette.ivory, accent: Palette.brass, past: Palette.seaGrey.opacity(0.65),
                          lit: Palette.ivory, unlit: Palette.navyLift, rim: Palette.seaGrey.opacity(0.4), hairline: Palette.brass.opacity(0.6))
    }
}

/// The page's words: caps for the faces, sentences for the inline line and VoiceOver.
enum AlmanacWords {
    static func time(_ date: Date) -> String { date.formatted(.dateTime.hour().minute()) }
    static func day(_ date: Date) -> String { date.formatted(.dateTime.weekday(.abbreviated).day()).uppercased() }
    static func percent(_ lit: Double) -> String { "\(Int((lit * 100).rounded()))%" }

    /// The lamp is lit at the end of civil twilight, as the app's binnacle
    /// lamp is: "Lamp lit" is the widget's word for dusk (Claude's default;
    /// "Dusk" is the plain one).
    static func name(_ kind: Almanac.Event.Kind) -> String { kind == .dusk ? "Lamp lit" : kind.name }

    /// A line's caps label, its figure, and a direction for rises and sets.
    static func parts(_ line: AlmanacPage.Line) -> (label: String, figure: String?, toward: String?) {
        switch line {
        case let .event(kind, date, toward): (name(kind).uppercased(), time(date), toward)
        case let .moonUp(toward): ("MOON UP", nil, toward)
        case .moonUpAllNight: ("MOON UP ALL NIGHT", nil, nil)
        case .noMoonTonight: ("NO MOON TONIGHT", nil, nil)
        case let .lit(lit, phase): (phase.name.uppercased(), percent(lit), nil)
        case .twilightAllNight: ("TWILIGHT ALL NIGHT", nil, nil)
        case .sunUpAllNight: ("SUN UP ALL NIGHT", nil, nil)
        case .noSunriseToday: ("NO SUNRISE TODAY", nil, nil)
        case let .phase(phase, date): (phase.name.uppercased(), day(date), nil)
        case .positionNotKnown: ("POSITION NOT KNOWN", nil, nil)
        }
    }

    /// One caps line: "MOONSET 01:14 · W", "MOON UP · SSW".
    static func capsLine(_ line: AlmanacPage.Line) -> String {
        let p = parts(line)
        return [p.label, p.figure].compactMap { $0 }.joined(separator: " ") + (p.toward.map { " · \($0)" } ?? "")
    }

    /// The same line without its least part, for a face too narrow for the
    /// whole of it: the compass point goes ("MOONSET 01:14"), and the share
    /// lit beside a phase ("WAXING GIBBOUS"), since the moon drawn beside it
    /// shows how much is lit. A phase keeps its day, which is the point of it.
    static func shortCapsLine(_ line: AlmanacPage.Line) -> String {
        let p = parts(line)
        if case .lit = line { return p.label }
        return [p.label, p.figure].compactMap { $0 }.joined(separator: " ")
    }

    /// "Lamp lit 16:25", "Moonset 01:14", "First quarter, 53%", "Full moon Thu 24".
    static func sentence(_ line: AlmanacPage.Line) -> String {
        switch line {
        case let .event(kind, date, _): "\(name(kind)) \(time(date))"
        case let .lit(lit, phase): "\(phase.name), \(percent(lit))"
        case let .phase(phase, date): "\(phase.name) \(date.formatted(.dateTime.weekday(.abbreviated).day()))"
        case let .moonUp(toward): "Moon up, \(toward)"
        case .moonUpAllNight: "Moon up all night"
        case .noMoonTonight: "No moon tonight"
        case .twilightAllNight: "Twilight all night"
        case .sunUpAllNight: "Sun up all night"
        case .noSunriseToday: "No sunrise today"
        case .positionNotKnown: "Position not known"
        }
    }

    /// What VoiceOver reads for the whole face.
    static func spoken(_ page: AlmanacPage) -> String {
        let moon = "Moon \(percent(page.moon.illumination)) lit, \(page.moon.phase.name.lowercased())."
        guard page.hasPosition else {
            return "\(moon) \(sentence(page.secondary))."
        }
        return "\(sentence(page.headline)). \(sentence(page.secondary)). \(moon)"
    }

    static func note(_ note: AlmanacPage.Note) -> String {
        switch note {
        case .positionNotKnown: "Position not known just now."
        case let .fixFrom(date): "From \(date.formatted(.dateTime.weekday(.wide)))'s fix."
        case .longestNight: "The longest night of the year."
        case .shortestNight: "The shortest night of the year."
        }
    }

    /// SF Symbols' moon phases are drawn as seen from the north; south of the
    /// equator a waxing moon is lit on its left, so the symbols swap.
    static func symbol(_ phase: Almanac.Phase, southern: Bool) -> String {
        let mirrored: Almanac.Phase = switch phase {
        case .waxingCrescent: .waningCrescent
        case .waningCrescent: .waxingCrescent
        case .waxingGibbous: .waningGibbous
        case .waningGibbous: .waxingGibbous
        case .firstQuarter: .lastQuarter
        case .lastQuarter: .firstQuarter
        default: phase
        }
        let seen = southern ? mirrored : phase
        return switch seen {
        case .new: "moonphase.new.moon"
        case .waxingCrescent: "moonphase.waxing.crescent"
        case .firstQuarter: "moonphase.first.quarter"
        case .waxingGibbous: "moonphase.waxing.gibbous"
        case .full: "moonphase.full.moon"
        case .waningGibbous: "moonphase.waning.gibbous"
        case .lastQuarter: "moonphase.last.quarter"
        case .waningCrescent: "moonphase.waning.crescent"
        }
    }
}

/// Caps in Suffix Serif Semibold, tracked like the plate's caps row, with
/// any figures in Charter Bold a point larger (`FigureRuns`, as `Readout`).
struct AlmanacCaps: View {
    var text: String
    var size: CGFloat
    var color: Color
    var minimumScale: CGFloat = 0.7
    @Environment(\.legibilityWeight) private var legibility

    var body: some View {
        let bolder = legibility == .bold
        FigureRuns.split(text).reduce(Text(verbatim: "")) { line, run in
            let piece = Text(verbatim: run.text)
                .font(run.isFigure ? WidgetType.figures(size + 1, bold: true, bolder: bolder) : WidgetType.words(size, .semibold, bolder: bolder))
            return Text("\(line)\(piece)")
        }
        .tracking(size * 0.14)
        .foregroundStyle(color)
        .lineLimit(1)
        .minimumScaleFactor(minimumScale)
    }
}

/// A face's last caps line, whole wherever it fits and never cut off with an
/// ellipsis: the whole line at its size, then smaller, down to about the
/// smallest the caps shrank to before, and only then the short line
/// (`AlmanacWords.shortCapsLine`). The Lock Screen's oblong face is the
/// narrow one: "WAXING GIBBOUS 59%" and "SUNRISE 02:30 · N" didn't fit it.
struct AlmanacCapsLine: View {
    var line: AlmanacPage.Line
    var size: CGFloat
    var color: Color

    var body: some View {
        let whole = AlmanacWords.capsLine(line)
        ViewThatFits(in: .horizontal) {
            AlmanacCaps(text: whole, size: size, color: color)
            AlmanacCaps(text: whole, size: size * 0.86, color: color)
            AlmanacCaps(text: whole, size: size * 0.74, color: color)
            AlmanacCaps(text: AlmanacWords.shortCapsLine(line), size: size * 0.74, color: color, minimumScale: 0.85)
        }
    }
}

/// The moon's next rise or set, marked as a tide table marks high and low
/// water: a small triangle, point up for a rise, down for a set.
struct TideMark: Shape {
    var up: Bool
    func path(in rect: CGRect) -> Path {
        var p = Path()
        if up {
            p.move(to: CGPoint(x: rect.midX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        } else {
            p.move(to: CGPoint(x: rect.minX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        }
        p.closeSubpath()
        return p
    }
}

struct AlmanacFace: View {
    var page: AlmanacPage
    var family: AlmanacFamily

    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.legibilityWeight) private var legibility

    private var ink: AlmanacInk { .of(mode, luminanceReduced: luminanceReduced) }
    private var bolder: Bool { legibility == .bold }

    var body: some View {
        face
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(AlmanacWords.spoken(page))
    }

    @ViewBuilder private var face: some View {
        switch family {
        case .inline: inline
        case .circular: circular
        case .rectangular: rectangular
        case .small: small
        case .medium: medium
        }
    }

    /// The moon, flat: the unlit disc, the lit part (in the accent group, so
    /// a Tinted Home Screen colours it) and a hairline rim.
    private func moon(_ side: CGFloat) -> some View {
        ZStack {
            Circle().fill(ink.unlit)
            MoonLitShape(illumination: page.moon.illumination, limb: page.limb)
                .fill(ink.lit)
                .widgetAccentable()
            Circle().strokeBorder(ink.rim, lineWidth: side > 60 ? 1 : 0.75)
        }
        .frame(width: side, height: side)
    }

    private func figure(_ text: String, _ size: CGFloat, bold: Bool = true) -> Text {
        Text(verbatim: text).font(WidgetType.figures(size, bold: bold, bolder: bolder))
    }

    // MARK: Lock Screen

    /// Above the clock, in the system's own type: the moon's phase symbol
    /// and the headline. "Lamp lit 16:25".
    private var inline: some View {
        let symbol = AlmanacWords.symbol(page.moon.phase, southern: page.isSouthern)
        let line = page.hasPosition ? page.headline : page.secondary
        let short = AlmanacWords.parts(line).figure ?? AlmanacWords.percent(page.moon.illumination)
        return ViewThatFits {
            Label { Text(verbatim: AlmanacWords.sentence(line)) } icon: { Image(systemName: symbol) }
            Label { Text(verbatim: short) } icon: { Image(systemName: symbol) }
        }
    }

    /// The moon, and its next rise or set beneath it; without a position,
    /// how much of it is lit.
    private var circular: some View {
        VStack(spacing: 3) {
            moon(38)
            if let event = page.nextMoonEvent {
                HStack(spacing: 3) {
                    TideMark(up: event.kind == .moonrise).fill(ink.label).frame(width: 6, height: 5)
                    figure(AlmanacWords.time(event.date), 13).foregroundStyle(ink.figure)
                }
            } else {
                figure(AlmanacWords.percent(page.moon.illumination), 13).foregroundStyle(ink.figure)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    /// The moon, the headline and what follows it.
    private var rectangular: some View {
        let head = AlmanacWords.parts(page.headline)
        return HStack(spacing: 9) {
            moon(46)
            VStack(alignment: .leading, spacing: 1) {
                AlmanacCaps(text: head.label, size: 11, color: ink.label)
                figure(head.figure ?? "", 24).foregroundStyle(ink.figure)
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .widgetAccentable()
                AlmanacCapsLine(line: page.secondary, size: 11, color: ink.label)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Home Screen

    /// The moon at the top, the headline large at the foot.
    private var small: some View {
        let head = AlmanacWords.parts(page.headline)
        return VStack(alignment: .leading, spacing: 0) {
            moon(52)
            Spacer(minLength: 6)
            AlmanacCaps(text: head.label, size: 12, color: ink.accent)
            figure(head.figure ?? "", 36).foregroundStyle(ink.figure)
                .lineLimit(1).minimumScaleFactor(0.6)
                .widgetAccentable()
            AlmanacCapsLine(line: page.secondary, size: 11, color: ink.label)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// An almanac page: the moon large, and tonight in four rows (sunset,
    /// lamp lit, the moon, sunrise), the past dimmed and the next in brass.
    private var medium: some View {
        HStack(spacing: 18) {
            moon(108)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    AlmanacCaps(text: page.moon.phase.name.uppercased(), size: 12, color: ink.label)
                    Spacer(minLength: 6)
                    figure(AlmanacWords.percent(page.moon.illumination), 13).foregroundStyle(ink.label)
                }
                Rectangle().fill(ink.hairline).frame(height: 0.5).padding(.top, 5).padding(.bottom, 3)
                ForEach(Array(page.rows.enumerated()), id: \.offset) { _, row in
                    rowView(row).frame(minHeight: 17, maxHeight: 25)
                }
                if let note = page.note {
                    Text(verbatim: AlmanacWords.note(note))
                        .font(WidgetType.words(12, .regular, italic: true, bolder: bolder))
                        .foregroundStyle(ink.label)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .padding(.top, 3)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func rowView(_ row: AlmanacPage.Row) -> some View {
        let p = AlmanacWords.parts(row.line)
        let labelInk = row.state == .past ? ink.past : row.state == .next ? ink.accent : ink.label
        let figureInk = row.state == .past ? ink.past : ink.figure
        let label = p.label + (p.toward.map { " · \($0)" } ?? "")
        return HStack(alignment: .firstTextBaseline) {
            AlmanacCaps(text: label, size: 12, color: labelInk)
            Spacer(minLength: 6)
            if let f = p.figure {
                if case .phase = row.line {
                    AlmanacCaps(text: f, size: 12, color: figureInk)
                } else {
                    figure(f, 17, bold: row.state == .next).foregroundStyle(figureInk)
                }
            }
        }
    }
}
