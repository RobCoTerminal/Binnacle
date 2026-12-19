import SwiftUI
import UIKit
import WidgetKit
import BinnacleCore

struct CompassScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?
    @Environment(HarbourModel.self) private var harbour: HarbourModel?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.openURL) private var openURL
    @AppStorage(DefaultsKey.distanceStyle) private var distanceStyle: DistanceStyle = .nautical
    @State private var showLogbook = false
    @State private var showSettings = false
    @State private var boardOpen = false
    /// `-screen keepsake` and `-screen specimens`, in the demo.
    @State private var sharing: Keepsake?
    /// The pub a Rendezvous card is being made for (`RendezvousSheet`).
    @State private var rendezvousPub: Pub?
    @State private var showSpecimens = false
    @State private var showArtProbe = false
    /// The open board reaches the status line (on the SE).
    @State private var statusCovered = false
    /// Where the harbour sheet opens: at the top, at You, or with bring
    /// aboard over it (the last two for `-screen harbour-you` and `bring-aboard`).
    @State private var harbourOpening: HarbourSheet.Opening = .top
    @ScaledMetric(relativeTo: .headline) private var arrivalMetric: CGFloat = 64
    /// The arrival room's height when the board was opened, kept while it's
    /// open where the room follows the arrival (`roomFollowsArrival`). The
    /// board covers the room and says an arrival itself, so the dial's foot,
    /// and with it the open board's cap, stays put under the switches.
    @State private var roomUnderBoard: CGFloat?

    /// Room for Log arrival: 52 pt with 6 above and below, up to 84 from
    /// xxxLarge. The buttons' words stop growing at AX3 (`arrivalArea`),
    /// where Log arrival is 79.3 pt in it. Below the accessibility sizes,
    /// and at them without the harbour, it's kept whether or not you're at
    /// a pub, so arriving never moves the plate. At accessibility sizes once the harbour is active
    /// (`roomFollowsArrival`), it opens only at a pub, and stays open for it
    /// until a fix puts you clear of 120 m from it (`AppModel.arrivalHeld`): one
    /// row for Log arrival, two (Log arrival over Drop anchor) where you can
    /// anchor. Away from a pub, those 84 to 166 pt are the dial's: with the
    /// rank's one line, about 271 pt at AX3 on the 17 Pro, where it was 48.
    /// Both are defaults the owner can change.
    private var arrivalHeight: CGFloat {
        let one = min(84, max(64, arrivalMetric))
        guard roomFollowsArrival else { return one }
        guard let pub = model.arrival?.pub ?? model.arrivalHeld else { return 0 }
        if let harbour, canAnchor(harbour, at: pub) { return 2 * one - 2 }
        return one
    }
    /// Drop anchor goes under Log arrival at accessibility sizes, in the
    /// compact ghost style, and beside it below them, where the marks go
    /// before the words do and the words shrink to at most 80% to stay on
    /// one line (a default).
    private var anchorStacks: Bool { typeSize.isAccessibilitySize }
    /// At accessibility sizes, once the harbour is active, the arrival room
    /// opens only at a pub, and the dial is laid out before the plate, so
    /// the room comes and goes out of the dial alone. Without the harbour the
    /// room stays: there the dial isn't laid out first, so a room that came
    /// and went would be shared with the plate and could reflow the pub's
    /// name (a default).
    private var roomFollowsArrival: Bool { typeSize.isAccessibilitySize && harbour?.isActive == true }
    /// The arrival room as laid out: `arrivalHeight`, or while the board's
    /// open, the height it had when it opened (`roomUnderBoard`).
    private var roomHeight: CGFloat {
        if roomFollowsArrival, let roomUnderBoard { return roomUnderBoard }
        return arrivalHeight
    }
    /// The shut board's lip, kept clear under the arrival area. It stays 44 pt
    /// at every text size: its words are caps labels, which stop growing at
    /// AX1, and they fit its 36 pt band there. Any more would come out of the
    /// dial, which is limited by height at the largest sizes.
    private let lipHeight: CGFloat = 44
    /// The arrival room's spring, Log arrival's own.
    private static let roomSpring = Animation.spring(response: 0.45, dampingFraction: 0.8)

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            // Where the dial is laid out first (`roomFollowsArrival`), the
            // stack holds back for the rest only what it measures them at
            // when offered no height, and gives the dial everything else.
            // There the header holds its full height: its rank title,
            // shrinking to fit, let it measure about 12 pt short, and the
            // column ran 24 pt past its room in every accessibility shot
            // with the harbour, the header 6 pt high and the board's lip
            // 18 pt low (runs 49557536530 and 49593810278), the dial having
            // the 24. (Leave the gaps bare: a frame on a Spacer hides its
            // lowest layout priority, and the stack would share the room
            // between them and the dial at every size.)
            header
                .fixedSize(horizontal: false, vertical: roomFollowsArrival)
            Spacer(minLength: 6)
            CompassDial(style: distanceStyle)
                .padding(.horizontal, 26)
                .anchorPreference(key: DialBoundsKey.self, value: .bounds) { $0 }
                // Laid out first where the arrival room comes and goes
                // (`roomFollowsArrival`), taking all the height it's offered
                // even where the disc is limited by width (the Pro Max at
                // AX1), the rest above and below it: the plate keeps its least
                // height there, as it already had, so the room comes and goes
                // out of the dial alone and the pub's name never reflows on
                // arrival. The board's cap reads the disc, inside.
                .frame(maxHeight: roomFollowsArrival ? .infinity : nil)
                .layoutPriority(roomFollowsArrival ? 1 : 0)

            statusLine
                .frame(height: 26)
                .padding(.top, 8)
                // Unseen as well as unread while the open board rests over
                // any of it, so at rest its caps never show sliced along the
                // board's top edge (AX3 on the 17 Pro, run 50236439048). It
                // fades as the board sets off open or shut; while a finger
                // holds the board, it stays as it was until the board lets go.
                .opacity(boardOpen && statusCovered ? 0 : 1)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: boardOpen && statusCovered)
                .accessibilityHidden(boardOpen && statusCovered)
                // For the UI tests' audit, which finds the line with nothing
                // to say as an empty node (`KnownIssues`); VoiceOver doesn't read it.
                .accessibilityIdentifier("compass.statusLine")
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
                harbour: plateHarbour,
                onPrevious: { model.cycleTarget(-1) },
                onNext: { model.cycleTarget(1) }
            )
            .contextMenu { plateMenu }
            .padding(.horizontal, 18)
            // Unseen as well as unread under the open board, as the status
            // line is, so its top edge and screws never show sliced along the
            // board's top: at AX3 a one-line board header left about 25 pt of
            // it above the board (run 50407458982). Where the board covers it
            // whole, nothing changes on screen.
            .opacity(boardOpen ? 0 : 1)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: boardOpen)
            .accessibilityHidden(boardOpen)

            arrivalArea
                // Unseen while the open board holds the room shorter than
                // what it holds (an arrival under the switches), so a
                // finger drawing the board down never shows the buttons
                // over the plate; they show as the room opens.
                .opacity(roomHeight < arrivalHeight ? 0 : 1)
                .frame(height: roomHeight)
                .padding(.horizontal, 22)
                .accessibilityHidden(boardOpen)
                // With no arrival the room is an empty node the audit can't
                // describe; the identifier lets the UI tests know it.
                .accessibilityIdentifier("compass.arrivalRoom")

            Color.clear.frame(height: lipHeight)
        }
        // The arrival room opening or closing (accessibility sizes, with the
        // harbour) resizes the dial on the arrival's own spring, or at once
        // under Reduce Motion, which asks for no zooming; the buttons still
        // rise on their own spring, critically damped there.
        .animation(reduceMotion ? nil : Self.roomSpring, value: roomHeight)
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
        .overlay { joinCard }
        .sheet(isPresented: $showLogbook) {
            LogbookView().environment(model)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView().environment(model).environment(harbour)
        }
        .sheet(isPresented: harbourSheetUp, onDismiss: { harbourOpening = .top }) {
            HarbourSheet(opening: harbourOpening)
                .environment(harbour)
                .environment(model)
                .environment(instrument)
        }
        .sheet(item: $model.award) { award in
            AwardView(keepsakes: award.keepsakes, record: ServiceRecord(model: model))
        }
        .sheet(item: $sharing) { keepsake in
            KeepsakeSheet(keepsake: keepsake, record: ServiceRecord(model: model))
        }
        .sheet(item: $rendezvousPub) { pub in
            RendezvousSheet(pub: pub)
        }
        .sheet(isPresented: $showSpecimens) {
            SpecimenTray()
                .presentationBackground(Palette.navyDeep)
        }
        .sheet(isPresented: $showArtProbe) {
            KeepsakeProbe()
                .presentationBackground(Palette.navyDeep)
        }
        .onAppear {
            model.start()
            harbour?.start()
            startInstrument()
            openRequestedScreen()
            if model.isDemo && LaunchOptions.exportCards { ShareCards.exportForCI(model: model) }
            Task { await KeepsakeArt.warmUp() }
        }
        // The Take a Bearing control: back to the compass from any sheet but
        // an award, which is the moment's own (`AppModel.takeBearingFromControl`).
        .onChange(of: model.compassCalls) {
            showLogbook = false
            showSettings = false
            showSpecimens = false
            sharing = nil
            rendezvousPub = nil
            harbour?.sheetUp = false
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                model.start()
                harbour?.start()
                instrument?.start()
                // The Almanac picks up a location setting changed in Settings
                // (which can leave the app's own status as it was: "or
                // Widgets" is a separate switch). WidgetKit doesn't count
                // reloads against a widget's budget while the app is in the
                // foreground (Apple, "Keeping a widget up to date").
                WidgetCenter.shared.reloadAllTimelines()
            case .background:
                model.stop()
                harbour?.stop()
                instrument?.stop()
            default: break
            }
        }
        .onChange(of: harbourScreen) { _, screen in harbour?.setScreen(screen) }
        .onChange(of: reduceMotion) { _, calm in instrument?.calm = calm }
        .onChange(of: boardOpen) { _, open in
            // The arrival room keeps its height while the board's open. Once
            // it's let down, the room follows the arrival again, and the
            // board's top follows the dial's foot on the room's spring
            // (`BoardOpening` animates its travel), or at once under Reduce
            // Motion, as the dial does.
            if open {
                roomUnderBoard = roomFollowsArrival ? arrivalHeight : nil
            } else if roomUnderBoard != nil {
                withAnimation(reduceMotion ? nil : Self.roomSpring) { roomUnderBoard = nil }
            }
        }
        .onChange(of: roomFollowsArrival) { _, follows in
            // Joined, the demo turned on, or the text size changed with the
            // board open: hold the room as it now is until it's let down.
            if boardOpen { roomUnderBoard = follows ? arrivalHeight : nil }
        }
        .onChange(of: model.patina) { _, patina in instrument?.patina = patina }
        .onChange(of: model.boardRequest) { _, request in
            // The tour opens the board this way.
            guard let request else { return }
            boardOpen = request
            model.boardRequest = nil
        }
        // A harbour line (a refusal, a lapse) stays four seconds, as the model's do.
        .task(id: harbour?.notice) {
            guard harbour?.notice != nil else { return }
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            harbour?.clearNotice()
        }
    }

    /// The harbour sheet, from the lantern.
    private var harbourSheetUp: Binding<Bool> {
        Binding(get: { harbour?.sheetUp == true }, set: { harbour?.sheetUp = $0 })
    }

    /// What the plate shows of the harbour: nil until you join or the demo
    /// is on, and the plate is exactly as it was. Read from values the harbour
    /// keeps, so the plate does no new work per frame.
    private var plateHarbour: HarbourPlateContent? {
        guard let harbour, harbour.isActive else { return nil }
        var row: HarbourText.PlateRow?
        if let pub = model.target?.pub {
            row = harbour.plateRow(for: pub)
        } else if !harbour.isDemo, !HarbourEndpoint.isOpen {
            row = HarbourText.plateRow(.notOpen, crewAtAnchor: false)
        }
        var stand: HarbourPlateContent.Stand?
        if harbour.standShowing, let pub = harbour.phase.pub, let lowers = harbour.ridingLightUntil {
            stand = HarbourPlateContent.Stand(
                callsign: harbour.callsign?.text,
                foot: HarbourText.standFoot(pub: pub.name, lowers: harbour.timeText(lowers)),
                seenBy: HarbourText.standSeenBy(harbour.seenBy)
            )
        }
        return HarbourPlateContent(row: row, isDemo: harbour.isDemo, stand: stand)
    }

    /// The join card, raised from Settings → Harbour: the room dims and the
    /// card rises on the board's spring, as the passenger order does.
    private var joinCard: some View {
        let spring = BoardThrow.spring(calm: reduceMotion)
        return ZStack(alignment: .bottom) {
            if let harbour, harbour.joinCardUp {
                HarbourJoinShade(harbour: harbour)
                    .transition(.opacity)
                HarbourJoinCard(harbour: harbour)
                    .padding(.top, 12)
                    .transition(.move(edge: .bottom))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .animation(.interpolatingSpring(mass: 1, stiffness: spring.stiffness, damping: spring.damping), value: harbour?.joinCardUp == true)
    }

    /// Where the app is, for when the harbour may look (`HarbourSchedule.mayLook`).
    /// Booleans only: before anyone joins, just whether the harbour is active.
    private var harbourScreen: HarbourSchedule.Screen {
        if showLogbook || showSettings || sharing != nil || showSpecimens || model.award != nil { return .elsewhere }
        guard let harbour, harbour.isActive else { return .compass }
        if harbour.sheetUp { return .sheet }
        return harbour.standShowing ? .stand : .compass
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

    /// The floating buttons: the logbook, the harbour's lantern once you've
    /// joined (or the demo is on), and Settings. Their glass goes on the
    /// buttons rather than inside the labels, so a press dims the label and
    /// not the glass. In the riding light's stand view they're put away, and a
    /// lit lantern (not a button) stands at the top.
    private var header: some View {
        let standing = harbour?.standShowing == true
        return headerButtons
            .opacity(standing ? 0 : 1)
            .accessibilityHidden(standing)
            .allowsHitTesting(!standing)
            .overlay {
                if standing {
                    ZStack {
                        HarbourGlyph(icon: .ridingLight, size: 44).foregroundStyle(Palette.brassLight)
                        LanternMark(lit: true, size: 44)
                    }
                    .accessibilityHidden(true)
                }
            }
            .animation(.easeInOut(duration: 0.3), value: standing)
    }

    private var headerButtons: some View {
        ChromeGlassGroup {
            HStack {
                Button { showLogbook = true } label: {
                    HStack(spacing: 12) {
                        LitRankInsignia(tier: model.rankProgress.current.tier, size: 38)
                        VStack(alignment: .leading, spacing: 2) {
                            // One line, growing no further than AX1 and
                            // shrinking to fit beside the lantern: never below
                            // 15 pt, its default size ("Chief Petty Officer"
                            // needs about 0.71 on the SE at AX1). Two lines
                            // took 43 pt from the dial at AX3. The Large
                            // Content Viewer shows it whole (a default).
                            Text(model.rankProgress.current.title)
                                .typeface(.serif(.subheadline, weight: .semibold))
                                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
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
                // Chrome that stops growing: a long press at accessibility
                // sizes shows it large (Apple's Large Content Viewer).
                .accessibilityShowsLargeContentViewer {
                    Label("Logbook · \(model.rankProgress.current.title)", systemImage: "book.closed")
                }

                Spacer()

                HStack(spacing: 12) {
                    if let harbour, harbour.isActive {
                        LanternButton(harbour: harbour)
                    }
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 17))
                            .foregroundStyle(Palette.brass)
                            .frame(width: 44, height: 44)
                            .contentShape(Circle())
                    }
                    .chromeGlass(.circle)
                    .accessibilityLabel("Settings")
                    .accessibilityShowsLargeContentViewer {
                        Label("Settings", systemImage: "gearshape")
                    }
                }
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
            } else if let notice = harbour?.notice {
                Text(notice).foregroundStyle(Palette.brassLight)
            } else if model.compassNeedsSwinging {
                Text("Swing the compass: trace a figure of eight").foregroundStyle(Palette.brassLight)
            } else if let sounding = model.surveyProgress, model.target != nil {
                // A survey under way with a pub on the plate (by hand, on leaving the chart, after four hours).
                Text(SurveyText.sounding(done: sounding.started, of: sounding.of)).foregroundStyle(Palette.brassLight)
            } else if model.approximate {
                // Asks for Precise Location while the app is in use, or opens
                // Settings where iOS won't ask. Over "No compass fitted" and
                // "On course": with an approximate fix neither the pub nor the
                // course can be trusted (a default). Under the notices, the
                // swing and a survey's soundings, which come and go.
                Button("Turn on Precise Location") {
                    let open = openURL
                    model.turnOnPrecise {
                        if let url = URL(string: UIApplication.openSettingsURLString) { open(url) }
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(Palette.brassLight)
                .accessibilityHint("Without it the bearings are rough and arrivals can't be logged.")
            } else if !model.hasCompass, model.target != nil || model.needle == .north {
                Text("No compass fitted. North is up.").foregroundStyle(Palette.seaGrey)
            } else if model.isOnCourse {
                Text("On course").foregroundStyle(Palette.brassLight)
            } else {
                // Nothing to say: the line's frame keeps its 26 pt. A blank
                // text here was an element with nothing in it, which the audit
                // failed for contrast and Dynamic Type (run 50274972688).
                Color.clear
            }
        }
        .capsLabel(.caption2)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 24)
        .animation(.easeInOut(duration: 0.3), value: model.notice)
        .animation(.easeInOut(duration: 0.3), value: harbour?.notice)
        .animation(.easeInOut(duration: 0.3), value: model.isOnCourse)
        .animation(.easeInOut(duration: 0.3), value: model.approximate)
        // Its coming and going, not each count.
        .animation(.easeInOut(duration: 0.3), value: model.surveyProgress != nil)
    }

    /// Log arrival, and once you've joined the harbour, Drop anchor beside it
    /// (under it at accessibility sizes). Logging and anchoring stay separate:
    /// neither prompts the other.
    @ViewBuilder private var arrivalArea: some View {
        ZStack {
            if let arrival = model.arrival {
                if let harbour, canAnchor(harbour, at: arrival.pub) {
                    Group {
                        if anchorStacks {
                            VStack(spacing: 10) {
                                logArrival(arrival)
                                anchorButton(harbour, pub: arrival.pub)
                            }
                        } else {
                            // Side by side; where their words and marks don't
                            // both fit (the SE), the marks go before the words
                            // would be cut.
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 10) {
                                    logArrival(arrival)
                                    anchorButton(harbour, pub: arrival.pub)
                                }
                                HStack(spacing: 10) {
                                    logArrival(arrival)
                                    anchorButton(harbour, pub: arrival.pub)
                                }
                                .labelStyle(.titleOnly)
                            }
                        }
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    // Before anyone joins, exactly as it was.
                    logArrival(arrival)
                }
            }
        }
        // The words stop growing at AX3 (a default the owner can change):
        // Log arrival's at 40 pt, Drop anchor's and the logged line's at
        // 36. There Log arrival is 79.3 pt in its 84 pt room, and with Drop
        // anchor under it the two are 148.3 in 166 (run 49640600589). At
        // AX5 Log arrival kept its full 96 pt over Drop anchor, which
        // shrank to its floor, and the two ran about 3 pt past their room
        // (worked out; Drop anchor's foot is hidden), onto the plate's foot
        // and under the board's edge. A bigger room would come out of the
        // dial, already down to 57 pt there. Alone, at AX4 and AX5, Log
        // arrival's words would likely shrink to fit its 84, to about 43 pt
        // (not shot), so the cap costs them a little.
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Critically damped under Reduce Motion, as the screen's other risers are.
        .animation(.spring(response: 0.45, dampingFraction: reduceMotion ? 1 : 0.8), value: model.arrival?.pub.id)
    }

    @ViewBuilder private func logArrival(_ arrival: Bearing) -> some View {
        if model.arrivalAlreadyLogged {
            // Up to three lines, shrinking as the plate's small row does
            // (half size at accessibility sizes), so it fits one row beside
            // Drop anchor at xxLarge and xxxLarge.
            Label("\(arrival.pub.name) is in tonight's log", systemImage: "checkmark.seal")
                .typeface(.serif(.subheadline))
                .lineLimit(3)
                .minimumScaleFactor(typeSize.isAccessibilitySize ? 0.5 : 0.8)
                .foregroundStyle(Palette.mist)
                .frame(maxWidth: .infinity)
                .transition(.opacity)
        } else {
            Button { model.logArrival() } label: {
                // One line, beside Drop anchor or under it, shrinking to 80% before it's cut.
                Label("Log arrival", systemImage: "book.closed")
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .buttonStyle(BrassButtonStyle())
            .disabled(model.isLogging)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .accessibilityHint("Enters \(arrival.pub.name) in your log.")
        }
    }

    /// Drop anchor shows once you've joined, with the harbour open (or the
    /// demo), at a pub the harbour can chart (one with an Apple Place ID).
    private func canAnchor(_ harbour: HarbourModel, at pub: Pub) -> Bool {
        harbour.canChange && (harbour.isDemo || HarbourEndpoint.isOpen) && HarbourPub(pub) != nil
    }

    /// Drop anchor; Weigh anchor while you're already at anchor there. A
    /// refusal (no fresh fix near the pub) shows on the status line.
    private func anchorButton(_ harbour: HarbourModel, pub: Pub) -> some View {
        let anchoredHere: Bool
        if case .anchored(let at) = harbour.phase, at.place == pub.placeID {
            anchoredHere = true
        } else {
            anchoredHere = false
        }
        return Button {
            if anchoredHere {
                harbour.goDark()
            } else if let refused = harbour.dropAnchor() {
                harbour.tell(refused)
            }
        } label: {
            Label {
                Text(anchoredHere ? HarbourText.weighAnchor : HarbourText.dropAnchor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            } icon: {
                ButtonMark(icon: .anchor)
            }
        }
        // Under Log arrival at accessibility sizes, the compact ghost (the
        // harbour sheet's Steer for): its words are subheadline, with 8 pt
        // above and below them where the full one has 15 (a default). They
        // grow to AX3, as Log arrival's do (`arrivalArea`), and shrink to
        // 80% to fit.
        .buttonStyle(GhostButtonStyle(compact: anchorStacks))
        .accessibilityHint(anchoredHere ? HarbourText.weighAnchorHint : HarbourText.dropAnchorHint(pub.name))
    }

    /// A long press on the plate, with a pub on it: send a Rendezvous for
    /// it, or open it in Maps (Google's pubs in Google Maps, by their place
    /// ID). Nothing in north mode or before the first bearing.
    @ViewBuilder private var plateMenu: some View {
        if model.needle == .pub, let pub = model.target?.pub {
            Button { rendezvousPub = pub } label: {
                Label(RendezvousCopy.action, systemImage: "paperplane")
            }
            .accessibilityHint(RendezvousCopy.actionHint)
            if let url = Rendezvous(pub: pub).mapsURL {
                Button { openURL(url) } label: {
                    Label(RendezvousCopy.openInMaps, systemImage: "map")
                }
            }
        }
    }

    private func openRequestedScreen() {
        switch LaunchOptions.screen {
        case "logbook": showLogbook = true
        case "settings": showSettings = true
        case "award": model.presentSampleAward()
        case "promotion": model.presentSamplePromotion()
        case "keepsake": sharing = model.earnedInOrder.last.map(Keepsake.pin)
        case "rendezvous": rendezvousPub = model.isDemo ? Demo.pubs(now: Date()).first : nil
        case "specimens": showSpecimens = model.isDemo
        case "art-probe": showArtProbe = model.isDemo
        case "switches": boardOpen = true
        case "passenger":
            // As on a first throw of the ship: the board up, the ship held, the order up.
            boardOpen = true
            model.raisePassengerOrderForDemo()
        case "terms": showSettings = true
        case "harbour", "harbour-you", "bring-aboard":
            // With `-harbour demo` or `riding`: the sheet, at the top, at You,
            // or with bring aboard over it.
            guard let harbour, harbour.isActive else { break }
            harbourOpening = LaunchOptions.screen == "harbour-you" ? .you : LaunchOptions.screen == "bring-aboard" ? .bringAboard : .top
            harbour.sheetUp = true
        case "harbour-join":
            // As after Settings → Harbour → Join the harbour.
            if harbour?.isJoined == false { harbour?.joinCardUp = true }
        // "riding-light" opens nothing: the demo phone lies face up and
        // still, and the stand view shows after its 3 seconds.
        default: break
        }
    }
}

/// The header's lantern, once you've joined or the demo is on: lit while
/// anyone can see you, unlit while you're dark. A tap opens the harbour sheet.
private struct LanternButton: View {
    let harbour: HarbourModel

    var body: some View {
        Button { harbour.sheetUp = true } label: {
            LanternMark(lit: harbour.isShowing, size: 28)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .chromeGlass(.circle)
        .accessibilityLabel(label)
        .accessibilityHint(HarbourText.lanternHint)
        // A 44 pt mark that doesn't grow: a long press at accessibility sizes
        // shows its name large (Apple's Large Content Viewer).
        .accessibilityShowsLargeContentViewer {
            Text(HarbourText.sheetTitle)
        }
    }

    private var label: String {
        let line = HarbourText.spokenLantern(harbour.phase, seenBy: harbour.seenBy)
        return harbour.isDemo ? HarbourText.spokenDemo(line) : line
    }
}

/// A harbour mark beside a button's words, growing with them (17 pt to 26).
private struct ButtonMark: View {
    let icon: HarbourIcon
    @ScaledMetric(relativeTo: .headline) private var size: CGFloat = 17

    var body: some View {
        HarbourGlyph(icon: icon, size: min(26, size))
    }
}

/// What the bearing plate shows of the harbour once you've joined (or the
/// demo is on): the row under the hairline, and the stand view's words.
struct HarbourPlateContent: Equatable {
    /// The row for the plate's pub; nil leaves it empty, at its height.
    var row: HarbourText.PlateRow?
    var isDemo: Bool
    /// While the riding light's stand view shows.
    var stand: Stand?

    struct Stand: Equatable {
        var callsign: String?
        /// "The Ship's Lantern · lowers itself at 23:11".
        var foot: String
        /// "Seen by crew and harbour".
        var seenBy: String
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
        // For the UI tests' audit (BinnacleUITests/KnownIssues.swift): the dial's one element.
        .accessibilityIdentifier("compass.dial")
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
    /// The harbour's row and stand view (`HarbourPlateContent`). Nil until
    /// you join or the demo is on: the plate is exactly as it was.
    var harbour: HarbourPlateContent?
    var onPrevious: () -> Void
    var onNext: () -> Void

    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize

    private var isNorth: Bool { needle == .north }
    /// The riding light's stand view: the plate keeps its rows and height and
    /// reads the stand's words instead.
    private var standing: Bool { harbour?.stand != nil }
    /// Which words are up: the pub's, the heading's, or the stand's.
    private var pubShown: Bool { !isNorth && !standing }
    private var northShown: Bool { isNorth && !standing }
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
    /// How far a chevron sits in from its column's outer edge: its ink about
    /// 2.5 pt inside the caps' line and 25 pt in from the plate's edge, as in
    /// the reference (`design/preview-compass.png`). Centred in its column it
    /// sat 34 pt in. The column, and with it the tap target, is unchanged.
    private static let chevronInset: CGFloat = 2
    /// The small row's dot: its centre 4.5 pt over the baseline at the default
    /// size, as the reference draws it, growing with the words. On the
    /// baseline it read as a full stop.
    @ScaledMetric(relativeTo: .footnote) private var dotLift: CGFloat = 4.5

    /// Whether the chevrons are there to step between pubs. North has none
    /// to step through; hidden, their columns go to the short state.
    private var canStep: Bool { pubShown && count > 1 && target != nil }
    /// The lines the harbour row keeps: one, or two from xxLarge up, where its
    /// right side goes under its left. (Caps stop growing at AX1.)
    private var harbourLines: Int { typeSize >= .xxLarge ? 2 : 1 }

    var body: some View {
        VStack(spacing: 10) {
            capsRow
            HStack(spacing: Self.chevronGap) {
                chevron("chevron.left", edge: .leading, label: "Previous pub", action: onPrevious)
                VStack(spacing: 8) {
                    titleRow
                    details
                }
                .frame(maxWidth: .infinity)
                chevron("chevron.right", edge: .trailing, label: "Next pub", action: onNext)
            }
            if let harbour {
                harbourRow(harbour)
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 20)
        .padding(.bottom, 18)
        .background(LitPlate())
        .animation(.easeInOut(duration: 0.25), value: target?.pub.id)
        .animation(.easeInOut(duration: 0.25), value: needle)
        .animation(.easeInOut(duration: 0.3), value: standing)
    }

    // MARK: Caps row

    /// One mode's caps at a time, crossfading, over the row's unseen lines
    /// and the widest caps, which keep the row as tall either way. The mode
    /// that isn't up isn't there at all: laid out unseen, its words were
    /// elements the audit failed for contrast under the other mode's, the
    /// stand view and the open board (run 50274972688).
    private var capsRow: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 4) {
                ForEach(0..<capsLines, id: \.self) { _ in Text(verbatim: "X") }
            }
            .hidden()
            // The widest the pub caps get, unseen, so the row wraps (or
            // doesn't) the same way in every state.
            caps("Bearing 88 of 88", "888° true").hidden()
            if pubShown {
                caps(pubTopLeft, pubTopRight)
                    .transition(.opacity)
            }
            if northShown {
                caps(PassageText.plateHeading, northTopRight)
                    .transition(.opacity)
            }
            if let stand = harbour?.stand {
                standCaps(stand)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .capsLabel(.caption2)
        .engraved()
    }

    /// Two sides of the caps row, their figures the readouts' (`Readout`):
    /// "BEARING 1 OF 5" and "030° TRUE".
    private func caps(_ left: String, _ right: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                Readout(left, style: .caption2, bold: true)
                Spacer(minLength: 12)
                Readout(right, style: .caption2, bold: true).monospacedDigit()
            }
            VStack(spacing: 4) {
                Readout(left, style: .caption2, bold: true)
                Readout(right, style: .caption2, bold: true).monospacedDigit()
            }
        }
    }

    /// Your callsign centred, or "RIDING LIGHT" and "AT ANCHOR" apart.
    @ViewBuilder private func standCaps(_ stand: HarbourPlateContent.Stand) -> some View {
        if let callsign = stand.callsign {
            Readout(callsign, style: .caption2, bold: true).frame(maxWidth: .infinity)
        } else {
            let parts = HarbourText.standLabel.components(separatedBy: " · ")
            caps(parts.first ?? "", parts.count > 1 ? parts[1] : "")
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
    /// accessibility sizes, and a longer one shrinks to fit them.
    ///
    /// Squeezed shorter than its lines (at accessibility sizes the plate gets
    /// less than it would like: in CI's AX3 and AX5 shots, with the harbour
    /// or without it, its least height), the row keeps one line. That line gives way to 60% of its
    /// height and no further, which sets the plate's least height. The
    /// words hang over the row's lines, so they fit the row as it's laid
    /// out, never the smaller height the screen's stack may offer the
    /// plate, and shrink within it and to the column's width, to 40% at
    /// most, before they're cut (a default). So a long name can get smaller
    /// to fit the width without the row, and with it the plate, getting
    /// shorter. At AX5 the name sat at the row's floor and was cut: "The
    /// Ship's La…" at 0.6 in run 49557536530, and with one floor of 0.5 for
    /// the row and the words (`0d19ad3`), "The Ship's Lante…" in run
    /// 49593810278, where the plate came out 0.1 of a line shorter and its
    /// name smaller. The row chooses by the height it's offered, not by the
    /// words, so stepping between pubs or turning the card in north mode
    /// doesn't swap it. Below the accessibility sizes both are the same.
    private var titleRow: some View {
        ViewThatFits(in: .vertical) {
            titleLayers(lines: titleLines, wordsScale: 0.6)
            titleLayers(lines: 1, wordsScale: titleLines > 1 ? 0.4 : 0.6)
        }
        .typeface(.plateTitle)
        .engraved()
        .multilineTextAlignment(.center)
    }

    /// The title's words over `lines` unseen lines, as wide as the column,
    /// which set the row's height. The words are laid out in that height
    /// and width, within the same lines, shrinking to `wordsScale` before
    /// they're cut (north mode's points to half, or to `wordsScale` where
    /// that's less).
    private func titleLayers(lines: Int, wordsScale: CGFloat) -> some View {
        Text(verbatim: Array(repeating: "X", count: lines).joined(separator: "\n"))
            .hidden()
            .frame(maxWidth: .infinity)
            .overlay {
                ZStack {
                    Text(title)
                        .plateLayer(shown: pubShown)
                        .accessibilityIdentifier("plate.title")
                    if northShown {
                        northTitle
                            .minimumScaleFactor(min(0.5, wordsScale))
                    }
                    if standing {
                        Text(HarbourText.roomAtOurTable)
                            .accessibilityIdentifier("plate.title")
                    }
                }
                .minimumScaleFactor(wordsScale)
            }
            .lineLimit(lines)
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
                .typeface(.plateSmall)
            }
            .hidden()
            // The stand view's foot sits in the room's middle (the overlay).
            if harbour?.stand == nil {
                if isNorth {
                    northDetails
                } else if access != .denied, let target {
                    pubDetails(target)
                }
            }
        }
        .frame(maxWidth: .infinity)
        // The short states and the stand view's foot get the room the unseen
        // rows keep, centred in it, and the chevrons' columns too while
        // they're hidden: the plate's full inner width. The overlay never
        // changes the room's size.
        .overlay {
            if let stand = harbour?.stand {
                Text(stand.foot)
                    .italic()
                    .typeface(.plateSmall)
                    .smallRow(lines: smallLines + 1, scale: smallScale)
                    .frame(maxWidth: .infinity)
            } else if pubShown {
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
                    Readout(minutes, style: .footnote).fixedSize()
                    dot
                    Readout(status, style: .footnote).fixedSize()
                }
                // Too wide for one line: one text that wraps within the row's
                // lines (two from xxLarge up), shrinking only if it must.
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    PlateGlyph(icon: SwitchIcon(passage))
                    Readout(minutes + PassageText.dot + status, style: .footnote)
                        .smallRow(lines: smallLines, scale: smallScale)
                }
            }
            .typeface(.plateSmall)
            .plateRow()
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
            .typeface(.serif(.subheadline, weight: .semibold))
            .underline()
        } else if target == nil {
            Text(subtitle)
                .typeface(.plateSmall)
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
                        Readout(PassageText.plateBears(target.pub.name, bearing: Int(Geo.normalize(target.bearing.rounded()))), style: .footnote)
                            .smallRow(lines: smallLines, scale: smallScale)
                    }
                    .plateRow()
                } else {
                    Text(PassageText.plateNoPub)
                }
            }
            .typeface(.plateSmall)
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
        // Read on the main actor: iOS 26's alignment-guide closure is Sendable.
        let lift = dotLift
        return Circle().fill(Palette.brassDeep.opacity(0.6)).frame(width: 3, height: 3)
            .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + lift }
    }

    // MARK: The harbour row

    /// An engraved hairline, then one engraved caps row for the pub on the
    /// plate (it pages with the chevrons): an anchor beside the count at
    /// anchor, heading in beside a count heading in, and a riding light at the
    /// row's end where one is up. It keeps
    /// `harbourLines` lines whatever it says, empty while waiting and in north
    /// mode; in the stand view it reads who sees you.
    private func harbourRow(_ harbour: HarbourPlateContent) -> some View {
        VStack(spacing: 10) {
            HarbourHairline(demo: harbour.isDemo)
            ZStack {
                VStack(spacing: 4) {
                    ForEach(0..<harbourLines, id: \.self) { _ in Text(verbatim: "X") }
                }
                .hidden()
                if let stand = harbour.stand {
                    HStack(spacing: 8) {
                        PlateMark(icon: .ridingLight)
                        Readout(stand.seenBy, style: .caption2, bold: true).lineLimit(harbourLines).minimumScaleFactor(0.7)
                        Spacer(minLength: 0)
                    }
                } else if !isNorth, let row = harbour.row, !row.left.isEmpty {
                    harbourWords(row)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .capsLabel(.caption2)
            .engraved()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(harbourSpoken(harbour))
        .accessibilityHidden(harbourSpoken(harbour).isEmpty)
        .accessibilityIdentifier("plate.harbour")
    }

    /// Below xxLarge, one line that shrinks as one, words and spacing
    /// together, in steps, before anything truncates; where even that won't
    /// do at a readable size (the SE, with crew at anchor), the left side's
    /// shorter words (`PlateRow.leftCompact`). From xxLarge, the right side
    /// goes under the left when it must. The marks say what each side counts
    /// (`PlateRow.leftMark`, `rightMark`), and the riding light ends the row
    /// whenever the pub shows one, whatever the right side holds.
    @ViewBuilder private func harbourWords(_ row: HarbourText.PlateRow) -> some View {
        if harbourLines == 1, let compact = row.leftCompact {
            ViewThatFits(in: .horizontal) {
                harbourLine(row, scale: 1)
                harbourLine(row, scale: 0.9)
                harbourLine(row, scale: 0.8)
                harbourLine(row, scale: 0.7)
                harbourLine(row, left: compact, scale: 0.8)
                harbourLine(row, left: compact, scale: 0.7)
                harbourLine(row, left: compact, scale: 0.6)
            }
        } else if harbourLines == 1 {
            ViewThatFits(in: .horizontal) {
                harbourLine(row, scale: 1)
                harbourLine(row, scale: 0.9)
                harbourLine(row, scale: 0.8)
                harbourLine(row, scale: 0.7)
                harbourLine(row, scale: 0.6)
            }
        } else {
            ViewThatFits(in: .horizontal) {
                harbourLine(row, scale: 1)
                VStack(spacing: 4) {
                    HStack(spacing: 8) {
                        if let mark = row.leftMark { PlateMark(icon: HarbourIcon(mark)) }
                        Readout(row.left, style: .caption2, bold: true).lineLimit(1).minimumScaleFactor(0.6)
                        if row.right == nil, row.ridingLight { PlateMark(icon: .ridingLight) }
                    }
                    if let right = row.right {
                        HStack(spacing: 8) {
                            if let mark = row.rightMark { PlateMark(icon: HarbourIcon(mark)) }
                            Readout(right, style: .caption2, bold: true).lineLimit(1).minimumScaleFactor(0.6)
                            if row.ridingLight { PlateMark(icon: .ridingLight) }
                        }
                    }
                }
            }
        }
    }

    /// The row on one line, its caps at `scale`: left at the leading edge,
    /// right and the riding light at the trailing edge. `left` stands in for
    /// the row's left words (its compact form).
    private func harbourLine(_ row: HarbourText.PlateRow, left: String? = nil, scale: CGFloat) -> some View {
        HStack(spacing: 8) {
            if let mark = row.leftMark { PlateMark(icon: HarbourIcon(mark)) }
            Readout(left ?? row.left, style: .caption2, bold: true, scale: scale).lineLimit(1)
            Spacer(minLength: 10)
            if let right = row.right {
                if let mark = row.rightMark { PlateMark(icon: HarbourIcon(mark)) }
                Readout(right, style: .caption2, bold: true, scale: scale).lineLimit(1)
            }
            if row.ridingLight { PlateMark(icon: .ridingLight) }
        }
        .capsLabel(.caption2, scale: scale)
    }

    private func harbourSpoken(_ harbour: HarbourPlateContent) -> String {
        let line: String
        if let stand = harbour.stand {
            line = stand.seenBy + "."
        } else if !isNorth, let row = harbour.row, !row.left.isEmpty {
            line = row.spoken
        } else {
            return ""
        }
        return harbour.isDemo ? HarbourText.spokenDemo(line) : line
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

    /// A chevron toward the plate's `edge` of its column (`chevronInset`).
    private func chevron(_ symbol: String, edge: HorizontalEdge, label: String, action: @escaping () -> Void) -> some View {
        // North has no pubs to step through: hidden and disabled.
        let usable = canStep
        return Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .engraved()
                .padding(edge == .leading ? .leading : .trailing, Self.chevronInset)
                .frame(width: Self.chevronWidth, height: 48, alignment: edge == .leading ? .leading : .trailing)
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
/// figure never breaks, and its digits are the readouts' (`Readout`).
private struct BigFigure: View {
    let value: String
    let unit: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Readout(value, style: .title3, bold: true)
                .typeface(.plateFigure)
                .monospacedDigit()
            Text(unit).capsLabel(.caption2)
                .accessibilityIdentifier(CapsLabel.identifier)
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
            .accessibilityIdentifier("plate.mark")
    }
}

/// A harbour mark on the plate's row, engraved with the words, 13 pt growing
/// with the caps to 18. The row's words carry its meaning for VoiceOver.
extension HarbourIcon {
    /// The engraved mark for what a plate row's side counts.
    init(_ mark: HarbourText.PlateRow.Mark) {
        switch mark {
        case .anchor: self = .anchor
        case .headingIn: self = .headingIn
        }
    }
}

private struct PlateMark: View {
    let icon: HarbourIcon
    @ScaledMetric(relativeTo: .caption2) private var size: CGFloat = 13

    var body: some View {
        HarbourGlyph(icon: icon, size: min(18, size))
    }
}

/// The engraved hairline over the plate's harbour row. In the demo a small
/// "DEMO" cartouche sits on it, breaking the line, at no height or width to
/// the row (its words overhang the hairline's own height).
private struct HarbourHairline: View {
    var demo: Bool

    var body: some View {
        HStack(spacing: 6) {
            Rectangle().frame(height: 0.8)
            if demo {
                Text(HarbourText.demo)
                    .capsLabel(.caption2)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .overlay(RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(lineWidth: 0.8))
                    .fixedSize()
                    .frame(height: 0.8)
                Rectangle().frame(height: 0.8)
            }
        }
        .engraved()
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

    /// The plate's small row as one element, so VoiceOver reads its words in
    /// one stop, with the mark before them (hidden from VoiceOver) inside
    /// it. Left on its own, the mark was a 9.5 by 12.7 pt node that the
    /// audit failed as too small to hit and unlabelled (run 50274972688),
    /// though it's no control; the harbour row's and the lip's marks, inside
    /// elements of their own, never were. The identifier is the UI tests'.
    func plateRow() -> some View {
        accessibilityElement(children: .combine)
            .accessibilityIdentifier("plate.row")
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
