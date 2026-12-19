import SwiftUI
import BinnacleCore

// Settings → Harbour (docs/social.md, "Where it lives"): before joining, one
// section with Join, How the harbour works and the labelled Demo harbour
// switch; once joined (or with the demo on), your name for new crew, the
// callsign, the crew, Seen by, Go dark now, Report a problem, How the harbour
// works, the Demo switch and Leave. Settings' own controls (system pickers and
// toggles) as the rest of Settings; the board's brass is for the harbour sheet.
// Every word is `HarbourText`'s.

/// The harbour's sections, first in Settings (Claude's default; the owner
/// can move them). Nothing without a harbour in the environment.
struct HarbourSettingsSections: View {
    @Environment(HarbourModel.self) private var harbour: HarbourModel?

    var body: some View {
        if let harbour {
            HarbourSettingsContent(harbour: harbour)
        }
    }
}

private struct HarbourSettingsContent: View {
    let harbour: HarbourModel
    @Environment(\.dismiss) private var dismiss
    @State private var confirmLeave = false
    /// Why the Demo harbour switch stayed off, if it did (`HarbourText.demoNeedsDark`).
    @State private var demoRefused: String?

    var body: some View {
        if harbour.isActive {
            joined
        } else {
            beforeJoining
        }
    }

    // MARK: Before joining

    @ViewBuilder private var beforeJoining: some View {
        Section {
            joinRow
            howRow
            demoRow
        } header: {
            HarbourMenu.header(HarbourText.harbour)
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                if harbour.leavePending { Text(HarbourText.leavePending) }
                Text(HarbourText.joinFooter)
                if !HarbourEndpoint.isOpen { Text(HarbourText.notOpenYetJoin) }
            }
            .typeface(.menuFooter)
        }
        // Joined under older terms: behind the join card again, and still able to leave.
        if harbour.joinedEarlier { leaveSection }
    }

    /// Closes Settings and raises the join card over the compass.
    private var joinRow: some View {
        Button {
            harbour.joinCardUp = true
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Text(HarbourText.join).foregroundStyle(Palette.brassLight)
                Spacer(minLength: 0)
                LanternMark(lit: false, size: 22)
            }
            .contentShape(Rectangle())
        }
        .listRowBackground(HarbourMenu.rowBackground)
    }

    private var howRow: some View {
        NavigationLink {
            HarbourHowItWorks()
        } label: {
            Text(HarbourText.howItWorks).foregroundStyle(Palette.ivory)
        }
        .listRowBackground(HarbourMenu.rowBackground)
    }

    /// For this run only, never saved (Claude's default). While you're
    /// showing it stays off, and says why under it.
    private var demoRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(HarbourText.demoHarbour, isOn: Binding(get: { harbour.isDemo }, set: { on in
                demoRefused = harbour.setDemo(on)
                if let demoRefused { Announcer.say(demoRefused) }
            }))
            if let demoRefused, harbour.isShowing {
                Text(demoRefused)
                    .typeface(.menuNote)
                    .foregroundStyle(Palette.brassLight)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .listRowBackground(HarbourMenu.rowBackground)
    }

    // MARK: Joined, or the demo

    @ViewBuilder private var joined: some View {
        Section {
            // The Settings demo is on before joining: Join stays in reach.
            if !harbour.isJoined, LaunchOptions.harbour == nil { joinRow }
            NavigationLink {
                HarbourNameEditor(editing: .yours)
            } label: {
                LabeledContent(HarbourText.yourName, value: harbour.offeredName ?? "")
            }
            .listRowBackground(HarbourMenu.rowBackground)
            Picker(HarbourText.callsign, selection: Binding(get: { harbour.callsignSetting }, set: { harbour.setCallsignSetting($0) })) {
                ForEach(CallsignSetting.allCases, id: \.self) { Text(HarbourText.callsignSetting($0)).tag($0) }
            }
            .formPicker()
            .listRowBackground(HarbourMenu.rowBackground)
            if harbour.callsignSetting != .off {
                if let callsign = harbour.callsign {
                    Text(HarbourText.tonight(callsign))
                        .foregroundStyle(Palette.mist)
                        .listRowBackground(HarbourMenu.rowBackground)
                }
                Button(HarbourText.newCallsign) { harbour.newCallsign() }
                    .foregroundStyle(Palette.brassLight)
                    .listRowBackground(HarbourMenu.rowBackground)
            }
            NavigationLink {
                HarbourCrewList()
            } label: {
                LabeledContent(HarbourText.crew, value: "\(harbour.crewRows.count)")
            }
            .listRowBackground(HarbourMenu.rowBackground)
            Picker(HarbourText.seenBy, selection: Binding(get: { harbour.seenBy }, set: { harbour.setSeenBy($0) })) {
                ForEach(SeenBy.allCases, id: \.self) { Text(HarbourText.seenBy($0)).tag($0) }
            }
            .formPicker()
            .listRowBackground(HarbourMenu.rowBackground)
        } header: {
            HarbourMenu.header(HarbourText.harbour, demo: harbour.isDemo)
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text(HarbourText.callsignNote)
                if harbour.callsignSetting == .kept { Text(HarbourText.callsignKeptNote) }
            }
            .typeface(.menuFooter)
        }

        Section {
            Button {
                harbour.goDark()
            } label: {
                HStack(spacing: 12) {
                    Text(HarbourText.goDarkNow)
                    Spacer(minLength: 0)
                    LanternMark(lit: harbour.isShowing, size: 22)
                }
                .contentShape(Rectangle())
            }
            // Quiet while you're dark already: its own colour would hide that it's off.
            .foregroundStyle(harbour.isShowing ? Palette.ivory : Palette.seaGrey)
            .disabled(!harbour.isShowing)
            .listRowBackground(HarbourMenu.rowBackground)
        } footer: {
            Text(HarbourText.goDarkFooter).typeface(.menuFooter)
        }

        Section {
            NavigationLink {
                HarbourReportView(category: .safety)
            } label: {
                Text(HarbourText.reportProblem).foregroundStyle(Palette.ivory)
            }
            .listRowBackground(HarbourMenu.rowBackground)
            howRow
            demoRow
        } footer: {
            Text(HarbourText.reportsFooter).typeface(.menuFooter)
        }

        if harbour.isJoined || harbour.joinedEarlier { leaveSection }
    }

    private var leaveSection: some View {
        Section {
            Button(HarbourText.leave) { confirmLeave = true }
                .foregroundStyle(Palette.signalText)
                .listRowBackground(HarbourMenu.rowBackground)
                .confirmationDialog(HarbourText.leaveConfirm, isPresented: $confirmLeave, titleVisibility: .visible) {
                    Button(HarbourText.leaveButton, role: .destructive) { harbour.leave() }
                    Button(HarbourText.stay, role: .cancel) {}
                } message: {
                    EmptyView()
                }
        } footer: {
            Text(HarbourText.leaveFooter).typeface(.menuFooter)
        }
    }
}

/// The menus' shared dress for the harbour: Settings' row colour and its
/// engraved brass caps headers, with DEMO at the right in the demo.
@MainActor
enum HarbourMenu {
    static var rowBackground: some View { Palette.navyLift.opacity(0.7) }

    static func header(_ text: String, demo: Bool = false, trailing: String? = nil) -> some View {
        HStack {
            Text(text).accessibilityIdentifier(CapsLabel.identifier)
            Spacer(minLength: 8)
            if let trailing { Text(trailing).monospacedDigit().accessibilityIdentifier(CapsLabel.identifier) }
            if demo { Text(HarbourText.demo).foregroundStyle(Palette.brassLight) }
        }
        .capsLabel(.caption)
        .foregroundStyle(Palette.brass)
    }
}

// MARK: - Names

/// Your name for new crew, or your label for a friend: one field, checked
/// with `HarbourName.clean` (1 to 20 letters, spaces, hyphens, apostrophes).
struct HarbourNameEditor: View {
    enum Editing: Hashable {
        case yours
        case crew(UUID)
    }

    let editing: Editing
    @Environment(HarbourModel.self) private var harbour: HarbourModel?
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var refused = false
    @State private var loaded = false

    private var title: String {
        editing == .yours ? HarbourText.yourName : HarbourText.theirName
    }

    var body: some View {
        Form {
            Section {
                TextField(title, text: $text)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .foregroundStyle(Palette.ivory)
                    .listRowBackground(HarbourMenu.rowBackground)
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(HarbourText.nameRule)
                        .foregroundStyle(refused ? Palette.signalText : Palette.seaGrey)
                    if editing == .yours { Text(HarbourText.yourNameFooter) }
                }
                .typeface(.menuFooter)
            }
        }
        .typeface(.menuBody)
        .scrollContentBackground(.hidden)
        .background(LitWool())
        .navigationTitle(title)
        .typesetTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Palette.navyDeep, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(HarbourText.save) { save() }
            }
        }
        .onAppear {
            guard !loaded, let harbour else { return }
            loaded = true
            switch editing {
            case .yours: text = harbour.offeredName ?? ""
            case .crew(let id): text = harbour.crewRows.first { $0.id == id }?.label ?? ""
            }
        }
    }

    private func save() {
        guard let harbour else { return }
        let took: Bool
        switch editing {
        case .yours: took = harbour.setOfferedName(text)
        case .crew(let id): took = harbour.relabel(id, to: text)
        }
        refused = !took
        if took { dismiss() }
    }
}

// MARK: - Crew

/// The crew, newest first, each with your label, their callsign if they have
/// one, and "aboard since". Tap to relabel (Claude's default); Remove (the
/// block: quiet, and they aren't told) and Report by swipe, by a long press,
/// or as VoiceOver actions.
struct HarbourCrewList: View {
    @Environment(HarbourModel.self) private var harbour: HarbourModel?
    @State private var removing: HarbourModel.CrewRow?
    @State private var reporting = false

    var body: some View {
        Form {
            if let harbour {
                Section {
                    if harbour.crewRows.isEmpty {
                        Text(HarbourText.noCrewYet)
                            .foregroundStyle(Palette.mist)
                            .listRowBackground(HarbourMenu.rowBackground)
                    }
                    ForEach(harbour.crewRows) { row in
                        crewRow(row, harbour: harbour)
                    }
                } header: {
                    HarbourMenu.header(HarbourText.yourCrew, demo: harbour.isDemo, trailing: "\(harbour.crewRows.count)")
                } footer: {
                    Text(HarbourText.crewFooter).typeface(.menuFooter)
                }
            }
        }
        .typeface(.menuBody)
        .scrollContentBackground(.hidden)
        .background(LitWool())
        .navigationTitle(HarbourText.crew)
        .typesetTitle(HarbourText.crew)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Palette.navyDeep, for: .navigationBar)
        .navigationDestination(isPresented: $reporting) { HarbourReportView(category: .crew) }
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

    private func crewRow(_ row: HarbourModel.CrewRow, harbour: HarbourModel) -> some View {
        NavigationLink {
            HarbourNameEditor(editing: .crew(row.id))
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(row.label).foregroundStyle(Palette.ivory)
                    if let callsign = row.callsign {
                        Text(callsign.text).capsLabel(.caption2).accessibilityIdentifier(CapsLabel.identifier).foregroundStyle(Palette.brass)
                    }
                }
                Text(HarbourText.aboardSince(row.aboardSince.formatted(.dateTime.day().month(.abbreviated))))
                    .typeface(.menuNote)
                    .foregroundStyle(Palette.seaGrey)
            }
        }
        .listRowBackground(HarbourMenu.rowBackground)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(HarbourText.removeFromCrew, role: .destructive) { removing = row }
            Button(HarbourText.report) { reporting = true }
        }
        .contextMenu {
            Button(HarbourText.removeFromCrew, role: .destructive) { removing = row }
            Button(HarbourText.report) { reporting = true }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: Text(HarbourText.removeFromCrew)) { removing = row }
        .accessibilityAction(named: Text(HarbourText.report)) { reporting = true }
    }
}

// MARK: - Report a problem

/// Reaches a person (`POST /v1/report`). A category, what happened and a
/// reply address, both optional. While the harbour isn't open, or in the
/// demo, it says so and sends nothing.
struct HarbourReportView: View {
    @Environment(HarbourModel.self) private var harbour: HarbourModel?
    @State private var category: HarbourAPI.ReportCategory
    @State private var text = ""
    @State private var reply = ""
    @State private var sending = false
    @State private var outcome: String?

    init(category: HarbourAPI.ReportCategory) {
        _category = State(initialValue: category)
    }

    /// Why it can't send, if it can't.
    private var cannotSend: String? {
        guard let harbour else { return HarbourText.notOpenYet }
        if harbour.isDemo { return HarbourText.demoSendsNothing }
        if !harbour.canTalk { return harbour.refusal ?? HarbourText.notOpenYet }
        return nil
    }

    var body: some View {
        Form {
            Section {
                Picker(HarbourText.reportAbout, selection: $category) {
                    ForEach(HarbourAPI.ReportCategory.allCases, id: \.self) { Text(HarbourText.reportCategory($0)).tag($0) }
                }
                .formPicker()
                .listRowBackground(HarbourMenu.rowBackground)
            }
            Section {
                TextField(HarbourText.reportPrompt, text: $text, axis: .vertical)
                    .lineLimit(4...10)
                    .listRowBackground(HarbourMenu.rowBackground)
                TextField(HarbourText.replyAddress, text: $reply)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .listRowBackground(HarbourMenu.rowBackground)
            }
            Section {
                Button(HarbourText.send) { send() }
                    .buttonStyle(BrassButtonStyle())
                    .disabled(cannotSend != nil || sending || outcome == HarbourText.reportSent)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            } footer: {
                if let line = outcome ?? cannotSend {
                    Text(line)
                        .typeface(.menuFooter)
                        .foregroundStyle(outcome == HarbourText.reportSent ? Palette.brassLight : Palette.seaGrey)
                        .padding(.top, 8)
                }
            }
        }
        .typeface(.menuBody)
        .scrollContentBackground(.hidden)
        .background(LitWool())
        .navigationTitle(HarbourText.reportProblem)
        .typesetTitle(HarbourText.reportProblem)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Palette.navyDeep, for: .navigationBar)
    }

    private func send() {
        guard let harbour, cannotSend == nil, !sending else { return }
        sending = true
        let category = category, text = text
        let reply = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        Task {
            let sent = await harbour.sendReport(category: category, text: text, replyTo: reply.isEmpty ? nil : reply)
            sending = false
            outcome = sent ? HarbourText.reportSent : harbour.line(for: .noWord)
            Announcer.say(outcome ?? "")
        }
    }
}

// MARK: - How the harbour works

/// The harbour in plain words, on the wool in the serif.
struct HarbourHowItWorks: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(HarbourText.howParagraphs, id: \.self) { paragraph in
                    Text(paragraph)
                        .typeface(.serif(.body))
                        .foregroundStyle(Palette.mist)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 20)
        }
        .background(LitWool())
        .navigationTitle(HarbourText.howItWorks)
        .typesetTitle(HarbourText.howItWorks)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Palette.navyDeep, for: .navigationBar)
    }
}
