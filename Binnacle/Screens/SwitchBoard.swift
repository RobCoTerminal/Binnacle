import SwiftUI
import BinnacleCore

// MARK: - The board

/// The switchboard under the compass: a panel of the room's wool that pulls
/// up from the bottom of the screen with two switches on it, the needle (the
/// pint or north) and the passage (on foot or, as a passenger, by road). Shut,
/// its lip repeats what they're set to; open, an answer line says what the
/// compass is doing. The compass stays in sight above it, so you watch the
/// needle answer a switch. It never moves by itself: only a finger, VoiceOver
/// or the tour moves it.
struct SwitchBoard: View {
    @Binding var isOpen: Bool
    /// Set when the open board covers the status line (on the SE), so the
    /// screen can hide that line from VoiceOver.
    @Binding var coversStatusLine: Bool
    /// The most the board may show above the bottom safe area: it never rises
    /// above the dial's foot + 8 pt.
    var cap: CGFloat
    var lipHeight: CGFloat

    @Environment(AppModel.self) private var model
    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 0 shut, 1 open; a little over 1 while it's dragged past open. This is
    /// where the board is going; `shown` says where it is on screen.
    @State private var openness: Double = 0
    @State private var shown = BoardPosition()
    @State private var dragStart: Double?
    @State private var bandHeight: CGFloat = 44
    @State private var rowsHeight: CGFloat = 0
    @State private var standingHeight: CGFloat = 0
    @State private var landing: Task<Void, Never>?
    @State private var focusTask: Task<Void, Never>?
    @State private var announcedArrival: String?
    @AccessibilityFocusState private var needleFocused: Bool
    @AccessibilityFocusState private var passageFocused: Bool
    @AccessibilityFocusState private var lipFocused: Bool
    /// Set while a finger is on the board, and reset by SwiftUI even when the
    /// drag is cancelled, which `onEnded` never hears about.
    @GestureState private var boardDragging = false

    /// Room for the switches between the grabber band and the standing line,
    /// inside the cap. The standing line never scrolls away.
    private var rowsRoom: CGFloat { max(0, cap - bandHeight - standingHeight) }
    private var rowsScroll: Bool { rowsHeight > rowsRoom + 0.5 }
    private var openHeight: CGFloat { bandHeight + min(rowsHeight, rowsRoom) + standingHeight }
    private var travel: CGFloat { max(1, openHeight - lipHeight) }

    var body: some View {
        let light = instrument?.room ?? .studio
        BoardOpening(openness: openness, lipHeight: lipHeight, travel: travel, shown: shown) { openness in
            VStack(spacing: 0) {
                band(openness: openness)
                switches
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .background(alignment: .top) { cloth(light) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("compass.board")
        .accessibilityAction(.escape) {
            if isOpen { settle(open: false, velocity: 0) }
        }
        .onAppear {
            if isOpen { openness = 1 }
        }
        .onChange(of: isOpen) { _, open in
            // The tour, or a screen asked for at launch.
            guard dragStart == nil, open != (openness >= 0.5) else { return }
            settle(open: open, velocity: 0)
        }
        .onChange(of: boardDragging) { _, dragging in
            // A cancelled drag never reaches onEnded; a finished one has already settled.
            if !dragging { endBoardDrag(velocity: 0) }
        }
        .onChange(of: openHeight > cap - 26, initial: true) { _, covers in
            coversStatusLine = covers
        }
        .onChange(of: model.passengerOrderPending) { _, pending in
            // The order card has gone, whatever the answer: VoiceOver comes
            // back to the switch that raised it.
            if !pending, isOpen { passageFocused = true }
        }
        .onChange(of: model.arrival?.pub.id) { _, id in
            // Once per arrival, while the board covers the Log arrival button.
            guard let id else {
                announcedArrival = nil
                return
            }
            guard isOpen, announcedArrival != id, let arrival = model.arrival else { return }
            announcedArrival = id
            Announcer.say(PassageText.announceArrival(arrival.pub.name))
        }
    }

    // MARK: The lip and the grabber band

    /// The top of the board: the lip when shut, the grabber band when open.
    /// One button either way. Pull it, or tap it. Between openness 0.3 and
    /// 0.7 the lip's words fade out and then the answer line fades in, one
    /// after the other, so the two never print over each other in the band.
    private func band(openness: Double) -> some View {
        ZStack(alignment: .top) {
            Grabber()
                .padding(.top, 6)
            // Both are always laid out, the answer line setting the open
            // band's height; the UI tests know them by their identifiers.
            LipRepeater()
                .frame(height: lipHeight - 8)
                .padding(.top, 8)
                .padding(.horizontal, 20)
                .opacity(1 - smoothstep(0.3, 0.5, openness))
                .accessibilityIdentifier("board.lipWords")
            AnswerLine()
                .padding(.top, 16)
                .padding(.bottom, 7)
                .padding(.horizontal, 20)
                .opacity(smoothstep(0.5, 0.7, openness))
                .accessibilityIdentifier("board.answer")
        }
        .frame(maxWidth: .infinity, minHeight: lipHeight, alignment: .top)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { bandHeight = $0 }
        .contentShape(Rectangle())
        .onTapGesture { settle(open: !isOpen, velocity: 0) }
        .gesture(boardDrag)
        .accessibilityElement(children: .ignore)
        .modifier(BandAccessibility(isOpen: isOpen))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { settle(open: !isOpen, velocity: 0) }
        .accessibilityFocused($lipFocused)
    }

    // MARK: The switches

    private var switches: some View {
        VStack(spacing: 0) {
            // One scroll view at every size, scrolling only when the switches
            // outgrow the cap (the largest text sizes). Its being there always
            // keeps the switches the same views, so a throw under way isn't cut
            // off if the room changes.
            ScrollView { rows }
                .frame(height: min(rowsHeight, rowsRoom))
                .scrollDisabled(!rowsScroll)
                .scrollIndicatorsFlash(trigger: isOpen)
                .overlay(alignment: .bottom) {
                    // The switches run on under here: the hairline marks the cut.
                    Rectangle()
                        .fill(Palette.brass.opacity(0.25))
                        .frame(height: 0.7)
                        .opacity(rowsScroll ? 1 : 0)
                        .accessibilityHidden(true)
                }
            // While the ship is on, the open board always shows who drives, so
            // the standing line stays put under the switches.
            StandingLine()
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { standingHeight = $0 }
        }
        .accessibilityHidden(!isOpen)
        .allowsHitTesting(isOpen)
    }

    private var rows: some View {
        let haptics = model.haptics
        let needleSide: ThrowSwitch.Side = model.needle == .north ? .right : .left
        let passageSide: ThrowSwitch.Side = model.passage == .road ? .right : .left
        let held = model.passengerOrderPending
        return VStack(spacing: 0) {
            ThrowSwitchView(
                caption: PassageText.needleCaption,
                left: .init(icon: .pint, word: PassageText.station(NeedleMode.pub)),
                right: .init(icon: .north, word: PassageText.station(NeedleMode.north)),
                litSide: needleSide,
                shoeSide: needleSide,
                value: PassageText.switchValue(model.needle),
                hint: PassageText.switchHint(model.needle),
                inputLabels: ["Needle", "Compass needle"],
                snapsWhenThrownFromOutside: false,
                haptics: haptics,
                onSnap: throwNeedle
            )
            .accessibilityFocused($needleFocused)
            .padding(.top, 8)

            ThrowSwitchView(
                caption: PassageText.passageCaption,
                left: .init(icon: .welly, word: PassageText.station(PassageMode.foot)),
                right: .init(icon: .ship, word: PassageText.station(PassageMode.road)),
                litSide: passageSide,
                shoeSide: held ? .right : passageSide,
                value: PassageText.switchValue(model.passage),
                hint: PassageText.switchHint(model.passage),
                inputLabels: ["Passage"],
                // The order declined snaps back with the haptic; the nightly
                // reset, with the board shut, moves it without a sound.
                snapsWhenThrownFromOutside: isOpen,
                haptics: haptics,
                onSnap: snapPassage,
                onSettle: settlePassage
            )
            .accessibilityFocused($passageFocused)
            .padding(.top, 12)
        }
        .padding(.horizontal, 20)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { rowsHeight = $0 }
    }

    /// The needle changes at the snap, finger still down, so the pointer
    /// starts to swing at once.
    private func throwNeedle(_ side: ThrowSwitch.Side) {
        let mode: NeedleMode = side == .right ? .north : .pub
        // A pick that waited for the pint announces itself when it resolves.
        let pickWaited = model.pickPending
        model.setNeedle(mode)
        switch mode {
        case .north:
            if model.hasCompass, let lubber = instrument?.lubber {
                Announcer.say(PassageText.announceNorth(heading: lubber.degrees, isTrue: lubber.isTrue, point: lubber.point))
            } else {
                Announcer.say(PassageText.announceNoCompass)
            }
        case .pub:
            guard !pickWaited, !model.pickPending, let target = model.target, let figures = target.passage else { return }
            Announcer.say(PassageText.announcePub(target.pub.name, figures: figures, passage: model.passage))
        }
    }

    /// On foot takes effect at the snap, and so does the ship once its order
    /// has been accepted. The first time, the ship is held at the snap and the
    /// order rises when the finger lifts (`settlePassage`), never mid-drag.
    private func snapPassage(_ side: ThrowSwitch.Side) {
        if side == .left {
            model.requestPassage(.foot)
        } else if !model.needsPassengerOrder {
            model.requestPassage(.road)
        }
    }

    private func settlePassage(_ side: ThrowSwitch.Side) {
        if side == .right, model.passage == .foot, !model.passengerOrderPending {
            model.requestPassage(.road)
        }
    }

    // MARK: Motion

    private var boardDrag: some Gesture {
        DragGesture(minimumDistance: 4)
            .updating($boardDragging) { _, dragging, _ in dragging = true }
            .onChanged { value in
                if dragStart == nil {
                    // From where the board is on screen, which may be mid-spring,
                    // so it doesn't jump to where it was going.
                    dragStart = min(1, max(0, shown.openness))
                    landing?.cancel()
                }
                let span = Double(travel)
                let raw = (dragStart ?? 0) - Double(value.translation.height) / span
                // It tracks the finger 1:1, never goes below shut, and gives like a strap past open.
                openness = raw > 1 ? 1 + BoardThrow.band(excess: (raw - 1) * span) / span : max(0, raw)
            }
            .onEnded { value in
                endBoardDrag(velocity: -Double(value.velocity.height))
            }
    }

    /// The finger lifted, or the drag was cancelled (velocity 0): the board
    /// runs to where it would rest.
    private func endBoardDrag(velocity: Double) {
        guard dragStart != nil else { return }
        dragStart = nil
        let open = BoardThrow.restsOpen(openness: min(1, openness), velocity: velocity, travel: Double(travel))
        settle(open: open, velocity: velocity)
    }

    /// Runs the board to a stop on its spring from `velocity` (points a
    /// second, positive opening), and lands the soft haptic when the spring
    /// says it gets there, as hard as it's going then.
    private func settle(open: Bool, velocity: Double) {
        let target = open ? 1.0 : 0.0
        // The spring runs from where the board is on screen; so does the haptic's timing.
        let remaining = (target - shown.openness) * Double(travel)
        let spring = BoardThrow.spring(calm: reduceMotion)
        let initial = abs(remaining) > 0.5 ? velocity / remaining : 0
        withAnimation(.interpolatingSpring(mass: 1, stiffness: spring.stiffness, damping: spring.damping, initialVelocity: initial)) {
            openness = target
        }
        if isOpen != open { isOpen = open }
        landing?.cancel()
        focusTask?.cancel()
        // Shutting hides the switches: VoiceOver comes back to the lip, which stays in sight.
        if !open { lipFocused = true }
        guard abs(remaining) > 0.5 else { return }
        let arrival = BoardThrow.settle(distance: remaining, velocity: velocity, calm: reduceMotion)
        let strength = BoardThrow.landing(speed: arrival.speed)
        let haptics = model.haptics
        landing = Task {
            try? await Task.sleep(for: .seconds(arrival.time))
            guard !Task.isCancelled else { return }
            haptics.boardLanding(strength)
        }
        if open {
            // VoiceOver goes on to the first switch once the board is up.
            focusTask = Task {
                try? await Task.sleep(for: .seconds(arrival.time))
                guard !Task.isCancelled else { return }
                needleFocused = true
            }
        }
    }

    // MARK: Cloth and light

    /// Wool lifted 6 % and 0.02 r off the room, lit by the room's light like
    /// the nameplate: its shadow is a soft band above the top edge, and a brass
    /// hairline runs along that edge. It runs on under the home indicator.
    private func cloth(_ light: SurfaceLight) -> some View {
        let shadow = light.shadow(height: Relief.board).screen(Relief.scale)
        return ZStack(alignment: .top) {
            Rectangle()
                .fill(Palette.navy)
                .shadow(
                    color: .black.opacity(0.66 * (0.35 + 0.65 * light.shadowStrength)),
                    radius: CGFloat(10 + 12 * light.softness),
                    x: shadow.width,
                    y: shadow.height
                )
            WoolBackground(fillsScreen: false, room: light, lift: 1.06)
            BrassHairline(light: light)
        }
        .ignoresSafeArea(edges: .bottom)
    }
}

/// The lip's VoiceOver label and value, in a modifier of its own: in north
/// mode the value follows the heading, and only this redraws for it.
private struct BandAccessibility: ViewModifier {
    var isOpen: Bool

    @Environment(AppModel.self) private var model
    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?

    func body(content: Content) -> some View {
        // The lubber is read only in north mode, so the pub's answer isn't redrawn with the card.
        let lubber = isOpen && model.needle == .north ? instrument?.lubber : nil
        content
            .accessibilityLabel(isOpen ? "Close switches" : "Switches")
            .accessibilityValue(isOpen ? BoardText.answer(model, lubber: lubber) : PassageText.lipValue(needle: model.needle, passage: model.passage))
            .accessibilityHint(isOpen ? "" : "Opens the switches below the compass.")
    }
}

/// Where the board is on screen, frame by frame, as `BoardOpening` draws it.
/// A finger that catches the board mid-spring takes it from here. Not
/// observed: nothing redraws when it changes.
@MainActor
final class BoardPosition {
    var openness: Double = 0
}

/// The board's visible height and the lip's cross-fade, both read from its
/// openness, which SwiftUI steps frame by frame under the board's spring. So
/// the lip's words give way to the answer line over openness 0.3 to 0.7: a
/// readout of where the board is, not a timed fade. Its travel is stepped
/// too, so a cap that moves with the dial's foot (the compass screen's
/// arrival room, let go as the board shuts) moves the board's top with it
/// rather than in one frame.
private struct BoardOpening<Content: View>: View, Animatable {
    var openness: Double
    var lipHeight: CGFloat
    var travel: CGFloat
    let shown: BoardPosition
    @ViewBuilder var content: (Double) -> Content

    nonisolated var animatableData: AnimatablePair<Double, CGFloat> {
        get { AnimatablePair(openness, travel) }
        set {
            openness = newValue.first
            travel = newValue.second
        }
    }

    var body: some View {
        let visible = lipHeight + CGFloat(max(0, openness)) * travel
        shown.openness = openness
        return content(openness)
            .frame(height: visible, alignment: .top)
            .clipped()
    }
}

/// The grabber: a short groove cut into the cloth, with a hairline of brass
/// light on its far wall.
private struct Grabber: View {
    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let lip = Engraved.lip(instrument?.room ?? .studio)
        let shape = RoundedRectangle(cornerRadius: 2.5, style: .continuous)
        shape
            .fill(Color(hex: 0x0A111D))
            .overlay(
                shape
                    .stroke(Palette.brassLight.opacity(contrast == .increased ? 0.6 : 0.25), lineWidth: 0.5)
                    .offset(x: -lip.width, y: -lip.height)
                    .clipShape(shape)
            )
            .frame(width: 36, height: 5)
            .accessibilityHidden(true)
    }
}

/// The lip's words: what the needle and the passage are set to.
private struct LipRepeater: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        // Mist under Increase Contrast, as the open board's quiet words.
        let words = contrast == .increased ? Palette.mist : Palette.seaGrey
        HStack(spacing: 6) {
            SwitchGlyph(icon: SwitchIcon(model.needle), size: 16)
                .foregroundStyle(Palette.brassLight)
            Text(PassageText.station(model.needle))
                .capsLabel(.caption2)
                .foregroundStyle(words)
                .lineLimit(1)
            Spacer(minLength: 12)
            Text(PassageText.station(model.passage))
                .capsLabel(.caption2)
                .foregroundStyle(words)
                .lineLimit(1)
            SwitchGlyph(icon: SwitchIcon(model.passage), size: 16)
                .foregroundStyle(Palette.brassLight)
        }
        .accessibilityHidden(true)
    }
}

/// What the compass is set to now, in one line under the grabber. It changes
/// only when a setting has taken effect.
private struct AnswerLine: View {
    @Environment(AppModel.self) private var model
    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // The lubber is read only in north mode, so the pub's answer isn't redrawn with the card.
        let lubber = model.needle == .north ? instrument?.lubber : nil
        Readout(BoardText.answer(model, lubber: lubber), style: .callout)
            .typeface(.boardReadout)
            .foregroundStyle(Palette.ivory)
            .multilineTextAlignment(.center)
            .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }
}

/// The line under the switches. While the ship is on, it always says who's
/// driving: someone who isn't drinking.
private struct StandingLine: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let passenger = model.passage == .road
        let strong = contrast == .increased
        ZStack {
            // Every line it can say, unseen: it keeps room for the longest, so
            // the open board doesn't jump when the passage is thrown.
            ForEach(PassageText.standingLines, id: \.self) { line in
                Text(line).hidden()
            }
            Text(BoardText.standing(model))
                .foregroundStyle(passenger || strong ? Palette.ivory : Palette.seaGrey)
        }
        .typeface(.standingLine(italic: !strong))
        .italic(!strong)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
    }
}

/// The board's words, from the model, kept in one place so the lip's
/// VoiceOver value and the answer line agree. Every string comes from
/// `PassageText`, or `SurveyText` while the survey's opening is counted.
@MainActor
enum BoardText {
    static func answer(_ model: AppModel, lubber: LubberReading?) -> String {
        if let arrival = model.arrival { return PassageText.answerAlongside(arrival.pub.name) }
        if model.needle == .north {
            guard model.hasCompass, let lubber else { return PassageText.plateNoCompass + ". " + PassageText.plateNorthIsUp }
            return PassageText.answerNorth(heading: lubber.degrees, isTrue: lubber.isTrue, point: lubber.point)
        }
        if model.access == .denied { return PassageText.answerLocationOff }
        if model.target == nil, let sounding = model.surveyProgress {
            return SurveyText.sounding(done: sounding.started, of: sounding.of)
        }
        if model.pickPending { return PassageText.answerWaiting(model.passage) }
        if let target = model.target, let figures = target.passage {
            return PassageText.answer(pub: target.pub.name, figures: figures, passage: model.passage)
        }
        switch model.search {
        case .empty: return PassageText.answerNoPubs
        case .failed(let message): return message
        default: return PassageText.answerWaiting(nil)
        }
    }

    static func standing(_ model: AppModel) -> String {
        if model.passage == .road { return PassageText.passengerLine }
        return model.timesAreEstimates ? PassageText.footEstimatesLine : PassageText.footRoutesLine
    }
}

// MARK: - A switch

/// One two-way switch: a station at each end of an engraved slot, and a brass
/// shoe thrown between them over an over-centre detent (`ThrowSwitch`). Its
/// position, not only its colour, says which station is chosen. One
/// VoiceOver element: double-tap or swipe to throw it, no dragging needed.
struct ThrowSwitchView: View {
    struct Station {
        let icon: SwitchIcon
        let word: String
    }

    let caption: String
    let left: Station
    let right: Station
    /// The side in force: its station is lit.
    let litSide: ThrowSwitch.Side
    /// The side the shoe rests on: the lit side, or the ship held for the passenger order.
    let shoeSide: ThrowSwitch.Side
    let value: String
    let hint: String
    let inputLabels: [String]
    /// Whether a throw that comes from outside (the order declined) snaps with
    /// the haptic as it passes centre. The tour's needle plays its own.
    let snapsWhenThrownFromOutside: Bool
    let haptics: Haptics
    /// At the snap: the new side.
    var onSnap: (ThrowSwitch.Side) -> Void
    /// When the finger lifts, or a tap's throw ends, on the far side.
    var onSettle: (ThrowSwitch.Side) -> Void = { _ in }

    /// 0 at the left stop, 1 at the right.
    @State private var position: Double
    @State private var drag: ThrowSwitch.Drag?
    /// Reset by SwiftUI even when the drag is cancelled, which `onEnded` never hears about.
    @GestureState private var dragging = false
    @State private var throwTask: Task<Void, Never>?
    @State private var slotWidth: CGFloat = 0
    @ScaledMetric(relativeTo: .caption) private var iconMetric: CGFloat = 20
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast

    init(
        caption: String, left: Station, right: Station,
        litSide: ThrowSwitch.Side, shoeSide: ThrowSwitch.Side,
        value: String, hint: String, inputLabels: [String],
        snapsWhenThrownFromOutside: Bool, haptics: Haptics,
        onSnap: @escaping (ThrowSwitch.Side) -> Void,
        onSettle: @escaping (ThrowSwitch.Side) -> Void = { _ in }
    ) {
        self.caption = caption
        self.left = left
        self.right = right
        self.litSide = litSide
        self.shoeSide = shoeSide
        self.value = value
        self.hint = hint
        self.inputLabels = inputLabels
        self.snapsWhenThrownFromOutside = snapsWhenThrownFromOutside
        self.haptics = haptics
        self.onSnap = onSnap
        self.onSettle = onSettle
        _position = State(initialValue: shoeSide == .right ? 1 : 0)
    }

    /// How far the shoe runs: the slot less its 2 pt margins and the shoe.
    private var shoeTravel: CGFloat { max(0, slotWidth - 4 - BrassShoe.size.width) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionTitle(caption)
            VStack(spacing: 4) {
                stations
                slot
            }
            .frame(minHeight: 56)
            .contentShape(Rectangle())
            .gesture(throwDrag)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(caption)
        .accessibilityValue(value)
        .accessibilityHint(hint)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { tap(nil) }
        .accessibilityAdjustableAction { direction in
            let wanted: ThrowSwitch.Side = direction == .increment ? .right : .left
            if wanted != shoeSide { tap(nil) }
        }
        .accessibilityInputLabels(inputLabels)
        .onChange(of: shoeSide) { _, side in
            // A throw from outside: the tour, or the passenger order declined.
            guard drag == nil, throwTask == nil else { return }
            let stop: Double = side == .right ? 1 : 0
            guard position != stop else { return }
            let snap = snapsWhenThrownFromOutside ? haptics : nil
            run(to: side, atSnap: { snap?.snap() })
        }
        .onChange(of: dragging) { _, dragging in
            // A cancelled drag never reaches onEnded; a finished one has already ended.
            if !dragging { endDrag() }
        }
    }

    // MARK: Stations

    private var stations: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                station(left, side: .left, stacked: false)
                station(right, side: .right, stacked: false)
            }
            // When the two don't fit side by side, each stacks at its own end.
            HStack(alignment: .top, spacing: 12) {
                station(left, side: .left, stacked: true)
                station(right, side: .right, stacked: true)
            }
            // When even that doesn't fit (longer words, as the harbour's Seen
            // by, at the largest sizes), each on a line of its own, still at
            // its own end, its word free to wrap. The board's own words never
            // come to this.
            VStack(spacing: 4) {
                station(left, side: .left, stacked: false, ownLine: true)
                station(right, side: .right, stacked: false, ownLine: true)
            }
        }
    }

    private func station(_ s: Station, side: ThrowSwitch.Side, stacked: Bool, ownLine: Bool = false) -> some View {
        let lit = side == litSide
        let quiet = contrast == .increased ? Palette.mist : Palette.seaGrey
        let icon = SwitchGlyph(icon: s.icon, size: min(32, iconMetric))
            .foregroundStyle(lit ? Palette.brassLight : quiet)
        let word = Text(s.word)
            .capsLabel(.caption)
            .accessibilityIdentifier(CapsLabel.identifier)
            .foregroundStyle(lit ? Palette.ivory : quiet)
            .multilineTextAlignment(side == .left ? .leading : .trailing)
            // Whole on a shared row; on its own line it may wrap rather than spill.
            .fixedSize(horizontal: !ownLine, vertical: true)
            .overlay(alignment: .bottom) {
                if lit, contrast == .increased {
                    Rectangle().fill(Palette.brass).frame(height: 1.5).offset(y: 3)
                }
            }
        let alignment: Alignment = side == .left ? .leading : .trailing
        return Group {
            if stacked {
                VStack(alignment: side == .left ? .leading : .trailing, spacing: 4) {
                    icon
                    word
                }
            } else {
                HStack(spacing: 8) {
                    if side == .left {
                        icon
                        word
                    } else {
                        word
                        icon
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 22, alignment: alignment)
        .contentShape(Rectangle())
        .onTapGesture { tap(side) }
    }

    // MARK: Slot and shoe

    private var slot: some View {
        EngravedSlot()
            .overlay(alignment: .leading) {
                BrassShoe()
                    .offset(x: 2 + CGFloat(position) * shoeTravel)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { slotWidth = $0 }
            .contentShape(Rectangle())
            .onTapGesture { tap(nil) }
    }

    // MARK: Throwing it

    /// A tap on the other station, or on the slot, throws it. A tap on the
    /// station that's already chosen does nothing.
    private func tap(_ station: ThrowSwitch.Side?) {
        guard drag == nil, throwTask == nil else { return }
        if let station, station == shoeSide { return }
        let target = shoeSide.other
        haptics.prepareSnap()
        run(to: target, atSnap: {
            haptics.snap()
            onSnap(target)
        }, done: {
            onSettle(target)
        })
    }

    /// A throw as steps of `withAnimation`, each followed by a sleep for its
    /// length: the detent loads, gives way (the snap), the shoe hits the stop
    /// and rebounds a little; no rebound under Reduce Motion.
    private func run(to target: ThrowSwitch.Side, atSnap: @escaping () -> Void, done: @escaping () -> Void = {}) {
        throwTask?.cancel()
        let from = position
        let to: Double = target == .right ? 1 : 0
        let steps = ThrowSwitch.tapSteps(calm: reduceMotion)
        throwTask = Task {
            for (index, step) in steps.enumerated() {
                withAnimation(Self.curve(step)) {
                    position = from + (to - from) * step.position
                }
                try? await Task.sleep(for: .seconds(step.duration))
                if Task.isCancelled { return }
                if index == 0 { atSnap() }
            }
            throwTask = nil
            done()
        }
    }

    private static func curve(_ step: ThrowSwitch.Step) -> Animation {
        switch step.curve {
        case .linear: .linear(duration: step.duration)
        case .easeIn: .easeIn(duration: step.duration)
        case .easeOut: .easeOut(duration: step.duration)
        case .easeInOut: .easeInOut(duration: step.duration)
        }
    }

    /// The finger drags the shoe against the detent; past half the travel it
    /// snaps over, with the haptic and the change at that moment.
    private var throwDrag: some Gesture {
        DragGesture(minimumDistance: 4)
            .updating($dragging) { _, dragging, _ in dragging = true }
            .onChanged { value in
                if drag == nil {
                    throwTask?.cancel()
                    throwTask = nil
                    drag = ThrowSwitch.Drag(from: shoeSide)
                    haptics.prepareSnap()
                }
                guard var current = drag else { return }
                let finger = Double(value.translation.width) / Double(max(shoeTravel, 1))
                let move = current.move(fingerTravel: finger)
                drag = current
                if move.snapped {
                    withAnimation(.easeIn(duration: 0.08)) { position = move.position }
                    haptics.snap()
                    onSnap(current.side)
                } else if !current.isOver {
                    position = move.position
                }
            }
            .onEnded { _ in endDrag() }
    }

    /// The finger lifted, or the drag was cancelled.
    private func endDrag() {
        guard let finished = drag else { return }
        drag = nil
        if finished.side == finished.start {
            // It never gave way: the detent springs it home, without a haptic.
            let home: Double = finished.start == .right ? 1 : 0
            withAnimation(.interpolatingSpring(stiffness: 900, damping: 60)) { position = home }
        } else {
            onSettle(finished.side)
        }
    }
}

// MARK: - The passenger order

/// The dimmed room behind the passenger order. A tap outside the card stays on foot.
struct PassengerOrderShade: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        Palette.navyDeep
            .opacity(reduceTransparency ? 0.85 : 0.62)
            .ignoresSafeArea()
            .onTapGesture { model.answerPassengerOrder(accepted: false) }
            .accessibilityHidden(true)
    }
}

/// The first time the ship is thrown: a card of the board's cloth, in the
/// app's own voice. It asks nothing about who drives or what anyone drank.
/// It's an affirmation, not a form.
struct PassengerOrderCard: View {
    @Environment(AppModel.self) private var model
    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?
    @State private var showTerms = false
    @AccessibilityFocusState private var headlineFocused: Bool

    /// The least of the message kept in sight while the consent note is pinned
    /// above the buttons: the ship, the caption and the start of the headline.
    private static let messageFloor: CGFloat = 120

    var body: some View {
        let light = instrument?.room ?? .studio
        // The first layout that fits, top to bottom.
        ViewThatFits(in: .vertical) {
            // Everything in sight.
            VStack(spacing: 0) {
                message
                consent
                buttons
            }
            // At the largest text sizes the words scroll; the consent note and
            // the buttons stay put, so what choosing the ship accepts is in
            // sight beside the button that accepts it. The note's type stops
            // at AX2, and at least `messageFloor` of the words stay in sight.
            VStack(spacing: 0) {
                scrolling { message }
                    .frame(minHeight: Self.messageFloor, idealHeight: Self.messageFloor)
                consent
                buttons
            }
            // Shorter still (the largest sizes on the smallest phones): the
            // note goes to the end of the words, which scroll over the buttons.
            VStack(spacing: 0) {
                scrolling {
                    VStack(spacing: 0) {
                        message
                        consent
                    }
                }
                buttons
            }
        }
        .padding(.top, 24)
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .background(alignment: .top) { cloth(light) }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityIdentifier("passenger.order")
        .accessibilityAction(.escape) { model.answerPassengerOrder(accepted: false) }
        .onAppear { headlineFocused = true }
        .sheet(isPresented: $showTerms) {
            NavigationStack {
                TermsView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showTerms = false }
                        }
                    }
            }
            .tint(Palette.brassLight)
        }
    }

    /// Words that may run past their room: the scroll bar flashes when the
    /// card comes up, and a hairline marks the cut.
    private func scrolling<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ScrollView { content() }
            .scrollIndicatorsFlash(onAppear: true)
            .overlay(alignment: .bottom) {
                // The words run on under here: the hairline marks the cut.
                Rectangle()
                    .fill(Palette.brass.opacity(0.25))
                    .frame(height: 0.7)
                    .accessibilityHidden(true)
            }
    }

    /// The consent note, a button that opens the terms. Its type stops at AX2,
    /// as a footnote's may, so pinned above the buttons it leaves the words room.
    private var consent: some View {
        Button { showTerms = true } label: {
            note
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        // The whole consent sentence, as sighted people read it; hints can be turned off.
        .accessibilityLabel(PassageText.orderNote)
        .accessibilityHint(PassageText.orderNoteHint)
        .padding(.top, 12)
    }

    private var buttons: some View {
        VStack(spacing: 10) {
            Button(PassageText.orderAccept) { model.answerPassengerOrder(accepted: true) }
                .buttonStyle(BrassButtonStyle())
            Button(PassageText.orderDecline) { model.answerPassengerOrder(accepted: false) }
                .buttonStyle(GhostButtonStyle())
        }
        .padding(.top, 20)
    }

    private var message: some View {
        VStack(spacing: 12) {
            SwitchGlyph(icon: .ship, size: 34)
                .foregroundStyle(Palette.brassLight)
            Text(PassageText.orderCaption)
                .capsLabel(.caption)
                .accessibilityIdentifier(CapsLabel.identifier)
                .foregroundStyle(Palette.brass)
            Text(PassageText.orderHeadline)
                .typeface(.serif(.title3, weight: .semibold))
                .foregroundStyle(Palette.ivory)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($headlineFocused)
            Text(PassageText.orderBody)
                .typeface(.serif(.subheadline))
                .foregroundStyle(Palette.mist)
                .multilineTextAlignment(.center)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
    }

    /// "Choosing the ship accepts the Terms and disclaimers.", the last three words in brass light.
    private var note: some View {
        let full = PassageText.orderNote
        let link = PassageText.settingsRow
        let parts = full.components(separatedBy: link)
        let before = parts.first ?? full
        let after = parts.count > 1 ? parts[1] : ""
        return Text("\(Text(before))\(Text(link).foregroundStyle(Palette.brassLight))\(Text(after))")
            .typeface(.menuNote)
            .foregroundStyle(Palette.seaGrey)
            .multilineTextAlignment(.center)
    }

    private func cloth(_ light: SurfaceLight) -> some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20, style: .continuous)
        return ZStack(alignment: .top) {
            shape.fill(Palette.navy)
            WoolBackground(fillsScreen: false, room: light, lift: 1.06)
                .clipShape(shape)
            TopEdge(radius: 20)
                .stroke(Palette.brass, lineWidth: 0.8)
        }
        .ignoresSafeArea(edges: .bottom)
    }
}

/// The top edge of a panel with rounded top corners, for its brass hairline.
private struct TopEdge: Shape {
    var radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let r = min(radius, rect.width / 2, rect.height)
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + r), control: CGPoint(x: rect.maxX, y: rect.minY))
        return p
    }
}

// MARK: - Previews

#Preview("Board shut") {
    ZStack(alignment: .bottom) {
        LitWool()
        SwitchBoard(isOpen: .constant(false), coversStatusLine: .constant(false), cap: 400, lipHeight: 44)
    }
    .environment(AppModel(demo: true))
    .environment(InstrumentDriver())
    .preferredColorScheme(.dark)
}

#Preview("Board open") {
    ZStack(alignment: .bottom) {
        LitWool()
        SwitchBoard(isOpen: .constant(true), coversStatusLine: .constant(false), cap: 400, lipHeight: 44)
    }
    .environment(AppModel(demo: true))
    .environment(InstrumentDriver())
    .preferredColorScheme(.dark)
}

#Preview("Board open, north and by road") {
    let model = {
        let model = AppModel(demo: true)
        model.setNeedle(.north)
        model.requestPassage(.road)
        model.answerPassengerOrder(accepted: true)
        return model
    }()
    ZStack(alignment: .bottom) {
        LitWool()
        SwitchBoard(isOpen: .constant(true), coversStatusLine: .constant(false), cap: 400, lipHeight: 44)
    }
    .environment(model)
    .environment(InstrumentDriver())
    .preferredColorScheme(.dark)
}

#Preview("Passenger order") {
    ZStack(alignment: .bottom) {
        LitWool()
        PassengerOrderShade()
        PassengerOrderCard()
    }
    .environment(AppModel(demo: true))
    .environment(InstrumentDriver())
    .preferredColorScheme(.dark)
}
