import SwiftUI
import BinnacleCore

/// Terms and disclaimers: what Binnacle is and isn't, the passenger rule and
/// the legal lines. Pushed from Settings, or shown in a sheet from the
/// passenger order. Every word comes from `Terms`; while it's a draft, the
/// page says so at the top.
struct TermsView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if Terms.isDraft {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Draft")
                            .capsLabel(.caption)
                            .foregroundStyle(Palette.signalText)
                        Text(Terms.draftNote)
                            .typeface(.menuNote)
                            .foregroundStyle(Palette.seaGrey)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }

                ForEach(Terms.sections, id: \.self) { section in
                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle(section.heading)
                            .accessibilityAddTraits(.isHeader)
                        Text(section.text)
                            .typeface(.serif(.body))
                            .foregroundStyle(Palette.mist)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Text(Terms.versionLine)
                    .typeface(.menuNote)
                    .foregroundStyle(Palette.seaGrey)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 22)
            .padding(.top, 16)
            .padding(.bottom, 32)
        }
        .background(LitWool())
        .navigationTitle(PassageText.settingsRow)
        .typesetTitle(PassageText.settingsRow)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Palette.navyDeep, for: .navigationBar)
    }
}

#Preview("Terms and disclaimers") {
    NavigationStack {
        TermsView()
    }
    .environment(InstrumentDriver())
    .preferredColorScheme(.dark)
}
