import SwiftUI
import BinnacleCore

// The harbour sheet (docs/social.md, "Where it lives"), from the header
// lantern: the counts at the plate's pub, your crew, and You. Its switches
// are the board's brass. A Form on the wool, like Settings; in the demo each
// section's header carries DEMO. No spinners: waiting shows as words.

struct HarbourSheet: View {
    /// Where it opens: at the top, scrolled to You (`-screen harbour-you`),
    /// or with bring aboard over it (`-screen bring-aboard`).
    enum Opening {
        case top, you, bringAboard
    }

    var opening: Opening = .top

    @Environment(HarbourModel.self) private var harbour: HarbourModel?
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var bringingAboard = false
    @State private var reportingCrew = false
    @State private var removing: HarbourModel.CrewRow?

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                Form {
                    if let harbour {
                        HarbourCountsSection(harbour: harbour)
                        crewSection(harbour)
                        HarbourYouSections(harbour: harbour)
                    }
                }
                .typeface(.menuBody)
                .scrollContentBackground(.hidden)
                .background(LitWool())
                .task {
                    guard opening == .you else { return }
                    // Once the rows are laid out.
                    try? await Task.sleep(for: .milliseconds(350))
                    proxy.scrollTo(HarbourYouSections.anchorID, anchor: .top)
                }
            }
            .navigationTitle(HarbourText.sheetTitle)
            .typesetTitle(HarbourText.sheetTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Palette.navyDeep, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(HarbourText.done) { dismiss() }
                }
            }
            .navigationDestination(isPresented: $reportingCrew) { HarbourReportView(category: .crew) }
            .confirmationDialog(removing.map { HarbourText.removeConfirm($0.label) } ?? "", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible) {
                Button(HarbourText.removeFromCrew, role: .destructive) {
                    if let removing { harbour?.remove(removing.id) }
                    removing = nil
                }
                Button(HarbourText.cancel, role: .cancel) { removing = nil }
            } message: {
                EmptyView()
            }
        }
        .tint(Palette.brassLight)
        .sheet(isPresented: $bringingAboard, onDismiss: { harbour?.endBringAboard() }) {
            BringAboardView()
                .environment(harbour)
                .environment(model)
        }
        .task {
            guard opening == .bringAboard else { return }
            // A sheet over a sheet waits for the first to finish arriving.
            try? await Task.sleep(for: .milliseconds(500))
            bringingAboard = true
        }
    }

    // MARK: Your crew

    private func crewSection(_ harbour: HarbourModel) -> some View {
        Section {
            if harbour.crewRows.isEmpty {
                Text(HarbourText.noCrewYet)
                    .foregroundStyle(Palette.mist)
                    .listRowBackground(HarbourMenu.rowBackground)
            }
            ForEach(harbour.crewRows) { row in
                HarbourCrewRow(row: row, steer: { steer(row, harbour) })
                    .listRowBackground(HarbourMenu.rowBackground)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(HarbourText.removeFromCrew, role: .destructive) { removing = row }
                        Button(HarbourText.report) { reportingCrew = true }
                    }
                    .contextMenu {
                        Button(HarbourText.removeFromCrew, role: .destructive) { removing = row }
                        Button(HarbourText.report) { reportingCrew = true }
                    }
                    .accessibilityAction(named: Text(row.steering ? HarbourText.stopSteering : HarbourText.steerFor)) { steer(row, harbour) }
                    .accessibilityAction(named: Text(HarbourText.removeFromCrew)) { removing = row }
                    .accessibilityAction(named: Text(HarbourText.report)) { reportingCrew = true }
            }
            Button(HarbourText.bringAboardMore) { bringingAboard = true }
                // Its own colour would hide that it's off while the crew is full.
                .foregroundStyle(harbour.crewIsFull ? Palette.seaGrey : Palette.brassLight)
                .disabled(harbour.crewIsFull)
                .listRowBackground(HarbourMenu.rowBackground)
        } header: {
            HarbourMenu.header(HarbourText.yourCrew, demo: harbour.isDemo, trailing: "\(harbour.crewRows.count)")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                if harbour.crewIsFull { Text(HarbourText.crewFull) }
                Text(HarbourText.crewFooter)
            }
            .typeface(.menuFooter)
        }
    }

    /// Steer for a friend's pub, or back to the nearest. Steering for one
    /// puts the sheet away, so the needle can be seen to swing (Claude's
    /// default; the owner can keep the sheet up instead).
    private func steer(_ row: HarbourModel.CrewRow, _ harbour: HarbourModel) {
        let wasSteering = row.steering
        harbour.steer(for: row)
        if !wasSteering { dismiss() }
    }
}

// MARK: - The counts

/// "At The Ship's Lantern": the rounded counts at the plate's pub, with
/// their marks; or one line when there's nothing to say. None without a pub.
private struct HarbourCountsSection: View {
    let harbour: HarbourModel
    @Environment(AppModel.self) private var model
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        if let pub = model.target?.pub, let reading = harbour.tallyReading(for: pub) {
            Section {
                rows(reading)
            } header: {
                HarbourMenu.header(HarbourText.atPub(pub.name), demo: harbour.isDemo)
            } footer: {
                Text(HarbourText.countsFooter).typeface(.menuFooter)
            }
        }
    }

    @ViewBuilder private func rows(_ reading: TallyReading) -> some View {
        switch reading {
        case .tally(let t):
            if let anchored = HarbourText.anchored(t.anchored) { row(.anchor, anchored) }
            if let heading = HarbourText.heading(t.heading) { row(.headingIn, heading) }
            if t.riding {
                HStack(alignment: .top, spacing: 14) {
                    HarbourGlyph(icon: .ridingLight, size: 22).foregroundStyle(Palette.brass)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(HarbourText.aRidingLight).foregroundStyle(Palette.ivory)
                        Text(HarbourText.ridingLightThere)
                            .typeface(.menuNote)
                            .foregroundStyle(contrast == .increased ? Palette.mist : Palette.seaGrey)
                    }
                }
                .accessibilityElement(children: .combine)
                .listRowBackground(HarbourMenu.rowBackground)
            }
            if t.isNothing { line(HarbourText.nothingToReport) }
        case .nothingToReport: line(HarbourText.nothingToReport)
        case .waiting: line(HarbourText.askingTheHarbour)
        case .noWord: line(HarbourText.noWord)
        case .uncharted: line(HarbourText.uncharted)
        case .notOpen: line(HarbourText.notOpenYet)
        }
    }

    private func row(_ icon: HarbourIcon, _ words: String) -> some View {
        HStack(spacing: 14) {
            HarbourGlyph(icon: icon, size: 22).foregroundStyle(Palette.brass)
            Text(words).foregroundStyle(Palette.ivory)
        }
        .listRowBackground(HarbourMenu.rowBackground)
    }

    private func line(_ words: String) -> some View {
        Text(words)
            .foregroundStyle(Palette.mist)
            .listRowBackground(HarbourMenu.rowBackground)
    }
}

// MARK: - A crew row

/// Your label for a friend, their callsign beside it in small caps if they
/// have one, and their state; HERE at the right for the plate's pub, or
/// Steer for (Back to the nearest while steering for it). Dark rows are
/// quieter by colour, never by opacity, so their words stay readable. One
/// VoiceOver element, with its actions on the row. Names in the menus' face,
/// as Settings' crew list sets them.
struct HarbourCrewRow: View {
    let row: HarbourModel.CrewRow
    var steer: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorSchemeContrast) private var contrast

    private var isDark: Bool {
        if case .dark = row.reading { return true }
        return false
    }

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(row.label)
                        .foregroundStyle(isDark ? Palette.mist : Palette.ivory)
                    if let callsign = row.callsign {
                        Text(callsign.text)
                            .capsLabel(.caption2)
                            .accessibilityIdentifier(CapsLabel.identifier)
                            .foregroundStyle(isDark ? (contrast == .increased ? Palette.mist : Palette.seaGrey) : Palette.brass)
                    }
                }
                Text(row.line)
                    .typeface(.menuNote)
                    .foregroundStyle(contrast == .increased ? Palette.mist : Palette.seaGrey)
            }
            if !stacked { Spacer(minLength: 0) }
            trailing
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.spoken)
    }

    @ViewBuilder private var trailing: some View {
        if row.here {
            Text(HarbourText.here)
                .capsLabel(.caption2)
                .accessibilityIdentifier(CapsLabel.identifier)
                .foregroundStyle(contrast == .increased ? Palette.mist : Palette.seaGrey)
        } else if row.pub != nil {
            Button(row.steering ? HarbourText.stopSteering : HarbourText.steerFor, action: steer)
                .buttonStyle(GhostButtonStyle(compact: true))
        }
    }
}

// MARK: - You

/// Your state on the three-position brass switch, with its standing line;
/// Seen by on the board's two-way switch; the riding light and Moving on on
/// brass toggles; tonight's callsign. While the harbour isn't open they're
/// off, and a line says so.
struct HarbourYouSections: View {
    static let anchorID = "harbour.you"

    let harbour: HarbourModel
    @Environment(AppModel.self) private var model
    @Environment(\.colorSchemeContrast) private var contrast
    /// The last refusal from a switch: why the shoe sprang back.
    @State private var refused: String?

    private var station: Int {
        switch harbour.phase.way {
        case nil: return 0
        case .underWay?: return 1
        case .anchored?: return 2
        }
    }

    private static let ways: [HarbourWay?] = [nil, .underWay, .anchored]

    var body: some View {
        Section {
            VStack(spacing: 12) {
                ThreeWaySwitchView(
                    label: HarbourText.you,
                    stations: [.init(icon: .lantern, word: HarbourText.position(nil)),
                               .init(icon: .headingIn, word: HarbourText.position(.underWay)),
                               .init(icon: .anchor, word: HarbourText.position(.anchored))],
                    selected: station,
                    haptics: model.haptics
                ) { index in
                    let line = harbour.throwSwitch(to: Self.ways[index])
                    refused = line
                    if let line { Announcer.say(line) }
                    return line == nil
                }
                // As the board's standing line: roman and ivory under Increase Contrast.
                Text(harbour.standingLine)
                    .typeface(.standingLine(italic: contrast != .increased))
                    .italic(contrast != .increased)
                    .foregroundStyle(contrast == .increased ? Palette.ivory : Palette.mist)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(lines, id: \.self) { line in
                    Text(line)
                        .typeface(.menuNote)
                        .foregroundStyle(Palette.brassLight)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 6)
            // Dark always takes, even when the harbour wants a newer build;
            // the other positions say why they don't.
            .disabled(!harbour.canChange && !harbour.isShowing)
            .listRowBackground(HarbourMenu.rowBackground)
            .id(Self.anchorID)
        } header: {
            HarbourMenu.header(HarbourText.you, demo: harbour.isDemo)
        }

        Section {
            ThrowSwitchView(
                caption: HarbourText.seenBy,
                left: .init(icon: .crew, word: HarbourText.crewOnly),
                right: .init(icon: .harbour, word: HarbourText.crewAndHarbour),
                litSide: harbour.seenBy == .crew ? .left : .right,
                shoeSide: harbour.seenBy == .crew ? .left : .right,
                value: HarbourText.seenBy(harbour.seenBy),
                hint: HarbourText.switchHint,
                inputLabels: [HarbourText.seenBy],
                snapsWhenThrownFromOutside: false,
                haptics: model.haptics,
                onSnap: { side in harbour.setSeenBy(side == .left ? .crew : .crewAndHarbour) }
            )
            .padding(.vertical, 6)
            .listRowBackground(HarbourMenu.rowBackground)
        }

        Section {
            ridingLightRow
            movingOnRow
        }

        Section {
            callsignRow
            if harbour.callsignSetting != .off {
                HStack {
                    Text(harbour.callsign.map(HarbourText.tonight) ?? HarbourText.callsign)
                        .foregroundStyle(Palette.ivory)
                    Spacer(minLength: 8)
                    Button(HarbourText.newCallsign) { harbour.newCallsign() }
                        .buttonStyle(GhostButtonStyle(compact: true))
                }
                .listRowBackground(HarbourMenu.rowBackground)
            }
        } footer: {
            VStack(alignment: .leading, spacing: 8) {
                Text(HarbourText.youFooter)
                Text(HarbourText.gettingHome)
            }
            .typeface(.menuFooter)
        }
    }

    /// Lines under the standing line: why a throw was refused, a write held
    /// by the harbour's limits, or that the harbour isn't open.
    private var lines: [String] {
        var out: [String] = []
        if let refusal = harbour.refusal { out.append(refusal) }
        if let refused, refused != harbour.refusal { out.append(refused) }
        if let held = harbour.heldLine { out.append(held) }
        return out
    }

    private var atAnchor: Bool { harbour.phase.way == .anchored }

    private var ridingLightRow: some View {
        let up = harbour.ridingLightUntil
        let state = up.map { HarbourText.ridingLightLowers(harbour.timeText($0)) }
            ?? (atAnchor ? nil : HarbourText.ridingLightAtAnchorOnly)
        return toggleRow(
            mark: AnyView(HarbourGlyph(icon: .ridingLight, size: 24).foregroundStyle(Palette.brass)),
            title: HarbourText.ridingLight,
            note: HarbourText.ridingLightNote,
            state: state,
            isOn: up != nil,
            // Lowering it always takes; raising it needs the harbour open.
            enabled: up != nil || harbour.canChange && atAnchor
        ) { on in
            let line = harbour.setRidingLight(on)
            if let line { harbour.tell(line) }
            return line == nil
        }
    }

    private var movingOnRow: some View {
        toggleRow(
            mark: AnyView(MovingOnFlag(size: 22)),
            title: HarbourText.movingOn,
            note: HarbourText.movingOnNote,
            state: nil,
            isOn: harbour.movingOnUntil != nil,
            enabled: harbour.canChange && harbour.phase != .dark
        ) { on in
            let line = harbour.setMovingOn(on)
            if let line { harbour.tell(line) }
            return line == nil
        }
    }

    /// Callsigns on or off here as in Settings: on is New each night (Kept
    /// stays a Settings choice), so a callsign can be turned on where it shows.
    private var callsignRow: some View {
        toggleRow(
            mark: AnyView(HarbourGlyph(icon: .rose, size: 22).foregroundStyle(Palette.brass)),
            title: HarbourText.callsign,
            note: HarbourText.callsignNote,
            state: nil,
            isOn: harbour.callsignSetting != .off,
            enabled: true
        ) { on in
            harbour.setCallsignSetting(on ? .newEachNight : .off)
            return true
        }
    }

    /// The notes' colour: sea grey, or mist under Increase Contrast, as the crew rows' lines.
    private var quiet: Color { contrast == .increased ? Palette.mist : Palette.seaGrey }

    private func toggleRow(mark: AnyView, title: String, note: String, state: String?, isOn: Bool, enabled: Bool,
                           onSettle: @escaping (Bool) -> Bool) -> some View {
        HStack(alignment: .center, spacing: 14) {
            mark
            VStack(alignment: .leading, spacing: 3) {
                Text(title).foregroundStyle(Palette.ivory)
                Text(note)
                    .typeface(.menuNote)
                    .foregroundStyle(quiet)
                if let state {
                    Text(state)
                        .typeface(.menuNote)
                        .foregroundStyle(isOn ? Palette.brassLight : quiet)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityHidden(true)
            BrassToggle(isOn: isOn, label: title, detail: state, hint: note, haptics: model.haptics, onSettle: onSettle)
                .disabled(!enabled)
        }
        .padding(.vertical, 4)
        .listRowBackground(HarbourMenu.rowBackground)
    }
}
