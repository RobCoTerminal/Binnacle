import SwiftUI
import BinnacleCore

/// The wax breaks and the pin turns over into the light.
struct AwardView: View {
    let badges: [EarnedBadge]
    let serial: Int

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0
    @State private var opened = false
    @State private var shareImage: Image?
    @State private var haptics: Haptics?

    @ScaledMetric(relativeTo: .largeTitle) private var titleSize: CGFloat = 34
    @Environment(\.dynamicTypeSize) private var typeSize

    private var badge: EarnedBadge? {
        badges.indices.contains(index) ? badges[index] : badges.last
    }

    var body: some View {
        if let badge {
            award(badge)
        }
    }

    private func award(_ badge: EarnedBadge) -> some View {
        let definition = BadgeCatalog.definition(badge.id)
        let buttons = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
        // Scrolls only when large text makes it taller than the screen.
        return GeometryReader { proxy in
            ScrollView {
                content(badge, definition, buttons)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(WoolBackground())
        .presentationBackground(Palette.navyDeep)
        .task(id: index) { await reveal() }
    }

    private func content(_ badge: EarnedBadge, _ definition: BadgeDefinition, _ buttons: AnyLayout) -> some View {
        VStack(spacing: 20) {
            Spacer(minLength: 24)
            Text(definition.isSealed ? "Sealed orders opened" : "Pin awarded")
                .capsLabel(.caption)
                .foregroundStyle(Palette.brass)

            ZStack {
                WaxSeal(size: 150)
                    .scaleEffect(opened ? 1.5 : 1)
                    .rotationEffect(.degrees(opened ? 14 : 0))
                    .opacity(opened ? 0 : 1)
                PinView(badge: badge.id, size: 190)
                    .scaleEffect(opened ? 1 : 0.45)
                    .rotation3DEffect(.degrees(opened || reduceMotion ? 0 : -80), axis: (x: 0, y: 1, z: 0))
                    .opacity(opened ? 1 : 0)
            }
            .frame(height: 230)
            .accessibilityHidden(true)

            Text(definition.title)
                .font(.system(size: titleSize, weight: .semibold, design: .serif))
                .foregroundStyle(Palette.ivory)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            Text(definition.citation)
                .font(.system(.title3, design: .serif))
                .italic()
                .foregroundStyle(Palette.mist)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Text("Awarded at \(badge.pubName)")
                .capsLabel(.caption2)
                .foregroundStyle(Palette.seaGrey)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            Spacer(minLength: 24)

            buttons {
                if let shareImage {
                    ShareLink(item: shareImage, preview: SharePreview(definition.title, image: shareImage)) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(GhostButtonStyle())
                }
                Button(index + 1 < badges.count ? "Next pin" : "Stow in the logbook") { advance() }
                    .buttonStyle(BrassButtonStyle())
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
    }

    private func reveal() async {
        opened = false
        guard let badge else { return }
        shareImage = ShareCards.pin(badge, serial: serial)
        if haptics == nil { haptics = Haptics() }
        try? await Task.sleep(for: .milliseconds(450))
        withAnimation(reduceMotion ? .easeInOut(duration: 0.3) : .spring(response: 0.8, dampingFraction: 0.72)) {
            opened = true
        }
        haptics?.seal()
    }

    private func advance() {
        if index + 1 < badges.count {
            index += 1
        } else {
            dismiss()
        }
    }
}
