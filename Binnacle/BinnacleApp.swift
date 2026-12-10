import SwiftUI

@main
struct BinnacleApp: App {
    @State private var model: AppModel

    init() {
        Preferences.register()
        _model = State(initialValue: AppModel())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .preferredColorScheme(.dark)
                .tint(Palette.brass)
        }
    }
}

struct RootView: View {
    @AppStorage(DefaultsKey.hasOnboarded) private var hasOnboarded = false

    var body: some View {
        ZStack {
            WoolBackground()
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
