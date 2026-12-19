import SwiftUI
import BinnacleCore

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage(DefaultsKey.distanceStyle) private var distanceStyle: DistanceStyle = .nautical
    @AppStorage(DefaultsKey.haptics) private var haptics = true
    @AppStorage(DefaultsKey.placesSource) private var source: PlacesSource = .appleMaps
    @State private var apiKey = Keychain.string(for: Keychain.placesKey) ?? ""
    /// The charts in use as Settings opened (or as last surveyed from here):
    /// a new survey only if they differ when it closes, so a visit to
    /// Settings doesn't spend a Google survey.
    @State private var surveyedCharts: String?
    /// Moved on when Survey again's wait is over, so the row comes back.
    @State private var clock = Date()
    @State private var confirmStrike = false
    /// `-screen terms` opens Settings with the terms already pushed.
    @State private var showTerms = LaunchOptions.screen == "terms"

    var body: some View {
        NavigationStack {
            Form {
                // The harbour: one section before anyone joins (`HarbourSettings.swift`).
                HarbourSettingsSections()

                Section {
                    Picker("Units", selection: $distanceStyle) {
                        ForEach(DistanceStyle.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                } header: {
                    header("Distances")
                } footer: {
                    Text(unitsExample).typeface(.menuFooter)
                }

                Section {
                    Toggle("Haptics", isOn: $haptics)
                        .listRowBackground(rowBackground)
                } header: {
                    header("Feel")
                }

                Section {
                    Picker("Charts from", selection: $source) {
                        ForEach(PlacesSource.allCases) { Text($0.label).tag($0) }
                    }
                    .formPicker()
                    .listRowBackground(rowBackground)
                    if source == .googlePlaces {
                        SecureField("Google Places API key", text: $apiKey)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .listRowBackground(rowBackground)
                    }
                    surveyAgainRow
                } header: {
                    header("Charts")
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(surveyLine)
                        if let asked = model.surveyReadout.googleRequests {
                            Text(SurveyText.requests(asked))
                        }
                        Text("Apple Maps needs no setup, but it can't see ratings or opening hours. Google Places adds both. It needs your own key, restricted to this app; it's kept in the keychain.")
                    }
                    .typeface(.menuFooter)
                }

                Section {
                    Button { showTerms = true } label: {
                        HStack {
                            Text(PassageText.settingsRow)
                                .foregroundStyle(Palette.ivory)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Palette.seaGrey)
                                .accessibilityHidden(true)
                        }
                        .contentShape(Rectangle())
                    }
                    .listRowBackground(rowBackground)
                } header: {
                    header(PassageText.settingsHeader)
                } footer: {
                    Text(passageFooter).typeface(.menuFooter)
                }

                Section {
                    Text(logbookNote)
                        .typeface(.serif(.footnote))
                        .foregroundStyle(Palette.mist)
                        .listRowBackground(rowBackground)
                } header: {
                    header("The logbook")
                }

                Section {
                    Button("Strike the log", role: .destructive) { confirmStrike = true }
                        .listRowBackground(rowBackground)
                } footer: {
                    Text("Clears every entry, rank and pin. The compass keeps its number.").typeface(.menuFooter)
                }

                Section {
                    LabeledContent("Compass", value: "No. " + String(format: "%04d", model.logbook.serialNumber))
                        .listRowBackground(rowBackground)
                    LabeledContent("Version", value: version)
                        .listRowBackground(rowBackground)
                }
            }
            .typeface(.menuBody)
            .scrollContentBackground(.hidden)
            .background(LitWool())
            .navigationTitle("Settings")
            .typesetTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Palette.navyDeep, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .navigationDestination(isPresented: $showTerms) { TermsView() }
            .confirmationDialog("Strike the log?", isPresented: $confirmStrike, titleVisibility: .visible) {
                Button("Strike the log", role: .destructive) { model.strikeLog() }
            } message: {
                Text("Every entry, rank and pin goes. This can't be undone.")
            }
            .onChange(of: apiKey) {
                Keychain.set(trimmedKey, for: Keychain.placesKey)
            }
        }
        .tint(Palette.brassLight)
        // On the stack, not the form, so pushing the terms isn't closing Settings.
        .onAppear { noteSurveyedSource() }
        .onDisappear {
            if chosenCharts != surveyedCharts { model.sourceChanged() }
        }
    }

    /// Survey again: a fresh chart round you. Held back, and saying why at
    /// the trailing edge (under it at accessibility sizes): before there's a
    /// position; once Google's allowance for the night is spent (with Google
    /// still chosen here); for a minute after any survey starts; and while
    /// the charts hold the survey back.
    private var surveyAgainRow: some View {
        let waiting = model.surveyAgainAt.map { clock < $0 } ?? false
        let note: String? = if !model.hasFix {
            SurveyText.noFix
        } else if model.surveyReadout.nightSpent, chosenCharts != "apple" {
            SurveyText.nightSpent
        } else if waiting {
            model.surveyAgainHeld ? SurveyText.heldBack : SurveyText.justSurveyed
        } else {
            nil
        }
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 12))
        return Button {
            // Surveyed from whatever's chosen now: closing Settings needn't
            // survey again. If it couldn't survey, a change made here still
            // goes in when Settings closes.
            if model.surveyAgain() { noteSurveyedSource() }
        } label: {
            layout {
                Text(SurveyText.surveyAgain)
                if !stacked { Spacer(minLength: 0) }
                if let note {
                    Text(note)
                        .foregroundStyle(Palette.seaGrey)
                        .multilineTextAlignment(stacked ? .leading : .trailing)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .disabled(note != nil)
        .listRowBackground(rowBackground)
        // One element: the words at the trailing edge are its value, not more label.
        .accessibilityLabel(SurveyText.surveyAgain)
        .accessibilityHint(SurveyText.surveyAgainHint)
        .accessibilityValue(note ?? "")
        .task(id: model.surveyAgainAt) {
            // One wait, until the button works again; then the row redraws.
            if let at = model.surveyAgainAt, at > Date() {
                try? await Task.sleep(for: .seconds(at.timeIntervalSinceNow))
            }
            clock = Date()
        }
    }

    /// The footer's first line: the chart in use, read out.
    private var surveyLine: String {
        let readout = model.surveyReadout
        if let since = readout.outOfReachSince { return SurveyText.outOfReach(since: model.clockText(since)) }
        if let progress = model.surveyProgress { return SurveyText.plateSounding(done: progress.started, of: progress.of) }
        guard let surveyed = readout.surveyedAt else { return SurveyText.readoutNone }
        return SurveyText.readout(
            time: model.clockText(surveyed),
            radius: AppModel.distanceText(readout.soundRadius, style: distanceStyle),
            pubs: readout.pubs
        )
    }

    private var trimmedKey: String { apiKey.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Where the search goes, as `PubSource` reads it: Google Places with
    /// its key, or Apple Maps (also when Google is chosen with no key).
    private var chosenCharts: String {
        source == .googlePlaces && !trimmedKey.isEmpty ? "google:" + trimmedKey : "apple"
    }

    private func noteSurveyedSource() {
        surveyedCharts = chosenCharts
    }

    /// Section headers in the same engraved brass caps as the logbook's.
    private func header(_ text: String) -> some View {
        Text(text)
            .capsLabel(.caption)
            .accessibilityIdentifier(CapsLabel.identifier)
            .foregroundStyle(Palette.brass)
    }

    private var rowBackground: some View { Palette.navyLift.opacity(0.7) }

    private var unitsExample: String {
        let reading = DistanceText.reading(450, style: distanceStyle)
        return "A short walk reads as \(reading.value) \(reading.unit)."
    }

    /// The ship's rule, and when the passenger order was accepted, if it has been.
    private var passageFooter: String {
        guard let accepted = model.passengerOrderAcceptedAt else { return PassageText.settingsFooter }
        let date = accepted.formatted(.dateTime.day().month(.wide).year())
        return PassageText.settingsFooter + " " + PassageText.accepted(on: date)
    }

    /// What this build does, read out: Claude's defaults (CLAUDE.md), which
    /// the owner can change, so it says what is, never what may not be.
    private var logbookNote: String {
        "The needle points to pubs; the log never asks what you drank. Only evening visits count, and only the first two pubs of a night. There are no streaks or notifications."
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "–"
        let build = info?["CFBundleVersion"] as? String ?? "–"
        return "\(short) (\(build))"
    }
}
