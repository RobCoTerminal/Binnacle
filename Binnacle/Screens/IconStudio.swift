import SwiftUI

/// `-demo -screen icon`: the compass alone on the wool, new brass, its pointer
/// held at a fixed bearing, for CI to shoot the app icon from: the app's own
/// instrument, its Metal brass and glass, rather than a drawing of it. The
/// shot is cropped to the middle square of the screen (`scripts/screenshots.sh`,
/// the `icon-*` shots), so the compass sits in the middle of the screen at a
/// size given as a fraction of its width: `-icon whole` the whole compass
/// with the wool round it, `card` the card filling the square with the bezel
/// in its corners, `close` the rose and the cardinal points. No status bar,
/// no home indicator, nothing to tap.
struct IconStudio: View {
    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?

    /// The compass's width as a fraction of the square's side. `card` puts
    /// the bezel's outer edge past the corners of iOS's icon mask (about
    /// 0.61 of the side from the middle), so no wool shows there.
    private var scale: CGFloat {
        switch LaunchOptions.icon {
        case "card": 1.24
        case "close": 1.45
        default: 0.88
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height) * scale
            LiveCompass(isOnCourse: false, patina: 0, serial: 417)
                // The bezel's words would only show as fragments in the
                // icon's corners; the whole compass keeps them.
                .environment(\.bezelInscribed, (LaunchOptions.icon ?? "whole") == "whole")
                .frame(width: side, height: side)
                .frame(width: proxy.size.width, height: proxy.size.height)
                .allowsHitTesting(false)
        }
        .ignoresSafeArea()
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .accessibilityHidden(true)
        .onAppear {
            guard let instrument else { return }
            // As onboarding's compass: no position, the pointer at a fixed
            // bearing, still, under the launch's sky (`-sky day` in CI).
            instrument.attach(model: nil, fixedBearing: 42)
            instrument.calm = true
            instrument.patina = 0
            instrument.start()
        }
    }
}
