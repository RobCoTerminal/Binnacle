import SwiftUI
import BinnacleCore

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage(DefaultsKey.distanceStyle) private var distanceStyle: DistanceStyle = .nautical
    @AppStorage(DefaultsKey.haptics) private var haptics = true
    @AppStorage(DefaultsKey.placesSource) private var source: PlacesSource = .appleMaps
    @State private var apiKey = Keychain.string(for: Keychain.placesKey) ?? ""
    @State private var confirmStrike = false
    /// `-screen terms` opens Settings with the terms already pushed.
    @State private var showTerms = LaunchOptions.screen == "terms"

    var body: some View {
        NavigationStack {
            Form {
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
                    Text(unitsExample)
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
                    .listRowBackground(rowBackground)
                    if source == .googlePlaces {
                        SecureField("Google Places API key", text: $apiKey)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .listRowBackground(rowBackground)
                    }
                } header: {
                    header("Charts")
                } footer: {
                    Text("Apple Maps needs no setup, but it can't see ratings or opening hours. Google Places adds both. It needs your own key, restricted to this app; it's kept in the keychain.")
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
                    Text(passageFooter)
                }

                Section {
                    Text(houseRules)
                        .font(.system(.footnote, design: .serif))
                        .foregroundStyle(Palette.mist)
                        .listRowBackground(rowBackground)
                } header: {
                    header("House rules")
                }

                Section {
                    Button("Strike the log", role: .destructive) { confirmStrike = true }
                        .listRowBackground(rowBackground)
                } footer: {
                    Text("Clears every entry, rank and pin. The compass keeps its number.")
                }

                Section {
                    LabeledContent("Compass", value: "No. " + String(format: "%04d", model.logbook.serialNumber))
                        .listRowBackground(rowBackground)
                    LabeledContent("Version", value: version)
                        .listRowBackground(rowBackground)
                }
            }
            .scrollContentBackground(.hidden)
            .background(LitWool())
            .navigationTitle("Settings")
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
            .onChange(of: source) { model.refetch() }
            .onChange(of: apiKey) {
                Keychain.set(apiKey.trimmingCharacters(in: .whitespacesAndNewlines), for: Keychain.placesKey)
            }
            .onDisappear {
                if source == .googlePlaces { model.refetch() }
            }
        }
        .tint(Palette.brassLight)
    }

    /// Section headers in the same engraved brass caps as the logbook's.
    private func header(_ text: String) -> some View {
        Text(text)
            .capsLabel(.caption)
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

    private var houseRules: String {
        "The needle points to pubs; the log never asks what you drank. Only evening visits count, and only the first two pubs of a night. There are no streaks and no reminders to go out."
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "–"
        let build = info?["CFBundleVersion"] as? String ?? "–"
        return "\(short) (\(build))"
    }
}
