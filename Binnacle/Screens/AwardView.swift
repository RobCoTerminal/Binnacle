import SwiftUI
import BinnacleCore

/// What a log just earned: the new pins in catalogue order, then the
/// promotion. A pin's sealed orders crack and the pin turns over into the
/// light, once; a promotion's paper rises into place and the seal is pressed.
/// Nothing under either counts the pubs still to go.
struct AwardView: View {
    let keepsakes: [Keepsake]
    let record: ServiceRecord

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var index = 0
    /// The wax has cracked (or, under Reduce Motion, faded).
    @State private var waxBroken = false
    @State private var pinShown = false
    /// The pin's turn about its upright axis: 180° face down, 0° face up.
    @State private var turn: Double = 180
    @State private var paperShown = false
    @State private var sealPressed = false
    @State private var sharing: Keepsake?
    @State private var haptics: Haptics?

    @ScaledMetric(relativeTo: .largeTitle) private var titleSize: CGFloat = 34

    private var keepsake: Keepsake? {
        keepsakes.indices.contains(index) ? keepsakes[index] : keepsakes.last
    }

    var body: some View {
        if let keepsake {
            // Scrolls only when large text makes it taller than the screen.
            GeometryReader { proxy in
                ScrollView {
                    page(keepsake)
                        .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .background(LitWool())
            .presentationBackground(Palette.navyDeep)
            .task(id: index) { await reveal() }
            .sheet(item: $sharing) { keepsake in
                KeepsakeSheet(keepsake: keepsake, record: record)
            }
        }
    }

    @ViewBuilder
    private func page(_ keepsake: Keepsake) -> some View {
        switch keepsake {
        case .pin(let badge): pinPage(badge)
        case .promotion(let promotion): promotionPage(promotion)
        case .serviceRecord: EmptyView()
        }
    }

    // MARK: A pin

    private func pinPage(_ badge: EarnedBadge) -> some View {
        let definition = BadgeCatalog.definition(badge.id)
        let size: CGFloat = typeSize.isAccessibilitySize ? 140 : 196
        return VStack(spacing: 20) {
            Spacer(minLength: 24)
            // The caps line, the pin, title, citation and pub line are one
            // element, read once the reveal settles.
            VStack(spacing: 20) {
                Text(definition.isSealed ? KeepsakeCopy.sealedOpened : KeepsakeCopy.pinAwarded)
                    .capsLabel(.caption)
                    .accessibilityIdentifier(CapsLabel.identifier)
                    .foregroundStyle(Palette.brass)
                RoomLit { light in
                    ZStack {
                        if reduceMotion {
                            PinView(badge: badge.id, size: size, light: light)
                        } else {
                            PinTurn(badge: badge.id, size: size, serial: record.serial, light: light, angle: turn)
                        }
                    }
                    .opacity(pinShown ? 1 : 0)
                    .overlay {
                        SealHalves(size: size * 0.78, light: light, broken: waxBroken, travels: !reduceMotion)
                    }
                }
                .frame(width: size, height: size)
                .padding(.vertical, 8)
                RoomLit { RibbonView(badge: badge.id, width: 52, light: $0) }
                    .opacity(pinShown ? 1 : 0)
                Text(definition.title)
                    .typeface(.menuHeading(size: titleSize))
                    .foregroundStyle(Palette.ivory)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                Text(definition.citation)
                    .typeface(.serif(.title3, italic: true))
                    .italic()
                    .foregroundStyle(Palette.mist)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                // The app's own record, so it names the pub; a card names it only if asked.
                Text("Awarded at \(badge.pubName)")
                    .capsLabel(.caption2)
                    .foregroundStyle(Palette.seaGrey)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(KeepsakeCopy.spokenPin(definition, pub: badge.pubName))

            Spacer(minLength: 24)
            buttons
        }
    }

    // MARK: A promotion

    private func promotionPage(_ promotion: Promotion) -> some View {
        VStack(spacing: 18) {
            Spacer(minLength: 16)
            Text(KeepsakeCopy.promoted)
                .capsLabel(.caption)
                .accessibilityIdentifier(CapsLabel.identifier)
                .foregroundStyle(Palette.brass)
                .accessibilityHidden(true)
            RoomLit { PromotionPaper(promotion: promotion, serial: record.serial, light: $0, sealPressed: sealPressed) }
                .offset(y: paperShown || reduceMotion ? 0 : 24)
                .opacity(paperShown ? 1 : 0)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(PromotionPaper.spoken(promotion, serial: record.serial))
            Spacer(minLength: 24)
            buttons
        }
    }

    // MARK: Buttons

    /// Side by side, Share hugs its label and the next step takes the rest,
    /// so its words keep to one line; stacked at accessibility sizes, each is
    /// the full width.
    private var buttons: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            if let keepsake {
                Button { sharing = keepsake } label: {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(GhostButtonStyle())
                .fixedSize(horizontal: !stacked, vertical: false)
            }
            // VoiceOver says the whole; Voice Control answers to either
            // form, so "Stow it" works where that's what the button shows.
            Button { advance() } label: { nextLabel(stacked: stacked) }
                .buttonStyle(BrassButtonStyle())
                .accessibilityLabel(nextTitle)
                .accessibilityInputLabels([nextTitle] + [nextShortTitle].compactMap { $0 })
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
    }

    /// The next step's words. Beside Share, where the whole won't fit on one
    /// line (Stow on the smallest phone), its shorter form; stacked, the
    /// whole, wrapping if it must.
    @ViewBuilder
    private func nextLabel(stacked: Bool) -> some View {
        if !stacked, let short = nextShortTitle {
            ViewThatFits(in: .horizontal) {
                Text(nextTitle)
                Text(short)
            }
        } else {
            Text(nextTitle)
        }
    }

    private var nextTitle: String {
        guard index + 1 < keepsakes.count else { return KeepsakeCopy.stow }
        if case .promotion = keepsakes[index + 1] { return KeepsakeCopy.yourPapers }
        return KeepsakeCopy.nextPin
    }

    /// A shorter form of `nextTitle`, where it has one.
    private var nextShortTitle: String? {
        index + 1 < keepsakes.count ? nil : KeepsakeCopy.stowShort
    }

    private func advance() {
        if index + 1 < keepsakes.count {
            // The next page is built hidden (wax whole, pin face down, paper
            // not yet up) in the same update that shows it, so it can't show
            // for a frame as the last page left it before its reveal resets it.
            withTransaction(\.disablesAnimations, true) {
                hideForReveal()
                index += 1
            }
        } else {
            dismiss()
        }
    }

    private func hideForReveal() {
        waxBroken = false
        pinShown = false
        turn = reduceMotion ? 0 : 180
        paperShown = false
        sealPressed = false
    }

    // MARK: The reveal

    /// Plays once per page. Under Reduce Motion the seal fades out and the
    /// pin fades in, lit, with no turn, scale or travel; the paper fades in
    /// with its seal already pressed. The haptics fire either way. Every
    /// pause goes through `pause`, so a reveal cancelled by Next pin stops
    /// there and never sets anything on the next page.
    private func reveal() async {
        guard let keepsake else { return }
        if haptics == nil { haptics = Haptics() }
        hideForReveal()
        switch keepsake {
        case .pin(let badge):
            guard await pause(450) else { return }
            haptics?.seal()
            if reduceMotion {
                withAnimation(.easeOut(duration: 0.25)) { waxBroken = true }
                guard await pause(250) else { return }
                withAnimation(.easeIn(duration: 0.3)) { pinShown = true }
                guard await pause(300) else { return }
            } else {
                // The wax cracks and its halves fall away; the pin, face
                // down, turns over into the light and lifts off the wool.
                withAnimation(.easeIn(duration: 0.35)) { waxBroken = true }
                withAnimation(.easeOut(duration: 0.12)) { pinShown = true }
                withAnimation(.spring(response: 0.8, dampingFraction: 0.72)) { turn = 0 }
                guard await pause(900) else { return }
            }
            Announcer.say(KeepsakeCopy.spokenPin(BadgeCatalog.definition(badge.id), pub: badge.pubName))
        case .promotion(let promotion):
            if reduceMotion {
                sealPressed = true
                withAnimation(.easeIn(duration: 0.3)) { paperShown = true }
                haptics?.seal()
                guard await pause(300) else { return }
            } else {
                withAnimation(.easeOut(duration: 0.5)) { paperShown = true }
                guard await pause(500) else { return }
                withAnimation(.easeOut(duration: 0.18)) { sealPressed = true }
                haptics?.seal()
                guard await pause(180) else { return }
            }
            Announcer.say(PromotionPaper.spoken(promotion, serial: record.serial))
        case .serviceRecord:
            break
        }
    }

    /// Waits `milliseconds`, and says whether the reveal is still wanted:
    /// false once its page has been left (the task is cancelled).
    private func pause(_ milliseconds: Int) async -> Bool {
        try? await Task.sleep(for: .milliseconds(milliseconds))
        return !Task.isCancelled
    }
}

/// The pin turning over, frame by frame: its face lit by the room light
/// turned into its own frame, so the bevel's light, the relief's walls and
/// the enamel's gloss sweep across it as it turns, and its shadow lengthening
/// as it lifts off the wool. Past 90° the plain reverse shows.
private struct PinTurn: View, Animatable {
    let badge: BadgeID
    let size: CGFloat
    let serial: Int
    let light: PinLight
    var angle: Double

    nonisolated var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    var body: some View {
        let lift = Relief.Pin.lifting + (Relief.Pin.pin - Relief.Pin.lifting) * (1 - min(1, max(0, angle / 180)))
        let turned = light.turned(angle)
        Group {
            if angle <= 90 {
                PinView(badge: badge, size: size, light: turned, height: lift)
            } else {
                // Seen from behind, mirrored back so its lettering reads.
                PinReverse(badge: badge, size: size, serial: serial, light: turned.turned(180))
                    .scaleEffect(x: -1, y: 1)
            }
        }
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
    }
}

/// The wax of sealed orders, whole until it cracks along a fixed jagged line
/// through its centre at about 100°. Its halves then move apart, turn and
/// fade (or, under Reduce Motion, only fade).
private struct SealHalves: View {
    let size: CGFloat
    let light: PinLight
    var broken: Bool
    var travels: Bool

    var body: some View {
        ZStack {
            half(.left)
            half(.right)
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
    }

    private func half(_ side: Crack.Side) -> some View {
        let sign: CGFloat = side == .left ? -1 : 1
        let moving = broken && travels
        return WaxSeal(size: size, light: light)
            .clipShape(Crack(side: side))
            .rotationEffect(.degrees(moving ? Double(sign) * 10 : 0))
            .offset(x: moving ? sign * 0.3 * size : 0, y: moving ? 0.08 * size : 0)
            .opacity(broken ? 0 : 1)
    }
}

/// One side of the crack: a fixed jagged line through the seal's centre,
/// leaning 10° off upright, and everything on that side of it.
private struct Crack: Shape {
    enum Side { case left, right }
    let side: Side

    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height)
        let a = 100 * Double.pi / 180
        let along = (x: CGFloat(cos(a)), y: CGFloat(sin(a)))
        let across = (x: -along.y, y: along.x)    // to the left of the line, on screen
        let jags: [(t: CGFloat, j: CGFloat)] = [(-0.7, 0), (-0.48, 0.03), (-0.34, -0.035), (-0.18, 0.045), (-0.04, -0.02),
                                               (0.1, 0.035), (0.24, -0.04), (0.38, 0.025), (0.52, -0.02), (0.7, 0)]
        let points = jags.map { CGPoint(x: rect.midX + (along.x * $0.t + across.x * $0.j) * s,
                                        y: rect.midY + (along.y * $0.t + across.y * $0.j) * s) }
        let away: CGFloat = side == .left ? 2 * s : -2 * s
        var p = Path()
        p.move(to: points[0])
        for point in points.dropFirst() { p.addLine(to: point) }
        p.addLine(to: CGPoint(x: points[points.count - 1].x + across.x * away, y: points[points.count - 1].y + across.y * away))
        p.addLine(to: CGPoint(x: points[0].x + across.x * away, y: points[0].y + across.y * away))
        p.closeSubpath()
        return p
    }
}
