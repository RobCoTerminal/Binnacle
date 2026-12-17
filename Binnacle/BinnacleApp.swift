import SwiftUI

@main
struct BinnacleApp: App {
    @State private var model: AppModel
    /// One driver for the app: the onboarding compass and the compass screen
    /// share it, so the card settles once, when it first appears.
    @State private var instrument: InstrumentDriver
    /// The harbour: opt-in, and idle until someone joins or the demo is on.
    @State private var harbour: HarbourModel

    init() {
        Preferences.register()
        // The demo's `-type` pairing, for what UIKit draws; nothing without it.
        Typography.dressUIKit()
        if LaunchOptions.isDemo { LaunchOptions.logAccessibility() }
        let model = AppModel()
        let instrument = InstrumentDriver()
        let harbour = HarbourModel()
        // The riding light's stand view: the harbour arms the driver's
        // detector only while the light is up; the driver says when it shows.
        harbour.onStandArmed = { [weak instrument] armed in instrument?.standArmed = armed }
        instrument.onStandChanged = { [weak harbour] showing in harbour?.standViewChanged(showing) }
        harbour.attach(app: model)
        // The Take a Bearing control (Shared/TakeBearingIntent.swift).
        ControlActions.takeBearing = { [weak model] in model?.takeBearingFromControl() }
        _model = State(initialValue: model)
        _instrument = State(initialValue: instrument)
        _harbour = State(initialValue: harbour)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(instrument)
                .environment(harbour)
                .preferredColorScheme(.dark)
                .tint(Palette.brass)
                .onOpenURL { url in
                    if BinnacleLink.opensCompass(url) { model.openCompassFromLink() }
                }
        }
    }
}

struct RootView: View {
    @AppStorage(DefaultsKey.hasOnboarded) private var hasOnboarded = false

    var body: some View {
        ZStack {
            LitWool()
            if LaunchOptions.isDemo && LaunchOptions.screen == "icon" {
                IconStudio()
            } else if LaunchOptions.isDemo && LaunchOptions.screen == "widgets" {
                WidgetGallery()
            } else if (hasOnboarded || LaunchOptions.isDemo) && LaunchOptions.screen != "onboarding" {
                CompassScreen()
                    .transition(.opacity)
            } else {
                OnboardingView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.6), value: hasOnboarded)
    }
}
