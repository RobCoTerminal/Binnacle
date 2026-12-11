import SwiftUI
import UIKit
import BinnacleCore

struct CompassScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(DefaultsKey.distanceStyle) private var distanceStyle: DistanceStyle = .nautical
    @State private var showLogbook = false
    @State private var showSettings = false
    @State private var boardOpen = false
    /// `-screen keepsake` and `-screen specimens`, in the demo.
    @State private var sharing: Keepsake?
    @State private var showSpecimens = false
    /// The open board reaches the status line (on the SE).
    @State private var statusCovered = false
    @ScaledMetric(relativeTo: .headline) private var arrivalMetric: CGFloat = 64

    /// Room for Log arrival: 52 pt with 6 above and below, up to 84 at the largest sizes.
    private var arrivalHeight: CGFloat { min(84, max(64, arrivalMetric)) }
    /// The shut board's lip, kept clear under the arrival area. It stays 44 pt
    /// at every text size: its words are caps labels, which stop growing at
    /// AX1, and they fit its 36 pt band there. Any more would come out of the
    /// dial, which is limited by height at the largest sizes.
    private let lipHeight: CGFloat = 44

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            header
            Spacer(minLength: 6)
            CompassDial(style: distanceStyle)
                .padding(.horizontal, 26)
                .anchorPreference(key: DialBoundsKey.self, value: .bounds) { $0 }

            statusLine
                .frame(height: 26)
                .padding(.top, 8)
                .accessibilityHidden(boardOpen && statusCovered)
            Spacer(minLength: 6)

            // Under the open board: they keep updating, but VoiceOver skips them.
            BearingPlate(
                search: model.search,
                access: model.access,
                target: model.target,
                index: model.targetIndex,
                count: model.bearings.count,
                style: distanceStyle,
                needle: model.needle,
                passage: model.passage,
                hasCompass: model.hasCompass,
                declination: model.isDemo ? nil : model.declination,
                sounding: model.surveyProgress,
                // Read only when it's shown, so walking doesn't redraw the screen for it.
                soundRadius: model.search == .empty ? AppModel.distanceText(model.surveyReadout.soundRadius, style: distanceStyle) : "",
                onPrevious: { model.cycleTarget(-1) },
                onNext: { model.cycleTarget(1) }
            )
            .padding(.horizontal, 18)
            .accessibilityHidden(boardOpen)

            arrivalArea
                .frame(height: arrivalHeight)
                .padding(.horizontal, 22)
                .accessibilityHidden(boardOpen)

            Color.clear.frame(height: lipHeight)
        }
        .overlayPreferenceValue(DialBoundsKey.self, alignment: .bottom) { dial in
            // The board never rises above the dial's foot + 8 pt. Reading the
            // anchor here writes no state.
            GeometryReader { proxy in
                let dialBottom = dial.map { proxy[$0].maxY } ?? 0
                SwitchBoard(
                    isOpen: $boardOpen,
                    coversStatusLine: $statusCovered,
                    cap: max(lipHeight, proxy.size.height - dialBottom - 8),
                    lipHeight: lipHeight
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
        }
        .overlay { passengerOrder }
        .sheet(isPresented: $showLogbook) {
            LogbookView().environment(model)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView().environment(model)
        }
        .sheet(item: $model.award) { award in
            AwardView(keepsakes: award.keepsakes, record: ServiceRecord(model: model))
        }
        .sheet(item: $sharing) { keepsake in
            KeepsakeSheet(keepsake: keepsake, record: ServiceRecord(model: model))
        }
        .sheet(isPresented: $showSpecimens) {
            SpecimenTray()
                .presentationBackground(Palette.navyDeep)
        }
        .onAppear {
            model.start()
            startInstrument()
            openRequestedScreen()
            if model.isDemo && LaunchOptions.exportCards { ShareCards.exportForCI(model: model) }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                model.start()
                instrument?.start()
            case .background:
                model.stop()
                instrument?.stop()
            default: break
            }
        }
        .onChange(of: reduceMotion) { _, calm in instrument?.calm = calm }
        .onChange(of: model.patina) { _, patina in instrument?.patina = patina }
        .onChange(of: model.boardRequest) { _, request in
            // The tour opens the board this way.
            guard let request else { return }
            boardOpen = request
            model.boardRequest = nil
        }
    }

    /// The passenger order: the room dims and a card of the board's cloth
    /// rises from the bottom edge on the board's spring.
    private var passengerOrder: some View {
        let spring = BoardThrow.spring(calm: reduceMotion)
        return ZStack(alignment: .bottom) {
            if model.passengerOrderPending {
                PassengerOrderShade()
                    .transition(.opacity)
                PassengerOrderCard()
                    .padding(.top, 12)
                    .transition(.move(edge: .bottom))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .animation(.interpolatingSpring(mass: 1, stiffness: spring.stiffness, damping: spring.damping), value: model.passengerOrderPending)
    }

    /// Points the shared driver at this model's pubs and starts it. Onboarding
    /// may already have it running, aimed at a fixed bearing.
    private func startInstrument() {
        guard let instrument else { return }
        instrument.attach(model: model)
        instrument.calm = reduceMotion
        instrument.patina = model.patina
        instrument.start()
    }

    /// The two floating buttons. Their glass goes on the buttons rather than
    /// inside the labels, so a press dims the label and not the glass.
    private var header: some View {
        ChromeGlassGroup {
            HStack {
                Button { showLogbook = true } label: {
                    HStack(spacing: 12) {
                        LitRankInsignia(tier: model.rankProgress.current.tier, size: 38)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(model.rankProgress.current.title)
                                .font(.system(.subheadline, design: .serif, weight: .semibold))
                                .foregroundStyle(Palette.ivory)
                            Text("Logbook")
                                .capsLabel(.caption2)
                                .foregroundStyle(Palette.seaGrey)
                        }
                    }
                    .padding(.leading, 5)
                    .padding(.trailing, 16)
                    .padding(.vertical, 4)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .chromeGlass(.capsule)
                .accessibilityLabel("Logbook. Rank: \(model.rankProgress.current.title)")

                Spacer()

                Button { showSettings = true } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 17))
                        .foregroundStyle(Palette.brass)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .chromeGlass(.circle)
                .accessibilityLabel("Settings")
            }
        }
        // The capsule's own leading inset keeps the insignia where it was.
        .padding(.leading, 15)
        .padding(.trailing, 20)
        .padding(.top, 6)
    }

    @ViewBuilder private var statusLine: some View {
        Group {
            if let notice = model.notice {
                Text(notice).foregroundStyle(Palette.brassLight)
            } else if model.compassNeedsSwinging {
                Text("Swing the compass: trace a figure of eight").foregroundStyle(Palette.brassLight)
            } else if let sounding = model.surveyProgress, model.target != nil {
                // A survey under way with a pub on the plate (by hand, on leaving the chart, after four hours).
                Text(SurveyText.sounding(done: sounding.started, of: sounding.of)).foregroundStyle(Palette.brassLight)
            } else if !model.hasCompass, model.target != nil || model.needle == .north {
                Text("No compass fitted. North is up.").foregroundStyle(Palette.seaGrey)
            } else if model.isOnCourse {
                Text("On course").foregroundStyle(Palette.brassLight)
            } else {
                Text(" ")
            }
        }
        .capsLabel(.caption2)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 24)
        .animation(.easeInOut(duration: 0.3), value: model.notice)
        .animation(.easeInOut(duration: 0.3), value: model.isOnCourse)
        // Its coming and going, not each count.
        .animation(.easeInOut(duration: 0.3), value: model.surveyProgress != nil)
    }

    @ViewBuilder private var arrivalArea: some View {
        ZStack {
            if let arrival = model.arrival {
                if model.arrivalAlreadyLogged {
                    Label("\(arrival.pub.name) is in tonight's log", systemImage: "checkmark.seal")
                        .font(.system(.subheadline, design: .serif))
                        .foregroundStyle(Palette.mist)
                        .transition(.opacity)
                } else {
                    Button { model.logArrival() } label: {
                        Label("Log arrival", systemImage: "book.closed")
                    }
                    .buttonStyle(BrassButtonStyle())
                    .disabled(model.isLogging)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .accessibilityHint("Enters \(arrival.pub.name) in your log.")
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: model.arrival?.pub.id)
    }

    private func openRequestedScreen() {
        switch LaunchOptions.screen {
        case "logbook": showLogbook = true
        case "settings": showSettings = true
        case "award": model.presentSampleAward()
        case "promotion": model.presentSamplePromotion()
        case "keepsake": sharing = model.earnedInOrder.last.map(Keepsake.pin)
        case "specimens": showSpecimens = model.isDemo
        case "switches": boardOpen = true
        case "passenger":
            // As on a first throw of the ship: the board up, the ship held, the order up.
            boardOpen = true
            model.raisePassengerOrderForDemo()
        case "terms": showSettings = true
        default: break
        }
    }
}

/// The dial's bounds, for the board's height cap.
private struct DialBoundsKey: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

/// The live compass with its spoken summary. It's the only part of the screen
/// that reads the heading, so a new heading redraws it and not the whole screen.
private struct CompassDial: View {
    var style: DistanceStyle

    @Environment(AppModel.self) private var model
    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?

    var body: some View {
        LiveCompass(
            isOnCourse: model.isOnCourse,
            patina: model.patina,
            serial: model.logbook.serialNumber,
            onDoubleTap: { model.retakeBearing() }
        )
        .accessibilityElement()
        .accessibilityLabel(summary)
        // North has nothing to retake: no hint, and the action does nothing.
        .accessibilityHint(model.needle == .pub ? "Double-tap to point at the nearest pub again." : "")
        .accessibilityAction(.default) { model.retakeBearing() }
    }

    private var summary: String {
        if model.needle == .north { return northSummary }
        guard let target = model.target else { return "Compass. No pub set." }
        // The route's distance when there's a route; a made-up one is never read out.
        let reading = DistanceText.reading(target.shownDistance, style: style)
        var text = "Pointing to \(target.pub.name), \(reading.value) \(reading.unit) away"
        if let figures = target.passage {
            text += ", " + PassageText.spokenTime(figures, passage: model.passage)
        }
        text += "."
        if let heading = model.heading {
            let off = Geo.signedDelta(from: heading, to: target.bearing)
            if abs(off) < 7 {
                text += " Straight ahead."
            } else {
                text += " \(Int(abs(off).rounded())) degrees to your \(off > 0 ? "right" : "left")."
            }
        }
        return text
    }

    /// "Compass. Heading 23 degrees true, north-north-east. The Ship's Lantern bears 30 degrees."
    private var northSummary: String {
        guard model.hasCompass, let lubber = instrument?.lubber else {
            return "Compass. " + PassageText.announceNoCompass
        }
        let target = model.target
        return PassageText.spokenNorth(
            heading: lubber.degrees,
            isTrue: lubber.isTrue,
            point: lubber.point,
            pub: target?.pub.name,
            bearing: target.map { Int(Geo.normalize($0.bearing.rounded())) }
        )
    }
}

/// The brass nameplate under the compass: the pub, how far, and whether it's
/// open; with the needle on north, the heading under the lubber line. It keeps
/// the same four rows in every mode and state (caps row, title, big figure,
/// small row), each as tall whatever it says, so the dial never resizes when
/// the needle or the passage is thrown, or when another pub's name comes up.
/// Each row keeps a fixed number of lines for the text size, laid out unseen
/// under its words; where the two modes' words differ in height, the taller
/// is laid out unseen under the other.
struct BearingPlate: View {
    let search: AppModel.SearchState
    let access: AppModel.LocationAccess
    let target: Bearing?
    let index: Int?
    let count: Int
    let style: DistanceStyle
    var needle: NeedleMode = .pub
    var passage: PassageMode = .foot
    var hasCompass = true
    /// The model's declination, for the variation in north mode; nil when unknown.
    var declination: Double?
    /// The survey's opening, counted in the short state before the first bearing.
    var sounding: SurveyProgress?
    /// How far round you the chart is sound, in the user's units: what
    /// "nothing open" is true of.
    var soundRadius = ""
    var onPrevious: () -> Void
    var onNext: () -> Void

    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize

    private var isNorth: Bool { needle == .north }
    /// The lines the caps row keeps: one, or two at accessibility sizes, where
    /// its words can wrap. (Caps stop growing at AX1.)
    private var capsLines: Int { typeSize.isAccessibilitySize ? 2 : 1 }
    /// The lines the title keeps: one, or two at accessibility sizes. A longer
    /// name shrinks to fit them.
    private var titleLines: Int { typeSize.isAccessibilitySize ? 2 : 1 }
    /// The lines the small row keeps: one, or two from xxLarge up, where
    /// "about 12 min · Open till 11:30 PM" no longer fits on one line of the
    /// smallest phone. Its words wrap within them.
    private var smallLines: Int { typeSize >= .xxLarge ? 2 : 1 }
    /// How far the small row's words may shrink to stay within its lines.
    /// Below the accessibility sizes they fit two lines without shrinking; at
    /// AX5 on the SE, "Open till 11:30 PM" needs 0.52 to fit the column.
    private var smallScale: CGFloat { typeSize.isAccessibilitySize ? 0.5 : 0.8 }

    /// A chevron's column, and the gap between it and the middle column.
    private static let chevronWidth: CGFloat = 34
    private static let chevronGap: CGFloat = 4

    /// Whether the chevrons are there to step between pubs. North has none
    /// to step through; hidden, their columns go to the short state.
    private var canStep: Bool { !isNorth && count > 1 && target != nil }

    var body: some View {
        VStack(spacing: 10) {
            capsRow
            HStack(spacing: Self.chevronGap) {
                chevron("chevron.left", label: "Previous pub", action: onPrevious)
                VStack(spacing: 8) {
                    titleRow
                    details
                }
                .frame(maxWidth: .infinity)
                chevron("chevron.right", label: "Next pub", action: onNext)
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 20)
        .padding(.bottom, 18)
        .background(LitPlate())
        .animation(.easeInOut(duration: 0.25), value: target?.pub.id)
        .animation(.easeInOut(duration: 0.25), value: needle)
    }

    // MARK: Caps row

    /// Both modes' caps are laid out, the other mode's unseen, over the row's
    /// lines, so the row is as tall either way.
    private var capsRow: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 4) {
                ForEach(0..<capsLines, id: \.self) { _ in Text(verbatim: "X") }
            }
            .hidden()
            // The widest the pub caps get, unseen, so the row wraps (or
            // doesn't) the same way in every state.
            caps("Bearing 88 of 88", "888° true").hidden()
            caps(pubTopLeft, pubTopRight)
                .plateLayer(shown: !isNorth)
            caps(PassageText.plateHeading, northTopRight)
                .plateLayer(shown: isNorth)
        }
        .fixedSize(horizontal: false, vertical: true)
        .capsLabel(.caption2)
        .engraved()
    }

    private func caps(_ left: String, _ right: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                Text(left)
                Spacer(minLength: 12)
                Text(right).monospacedDigit()
            }
            VStack(spacing: 4) {
                Text(left)
                Text(right).monospacedDigit()
            }
        }
    }

    private var pubTopLeft: String {
        if access == .denied { return "No position" }
        if let index, target != nil { return "Bearing \(index + 1) of \(count)" }
        return "Binnacle"
    }

    private var pubTopRight: String {
        guard let target else { return "" }
        return String(format: "%03.0f° true", Geo.normalize(target.bearing.rounded()))
    }

    private var northTopRight: String {
        hasCompass ? CompassPoint.variation(declination) ?? "" : ""
    }

    // MARK: Title

    /// The pub's name, or in north mode the point under the lubber line,
    /// which wraps and shrinks within the same lines, so the row doesn't
    /// change height as the card turns. It keeps `titleLines`
    /// lines whatever the name: a one-line name sits in the middle of two at
    /// accessibility sizes, and a longer one shrinks to fit them. Squeezed (at
    /// AX-XL the plate gets less than it would like), the unseen lines shrink
    /// and give way just as a name does, so the row is as tall for any name.
    private var titleRow: some View {
        ZStack {
            Text(verbatim: Array(repeating: "X", count: titleLines).joined(separator: "\n")).hidden()
            Text(title)
                .plateLayer(shown: !isNorth)
            if isNorth {
                northTitle
                    .minimumScaleFactor(0.5)
            }
        }
        .font(.system(.title2, design: .serif, weight: .semibold))
        .engraved()
        .multilineTextAlignment(.center)
        .lineLimit(titleLines)
        .minimumScaleFactor(0.6)
    }

    @ViewBuilder private var northTitle: some View {
        if hasCompass {
            LubberReadout(part: .point)
        } else {
            Text(PassageText.plateNoCompass)
        }
    }

    private var title: String {
        if access == .denied { return "Location is off" }
        if let target { return target.pub.name }
        switch search {
        case .waiting, .searching: return "Taking a bearing…"
        case .ready: return "Taking a bearing…"
        case .empty: return "No pubs in range"
        case .failed: return "Charts out of reach"
        }
    }

    // MARK: Details

    /// The big figure and the small row, over an unseen big figure and the
    /// small row's lines: the same height in every mode and state. A pub's
    /// figures and the heading start at the top of that room; the short
    /// states (a search under way or failed, location off) sit in its middle.
    /// The room is as wide as the middle column, so the short state isn't
    /// held to the unseen figure's width.
    private var details: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 4) {
                BigFigure(value: "000°", unit: "true")
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    PlateGlyph(icon: .welly)
                    Text(verbatim: Array(repeating: "X", count: smallLines).joined(separator: "\n"))
                }
                .font(.system(.footnote, design: .serif))
            }
            .hidden()
            if isNorth {
                northDetails
            } else if access != .denied, let target {
                pubDetails(target)
            }
        }
        .frame(maxWidth: .infinity)
        // The short states get the room the unseen rows keep, centred in it,
        // and the chevrons' columns too while they're hidden: the plate's
        // full inner width. The overlay never changes the room's size.
        .overlay {
            if !isNorth {
                shortState
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, canStep ? 0 : -(Self.chevronWidth + Self.chevronGap))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .engraved()
    }

    private func pubDetails(_ target: Bearing) -> some View {
        // The route's distance when there's a route, else the straight line:
        // a made-up distance is never shown as if it were measured.
        let reading = DistanceText.reading(target.shownDistance, style: style)
        let minutes = target.passage.map { PassageText.plateMinutes($0) }
            ?? "\(DistanceText.walkingMinutes(target.distance))" + PassageText.noBreak + "min"
        let status = status(of: target.pub)
        return VStack(spacing: 4) {
            BigFigure(value: reading.value, unit: reading.unit)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    PlateGlyph(icon: SwitchIcon(passage))
                    Text(minutes).fixedSize()
                    dot
                    Text(status).fixedSize()
                }
                // Too wide for one line: one text that wraps within the row's
                // lines (two from xxLarge up), shrinking only if it must.
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    PlateGlyph(icon: SwitchIcon(passage))
                    Text(minutes + " · " + status)
                        .smallRow(lines: smallLines, scale: smallScale)
                }
            }
            .font(.system(.footnote, design: .serif))
        }
    }

    /// Location off, or no pub yet: one short line in the middle of the room.
    /// It may take as many lines as the room holds: the small row's, and one
    /// more in the big figure's place (a big line is taller than a small one).
    @ViewBuilder private var shortState: some View {
        if access == .denied {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .font(.system(.subheadline, design: .serif, weight: .semibold))
            .underline()
        } else if target == nil {
            Text(subtitle)
                .font(.system(.footnote, design: .serif))
                .multilineTextAlignment(.center)
                .lineLimit(smallLines + 1)
                .minimumScaleFactor(smallScale)
        }
    }

    /// The heading in the big figure's place, and the chosen pub's bearing in
    /// the small row. With no compass fitted the big row stays empty, at its height.
    private var northDetails: some View {
        VStack(spacing: 4) {
            if hasCompass {
                LubberReadout(part: .degrees)
            } else {
                BigFigure(value: "000°", unit: "true").hidden()
            }
            Group {
                if !hasCompass {
                    Text(PassageText.plateNorthIsUp)
                } else if let target {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        PlateGlyph(icon: .pint)
                        Text(PassageText.plateBears(target.pub.name, bearing: Int(Geo.normalize(target.bearing.rounded()))))
                            .smallRow(lines: smallLines, scale: smallScale)
                    }
                } else {
                    Text(PassageText.plateNoPub)
                }
            }
            .font(.system(.footnote, design: .serif))
        }
    }

    private var subtitle: String {
        switch search {
        case .empty: return SurveyText.nothingOpen(within: soundRadius)
        case .failed(let message): return message
        default:
            // The same length as the line it replaces, so it wraps the same way.
            if let sounding { return SurveyText.plateSounding(done: sounding.started, of: sounding.of) }
            return "Finding the nearest pint."
        }
    }

    private var dot: some View {
        Circle().fill(Palette.brassDeep.opacity(0.6)).frame(width: 3, height: 3)
    }

    private func status(of pub: Pub) -> String {
        if pub.isOpen == true {
            // "Open till" holds together when the small row wraps.
            if let closes = pub.closesAt { return "Open" + PassageText.noBreak + "till " + closes.formatted(date: .omitted, time: .shortened) }
            return "Open now"
        }
        if let rating = pub.rating { return String(format: "%.1f rated", rating) }
        return "Hours unknown"
    }

    private func chevron(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        // North has no pubs to step through: hidden and disabled.
        let usable = canStep
        return Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .engraved()
                .frame(width: Self.chevronWidth, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(usable ? 1 : 0)
        .disabled(!usable)
        .accessibilityHidden(!usable)
        .accessibilityLabel(label)
    }
}

/// The plate's big figure: a distance, or a heading, with its caps unit. A
/// figure never breaks.
private struct BigFigure: View {
    let value: String
    let unit: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(value)
                .font(.system(.title3, design: .serif, weight: .semibold))
                .monospacedDigit()
            Text(unit).capsLabel(.caption2)
        }
        .fixedSize()
    }
}

/// The mark at the start of the small row: the passage's boots or ship
/// beside the minutes, or the pint beside where the pub bears. Engraved like
/// the words, 14 pt growing with the text to 22. VoiceOver reads the passage
/// from the compass instead.
private struct PlateGlyph: View {
    let icon: SwitchIcon
    @ScaledMetric(relativeTo: .footnote) private var size: CGFloat = 14

    var body: some View {
        SwitchGlyph(icon: icon, size: min(22, size))
            .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
            .accessibilityHidden(true)
    }
}

private extension View {
    /// One mode's words on the plate: unseen, unread and untouchable while
    /// the other mode is up, but still laid out, so the plate keeps its height.
    func plateLayer(shown: Bool) -> some View {
        opacity(shown ? 1 : 0)
            .accessibilityHidden(!shown)
            .allowsHitTesting(shown)
    }

    /// The plate's small row: centred, within `lines` lines, shrinking to
    /// `scale` before anything is cut off, and never squeezed shorter.
    func smallRow(lines: Int, scale: CGFloat) -> some View {
        multilineTextAlignment(.center)
            .lineLimit(lines)
            .minimumScaleFactor(scale)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The card under the lubber line, in north mode: the point's name or the
/// heading in whole degrees. A leaf of its own, so only it redraws as the card
/// turns, at most ten times a second.
private struct LubberReadout: View {
    enum Part { case point, degrees }
    let part: Part

    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?

    var body: some View {
        let reading = instrument?.lubber
        switch part {
        case .point:
            Text(reading?.point ?? "North")
        case .degrees:
            let degrees = ((reading?.degrees ?? 0) % 360 + 360) % 360
            BigFigure(value: String(format: "%03d°", degrees), unit: (reading?.isTrue ?? true) ? "true" : "magnetic")
        }
    }
}

#Preview("Compass screen") {
    ZStack {
        LitWool()
        CompassScreen()
    }
    .environment(AppModel(demo: true))
    .environment(InstrumentDriver())
    .preferredColorScheme(.dark)
}
