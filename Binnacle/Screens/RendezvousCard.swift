import SwiftUI
import UIKit
import BinnacleCore

/// The Rendezvous card: a pub to meet at, in the keepsakes' sheet (the core's
/// `CardPlan.rendezvous`, drawn from CardSheet.swift's pieces). The header,
/// the pub's name in the title's style, its address on one caps line, and a
/// brass bearing from a fix under the words down to the compass, whose needle
/// stands straight up under the bezel's lubber mark toward the name. For a
/// Google pub, Google's credit sits directly under the address, above the
/// bearing's fix. The sign-off is "Binnacle" with no serial. New brass and no
/// number on the bezel: nothing on the card says whose compass it is. Every
/// word from `Rendezvous` in the core, which carries nothing about the
/// sender. Story or Post, as the keepsakes.
struct RendezvousCard: View {
    let rendezvous: Rendezvous
    let format: KeepsakeFormat
    var compassShaders = CardLayout.compassShaders

    /// Words placed by `baseline(_:)` and pictures by `offset`, so no frame
    /// leaves the card (`KeepsakeCard`).
    var body: some View {
        let plan = CardLayout.rendezvous(rendezvous, format: format)
        let pose = CardMetrics(format).rendezvousPose
        ZStack(alignment: .top) {
            CardGround(format: format, lightY: plan.lightY)
            CardLinework(plan: plan)
            if let hero = plan.hero {
                CardCompass(pose: .still(card: pose.card, pointer: pose.pointer), patina: 0, serial: nil,
                            usesShaders: compassShaders, size: hero.size)
                    .cardHero(hero)
            }
            CardWords(plan: plan)
        }
        .frame(width: format.width, height: format.height)
        .clipped()
        .environment(\.legibilityWeight, .regular)
    }
}

/// Where a Rendezvous is sent from: a long press on the plate's pub, or its
/// VoiceOver action. Story or Post, the proof (what you see is what's sent),
/// and the system share sheet with the map link in the message, so a friend
/// without Binnacle can find the pub. Only ever on the user's tap.
struct RendezvousSheet: View {
    let pub: Pub

    @Environment(\.dismiss) private var dismiss
    @AppStorage(DefaultsKey.keepsakeFormat) private var savedFormat: KeepsakeFormat = .story
    @State private var format: KeepsakeFormat
    @State private var proof: UIImage?
    @State private var file: URL?

    init(pub: Pub) {
        self.pub = pub
        let saved = KeepsakeFormat(rawValue: UserDefaults.standard.string(forKey: DefaultsKey.keepsakeFormat) ?? "") ?? .story
        _format = State(initialValue: LaunchOptions.isDemo ? (LaunchOptions.format ?? .story) : saved)
    }

    private var rendezvous: Rendezvous { Rendezvous(pub: pub) }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: 18) {
                        formatPicker
                        proofView(maxHeight: max(220, proxy.size.height - 250))
                        Text(RendezvousCopy.note)
                            .typeface(.menuNote)
                            .foregroundStyle(Palette.seaGrey)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        shareButton
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .background(LitWool())
            .navigationTitle(RendezvousCopy.label)
            .typesetTitle(RendezvousCopy.label)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Palette.navyDeep, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    SheetDoneButton { dismiss() }
                }
            }
        }
        .tint(Palette.brassLight)
        .presentationDetents([.large])
        .presentationBackground(Palette.navyDeep)
        .task(id: format.rawValue) { prepare() }
        .onChange(of: format) { _, chosen in
            if !LaunchOptions.isDemo { savedFormat = chosen }
        }
    }

    private var formatPicker: some View {
        VStack(spacing: 8) {
            Picker("Format", selection: $format) {
                ForEach(KeepsakeFormat.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            FormatCaption(format: format)
        }
        .padding(.horizontal, 20)
    }

    private func proofView(maxHeight: CGFloat) -> some View {
        let aspect = CGFloat(format.width / format.height)
        let height = min(maxHeight, 460)
        let width = height * aspect
        return ZStack {
            if let proof {
                RoomLit { light in
                    let fall = light.shadow(height: 0.01)
                    Image(uiImage: proof)
                        .resizable()
                        .aspectRatio(aspect, contentMode: .fit)
                        .proofEdge()
                        .shadow(color: .black.opacity(light.shadowOpacity), radius: 6, x: fall.width * width, y: fall.height * width)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(rendezvous.all.joined(separator: ", "))
                .accessibilityAddTraits(.isImage)
            } else {
                Color.clear
            }
        }
        .frame(width: width, height: height)
    }

    @ViewBuilder
    private var shareButton: some View {
        if let file, let proof {
            ShareLink(item: file, message: Text(rendezvous.shareText),
                      preview: SharePreview(rendezvous.name, image: Image(uiImage: proof))) {
                Text(KeepsakeCopy.share)
            }
            .buttonStyle(BrassButtonStyle())
        } else {
            Button(KeepsakeCopy.share) {}
                .buttonStyle(BrassButtonStyle())
                .disabled(true)
        }
    }

    private func prepare() {
        let image = Self.render(rendezvous, format: format)
        proof = image
        file = image.flatMap { ShareCards.writeFile($0, named: "Rendezvous") }
    }

    /// The card as a PNG at 3x, as the keepsakes are rendered. It carries no
    /// serial and no patina: nothing about the sender.
    static func render(_ rendezvous: Rendezvous, format: KeepsakeFormat) -> UIImage? {
        ShareCards.image(of: RendezvousCard(rendezvous: rendezvous, format: format))
    }
}
