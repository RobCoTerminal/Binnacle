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
            VStack(spacing: 30) {
                LiveCompass(isOnCourse: false, patina: 0, serial: model.logbook.serialNumber)
                    .frame(width: 214, height: 214)
                    .padding(.top, 36)
                    .accessibilityHidden(true)

                VStack(spacing: 10) {
                    Text("Binnacle")
                        .font(.system(size: 46, weight: .semibold, design: .serif))
                        .foregroundStyle(Palette.ivory)
                    Text("A brass compass that points to the nearest pint.")
                        .font(.system(.title3, design: .serif))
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
                        .font(.system(.subheadline, design: .serif))
                        .foregroundStyle(Palette.ivory)
                }
                .tint(Palette.brass)
                .padding(.horizontal, 4)

                VStack(spacing: 14) {
                    Button("Come aboard") {
                        model.requestLocation()
                        hasOnboarded = true
                    }
                    .buttonStyle(BrassButtonStyle())
                    .disabled(!ofAge)

                    Text("Your position is used only while Binnacle is open, to take bearings and confirm arrivals. The log stays on this phone.")
                        .font(.footnote)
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
                    .font(.system(.headline, design: .serif))
                    .foregroundStyle(Palette.ivory)
                Text(text)
                    .font(.subheadline)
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
