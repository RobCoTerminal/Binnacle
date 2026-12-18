import SwiftUI

struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(DefaultsKey.hasOnboarded) private var hasOnboarded = false
    @State private var ofAge = false

    var body: some View {
        ScrollView {
            // 22 and 24 (30 and 36 before) bring Come aboard whole onto the
            // 17 Pro's screen at the default size, where run 50236439048 showed
            // only its top 21 pt. The location note sits 6 pt under it (14
            // before), so by the arithmetic the top of its first line shows at
            // the screen's edge, cut, which says there's more below. Claude's
            // defaults.
            VStack(spacing: 22) {
                LiveCompass(isOnCourse: false, patina: 0, serial: model.logbook.serialNumber)
                    .frame(width: 214, height: 214)
                    .padding(.top, 24)
                    .accessibilityHidden(true)

                VStack(spacing: 10) {
                    Text("Binnacle")
                        .typeface(.menuHeading(size: 46))
                        .foregroundStyle(Palette.ivory)
                    Text("A brass compass that points to the nearest pint.")
                        .typeface(.serif(.title3, italic: true))
                        .italic()
                        .foregroundStyle(Palette.mist)
                        .multilineTextAlignment(.center)
                }

                VStack(alignment: .leading, spacing: 20) {
                    HouseRule(
                        symbol: "location.north.line",
                        title: "One needle, one pub",
                        text: "No map and no list. The brass pointer is set to the nearest pub. Walk until it sits under the red line."
                    )
                    HouseRule(
                        symbol: "book.closed",
                        title: "A log of places",
                        text: "When you arrive, it goes in your log. The log never asks what's in the glass; a lime and soda counts the same."
                    )
                    HouseRule(
                        symbol: "seal",
                        title: "Pins for passages, not pints",
                        text: "Rank and pins come from new places and long walks. Daytime visits earn nothing, and only the first two pubs of a night count."
                    )
                }

                Toggle(isOn: $ofAge) {
                    Text("I'm of legal drinking age where I live")
                        .typeface(.serif(.subheadline))
                        .foregroundStyle(Palette.ivory)
                }
                .tint(Palette.brass)
                .padding(.horizontal, 4)

                VStack(spacing: 6) {
                    Button("Come aboard") {
                        model.requestLocation()
                        hasOnboarded = true
                    }
                    .buttonStyle(BrassButtonStyle())
                    .disabled(!ofAge)

                    Text("Binnacle works best with Precise Location on. Your position is used only while it's open, to take bearings and confirm arrivals, and the log stays on this phone.")
                        .typeface(.menuNote)
                        .foregroundStyle(Palette.seaGrey)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 36)
        }
        .scrollIndicators(.hidden)
        .onAppear {
            // A new compass, aimed at a fixed bearing until there's a pub. The card
            // swings in and settles as it would when first picked up. The compass
            // screen takes over the same driver, so leaving onboarding never stops
            // it; only going to the background does, as on the compass screen.
            guard let instrument else { return }
            instrument.attach(model: nil, fixedBearing: 34)
            instrument.calm = reduceMotion
            instrument.patina = 0
            instrument.start()
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: instrument?.start()
            case .background: instrument?.stop()
            default: break
            }
        }
        .onChange(of: reduceMotion) { _, calm in instrument?.calm = calm }
    }
}

private struct HouseRule: View {
    let symbol: String
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(Brass.glyph)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .typeface(.serif(.headline, weight: .semibold))
                    .foregroundStyle(Palette.ivory)
                Text(text)
                    .typeface(.text(.subheadline))
                    .foregroundStyle(Palette.mist.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Onboarding") {
    ZStack {
        LitWool()
        OnboardingView()
    }
    .environment(AppModel(demo: true))
    .environment(InstrumentDriver())
    .preferredColorScheme(.dark)
}
