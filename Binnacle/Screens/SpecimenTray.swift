import SwiftUI
import BinnacleCore

/// The demo's tray of specimens (`-screen specimens`): every pin at 76 and
/// 44 pt, the seal, an empty place, the rank insignia at every tier and
/// every ribbon, in the room's light. The demo's log doesn't earn every pin, so
/// this is the only place CI shows them all. The pins, the seal and the
/// insignia's bases are the generated set (`KeepsakeArt`) beside code-drawn
/// Scapa Flow, so it's also the check that they sit together; with `-art code`
/// it shows the code-drawn stand-ins.
struct SpecimenTray: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            RoomLit { light in
                VStack(spacing: 18) {
                    heading("Pins, struck")
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 10) {
                        ForEach(BadgeCatalog.all) { definition in
                            VStack(spacing: 4) {
                                PinView(badge: definition.id, size: 76, light: light)
                                // A long name wraps onto a second line, as in
                                // the logbook's grid, rather than shrinking.
                                Text(definition.title)
                                    .typeface(.fixed(size: 11, weight: .semibold))
                                    .foregroundStyle(Palette.ivory)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2, reservesSpace: true)
                            }
                        }
                    }
                    heading("At 44 points")
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6), spacing: 8) {
                        ForEach(BadgeID.allCases) { PinView(badge: $0, size: 44, light: light) }
                    }
                    HStack(spacing: 28) {
                        specimen("Sealed orders") { WaxSeal(size: 62, light: light) }
                        specimen("Not yet earned") { EmptyPinPlace(badge: .oldHand, size: 62, light: light) }
                    }
                    heading("Rank, Landsman to Admiral")
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6), spacing: 8) {
                        ForEach(0..<12, id: \.self) { RankInsignia(tier: $0, size: 44, light: light) }
                    }
                    heading("Ribbons")
                    RibbonRack(badges: BadgeID.allCases, ribbonWidth: 40, light: light)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 20)
        }
        .scrollIndicators(.hidden)
        .background(LitWool())
        .accessibilityElement(children: .contain)
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .capsLabel(.caption2)
            .accessibilityIdentifier(CapsLabel.identifier)
            .foregroundStyle(Palette.brass)
    }

    private func specimen(_ caption: String, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(spacing: 6) {
            content()
            Text(caption)
                .typeface(.fixed(size: 11))
                .foregroundStyle(Palette.seaGrey)
        }
    }
}

#Preview("Specimens") {
    SpecimenTray()
}
