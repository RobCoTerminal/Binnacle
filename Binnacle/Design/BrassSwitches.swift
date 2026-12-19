import SwiftUI
import BinnacleCore

// The harbour sheet's brass, from the board's: the same engraved slot and
// brass shoe (`EngravedSlot`, `BrassShoe`), thrown over the same detents
// (`ThrowSwitch`, `ThreeWayThrow`). Unlike the board's switches, these change
// the model only when a throw settles (the finger lifts, or a tap's throw
// ends), so one throw is one change and one write. A position the harbour
// refuses springs the shoe back to where it was.

// MARK: - Three positions

/// Dark · Under way · At anchor: one shoe over three stops in one slot. A
/// haptic at each detent passed; the station's mark and word light where the
/// shoe rests. One VoiceOver element, adjustable: swipe up or down to throw it.
struct ThreeWaySwitchView: View {
    struct Station {
        let icon: HarbourIcon?
        let word: String
    }

    let label: String
    /// Three stations, first to last.
    let stations: [Station]
    /// The station in force: the model's.
    let selected: Int
    let haptics: Haptics
    /// A throw settled on another station. Returns whether it took; if it
    /// didn't, the shoe springs back to `selected`.
    var onSettle: (Int) -> Bool

    /// 0 at the first stop, 1 at the last.
    @State private var position: Double
    @State private var drag: ThreeWayThrow.Drag?
    /// Reset by SwiftUI even when the drag is cancelled, which `onEnded` never hears about.
    @GestureState private var dragging = false
    @State private var throwTask: Task<Void, Never>?
    @State private var slotWidth: CGFloat = 0
    @ScaledMetric(relativeTo: .caption) private var iconMetric: CGFloat = 18
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.isEnabled) private var isEnabled

    init(label: String, stations: [Station], selected: Int, haptics: Haptics, onSettle: @escaping (Int) -> Bool) {
        self.label = label
        self.stations = stations
        self.selected = selected
        self.haptics = haptics
        self.onSettle = onSettle
        _position = State(initialValue: ThreeWayThrow.stop(selected))
    }

    /// How far the shoe runs: the slot less its 2 pt margins and the shoe.
    private var shoeTravel: CGFloat { max(0, slotWidth - 4 - BrassShoe.size.width) }

    /// The station nearest where the shoe is.
    private var shoeStation: Int { Int((position / ThreeWayThrow.gap).rounded()) }

    var body: some View {
        VStack(spacing: 6) {
            stationRow
            slot
        }
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .gesture(throwDrag)
        .opacity(isEnabled ? 1 : 0.45)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(stations.indices.contains(selected) ? stations[selected].word : "")
        .accessibilityHint(HarbourText.switchHint)
        .accessibilityAdjustableAction { direction in
            tap(selected + (direction == .increment ? 1 : -1))
        }
        .onChange(of: selected) { _, station in
            // A change from outside (a state that lapsed, Go dark now): the
            // shoe runs there without a haptic.
            guard drag == nil, throwTask == nil, abs(position - ThreeWayThrow.stop(station)) > 1e-6 else { return }
            run(from: shoeStation, to: station, haptic: false, done: {})
        }
        .onChange(of: dragging) { _, dragging in
            if !dragging { endDrag() }
        }
    }

    // MARK: Stations

    /// Each station sits over its stop: the first at the left, the middle
    /// centred, the last at the right. Mark beside word, or over it when the
    /// three don't fit side by side; and when even that doesn't fit (the
    /// harbour's longer words at the largest sizes), each on a line of its
    /// own, still at the left, the middle and the right, its word free to wrap.
    private var stationRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                ForEach(stations.indices, id: \.self) { i in station(i, stacked: false) }
            }
            HStack(alignment: .top, spacing: 8) {
                ForEach(stations.indices, id: \.self) { i in station(i, stacked: true) }
            }
            VStack(spacing: 4) {
                ForEach(stations.indices, id: \.self) { i in station(i, stacked: false, ownLine: true) }
            }
        }
    }

    private func station(_ i: Int, stacked: Bool, ownLine: Bool = false) -> some View {
        let lit = i == selected
        let quiet = contrast == .increased ? Palette.mist : Palette.seaGrey
        let s = stations[i]
        let alignment: Alignment = i == 0 ? .leading : i == stations.count - 1 ? .trailing : .center
        let mark = s.icon.map {
            HarbourGlyph(icon: $0, size: min(28, iconMetric)).foregroundStyle(lit ? Palette.brassLight : quiet)
        }
        let word = Text(s.word)
            .capsLabel(.caption)
            .accessibilityIdentifier(CapsLabel.identifier)
            .foregroundStyle(lit ? Palette.ivory : quiet)
            .multilineTextAlignment(alignment == .leading ? .leading : alignment == .trailing ? .trailing : .center)
            // Whole on a shared row; on its own line it may wrap rather than spill.
            .fixedSize(horizontal: !ownLine, vertical: true)
            .overlay(alignment: .bottom) {
                if lit, contrast == .increased {
                    Rectangle().fill(Palette.brass).frame(height: 1.5).offset(y: 3)
                }
            }
        return Group {
            if stacked {
                VStack(alignment: alignment.horizontal, spacing: 4) {
                    mark
                    word
                }
            } else {
                HStack(spacing: 6) {
                    mark
                    word
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 22, alignment: alignment)
        .contentShape(Rectangle())
        .onTapGesture { tap(i) }
    }

    // MARK: Slot and shoe

    private var slot: some View {
        EngravedSlot()
            .overlay(alignment: .leading) {
                BrassShoe()
                    .offset(x: 2 + CGFloat(position) * shoeTravel)
            }
            .overlay { detentMarks }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { slotWidth = $0 }
    }

    /// The two detents, marked on the slot's floor where the shoe's centre
    /// gives way, as the board's slot marks its one.
    private var detentMarks: some View {
        GeometryReader { proxy in
            detentMark(at: 0.25, in: proxy.size)
            detentMark(at: 0.75, in: proxy.size)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// One detent mark, `at` of the way along the shoe's travel.
    private func detentMark(at: CGFloat, in size: CGSize) -> some View {
        let shoe = BrassShoe.size.width
        let travel = max(0, size.width - 4 - shoe)
        let x = 2 + shoe / 2 + at * travel
        return Rectangle()
            .fill(Palette.brass.opacity(contrast == .increased ? 0.8 : 0.3))
            .frame(width: 0.8, height: 8)
            .position(x: x, y: size.height / 2)
    }

    // MARK: Throwing it

    /// A tap on another station throws the shoe there, over each detent between.
    private func tap(_ station: Int) {
        guard isEnabled, drag == nil, throwTask == nil, (0...ThreeWayThrow.last).contains(station), station != selected else { return }
        haptics.prepareSnap()
        run(from: selected, to: station, haptic: true) {
            settle(on: station)
        }
    }

    /// A throw as steps of `withAnimation`, each followed by a sleep for its length.
    private func run(from: Int, to: Int, haptic: Bool, done: @escaping () -> Void) {
        throwTask?.cancel()
        let steps = ThreeWayThrow.tapSteps(from: from, to: to, calm: reduceMotion)
        throwTask = Task {
            for step in steps {
                withAnimation(Self.curve(step)) { position = step.position }
                try? await Task.sleep(for: .seconds(step.duration))
                if Task.isCancelled { return }
                if step.detent, haptic { haptics.snap() }
            }
            position = ThreeWayThrow.stop(to)
            throwTask = nil
            done()
        }
    }

    private static func curve(_ step: ThreeWayThrow.Step) -> Animation {
        switch step.curve {
        case .linear: .linear(duration: step.duration)
        case .easeIn: .easeIn(duration: step.duration)
        case .easeOut: .easeOut(duration: step.duration)
        case .easeInOut: .easeInOut(duration: step.duration)
        }
    }

    /// The finger drags the shoe against each detent in turn; past half the
    /// gap it gives way, with the haptic, and the shoe goes on from there.
    private var throwDrag: some Gesture {
        DragGesture(minimumDistance: 4)
            .updating($dragging) { _, dragging, _ in dragging = true }
            .onChanged { value in
                guard isEnabled else { return }
                if drag == nil {
                    throwTask?.cancel()
                    throwTask = nil
                    drag = ThreeWayThrow.Drag(from: selected)
                    haptics.prepareSnap()
                }
                guard var current = drag else { return }
                let finger = Double(value.translation.width) / Double(max(shoeTravel, 1))
                let move = current.move(fingerTravel: finger)
                drag = current
                if move.detents > 0 {
                    withAnimation(.easeIn(duration: 0.08)) { position = move.position }
                    haptics.snap()
                } else {
                    position = move.position
                }
            }
            .onEnded { _ in endDrag() }
    }

    /// The finger lifted, or the drag was cancelled: the shoe settles at the
    /// station it's held at, and the model hears of it now.
    private func endDrag() {
        guard let finished = drag else { return }
        drag = nil
        withAnimation(.interpolatingSpring(stiffness: 900, damping: 60)) {
            position = ThreeWayThrow.stop(finished.station)
        }
        if finished.station != selected { settle(on: finished.station) }
    }

    /// Tells the model; if it refuses, the detent springs the shoe home.
    private func settle(on station: Int) {
        guard !onSettle(station) else { return }
        withAnimation(.interpolatingSpring(stiffness: 900, damping: 60)) {
            position = ThreeWayThrow.stop(selected)
        }
    }
}

// MARK: - A brass toggle

/// A short slot and a narrow shoe, thrown over the board's two-way detent
/// (`ThrowSwitch`): off at the left, on at the right. The riding light, Moving
/// on and the join card's age row. It's its own VoiceOver element: the words
/// beside it go in `label`, `value` and `hint`, and are hidden there.
struct BrassToggle: View {
    let isOn: Bool
    let label: String
    /// What VoiceOver reads after On or Off: "Up. Lowers itself at 23:11."
    var detail: String?
    var hint: String?
    var haptics: Haptics?
    /// A throw settled on the other side. Returns whether it took.
    var onSettle: (Bool) -> Bool

    static let slotWidth: CGFloat = 64
    static let shoeWidth: CGFloat = 30

    @State private var position: Double
    @State private var drag: ThrowSwitch.Drag?
    @GestureState private var dragging = false
    @State private var throwTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    init(isOn: Bool, label: String, detail: String? = nil, hint: String? = nil, haptics: Haptics? = nil,
         onSettle: @escaping (Bool) -> Bool) {
        self.isOn = isOn
        self.label = label
        self.detail = detail
        self.hint = hint
        self.haptics = haptics
        self.onSettle = onSettle
        _position = State(initialValue: isOn ? 1 : 0)
    }

    private var travel: CGFloat { Self.slotWidth - 4 - Self.shoeWidth }
    private var side: ThrowSwitch.Side { isOn ? .right : .left }

    var body: some View {
        EngravedSlot()
            .overlay(alignment: .leading) {
                BrassShoe(width: Self.shoeWidth, grips: 1)
                    .offset(x: 2 + CGFloat(position) * travel)
            }
            .frame(width: Self.slotWidth)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .onTapGesture { tap() }
            .gesture(throwDrag)
            .opacity(isEnabled ? 1 : 0.45)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityValue([isOn ? HarbourText.switchOn : HarbourText.switchOff, detail].compactMap { $0 }.joined(separator: ". "))
            .accessibilityHint(hint ?? "")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { tap() }
            .onChange(of: isOn) { _, on in
                guard drag == nil, throwTask == nil else { return }
                let stop: Double = on ? 1 : 0
                guard position != stop else { return }
                run(to: on ? .right : .left, haptic: false, done: {})
            }
            .onChange(of: dragging) { _, dragging in
                if !dragging { endDrag() }
            }
    }

    private func tap() {
        guard isEnabled, drag == nil, throwTask == nil else { return }
        haptics?.prepareSnap()
        let target = side.other
        run(to: target, haptic: true) { settle(target == .right) }
    }

    private func run(to target: ThrowSwitch.Side, haptic: Bool, done: @escaping () -> Void) {
        throwTask?.cancel()
        let from = position
        let to: Double = target == .right ? 1 : 0
        let steps = ThrowSwitch.tapSteps(calm: reduceMotion)
        throwTask = Task {
            for (index, step) in steps.enumerated() {
                withAnimation(Self.curve(step)) { position = from + (to - from) * step.position }
                try? await Task.sleep(for: .seconds(step.duration))
                if Task.isCancelled { return }
                if index == 0, haptic { haptics?.snap() }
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

    private var throwDrag: some Gesture {
        DragGesture(minimumDistance: 4)
            .updating($dragging) { _, dragging, _ in dragging = true }
            .onChanged { value in
                guard isEnabled else { return }
                if drag == nil {
                    throwTask?.cancel()
                    throwTask = nil
                    drag = ThrowSwitch.Drag(from: side)
                    haptics?.prepareSnap()
                }
                guard var current = drag else { return }
                let move = current.move(fingerTravel: Double(value.translation.width) / Double(max(travel, 1)))
                drag = current
                if move.snapped {
                    withAnimation(.easeIn(duration: 0.08)) { position = move.position }
                    haptics?.snap()
                } else if !current.isOver {
                    position = move.position
                }
            }
            .onEnded { _ in endDrag() }
    }

    private func endDrag() {
        guard let finished = drag else { return }
        drag = nil
        withAnimation(.interpolatingSpring(stiffness: 900, damping: 60)) {
            position = finished.side == .right ? 1 : 0
        }
        if finished.side != side { settle(finished.side == .right) }
    }

    private func settle(_ on: Bool) {
        guard !onSettle(on) else { return }
        withAnimation(.interpolatingSpring(stiffness: 900, damping: 60)) { position = isOn ? 1 : 0 }
    }
}

#Preview("Brass switches") {
    ZStack {
        LitWool()
        VStack(spacing: 30) {
            ThreeWaySwitchView(
                label: HarbourText.you,
                stations: [.init(icon: .lantern, word: HarbourText.dark),
                           .init(icon: .headingIn, word: HarbourText.underWay),
                           .init(icon: .anchor, word: HarbourText.atAnchor)],
                selected: 2, haptics: Haptics(), onSettle: { _ in true })
            HStack {
                Text(HarbourText.ridingLight).foregroundStyle(Palette.ivory)
                Spacer()
                BrassToggle(isOn: true, label: HarbourText.ridingLight, onSettle: { _ in true })
            }
        }
        .padding(24)
    }
    .environment(InstrumentDriver())
    .preferredColorScheme(.dark)
}
