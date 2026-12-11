import SwiftUI

@main
struct BinnacleApp: App {
    @State private var model: AppModel
    /// One driver for the app: the onboarding compass and the compass screen
    /// share it, so the card settles once, when it first appears.
    @State private var instrument: InstrumentDriver

    init() {
        Preferences.register()
        // The demo's `-type` pairing, for what UIKit draws; nothing without it.
        Typography.dressUIKit()
        _model = State(initialValue: AppModel())
        _instrument = State(initialValue: InstrumentDriver())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(instrument)
                .preferredColorScheme(.dark)
                .tint(Palette.brass)
        }
    }
}

struct RootView: View {
    @AppStorage(DefaultsKey.hasOnboarded) private var hasOnboarded = false

    var body: some View {
        ZStack {
            LitWool()
            if (hasOnboarded || LaunchOptions.isDemo) && LaunchOptions.screen != "onboarding" {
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
