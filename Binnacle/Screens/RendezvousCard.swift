import SwiftUI
import UIKit
import BinnacleCore

/// The Rendezvous card: a pub to meet at, in the keepsakes' style. The pub's
/// name and street over the compass, its needle pointing up at the name; the
/// caps, the serial and, for a Google pub, Google Maps named at the foot.
/// Every word from `Rendezvous` in the core, which carries nothing about the
/// sender. Story or Post, as the keepsakes.
struct RendezvousCard: View {
    let rendezvous: Rendezvous
    let format: KeepsakeFormat
    var serial: Int
    var patina: Double = 0

    /// Words placed by `baseline(_:)` and pictures by `offset`, so no frame
    /// leaves the card (`KeepsakeCard`).
    var body: some View {
        let story = format == .story
        let k: (label: CGFloat, labelSize: CGFloat, words: CGFloat, nameSize: CGFloat, nameLines: Int,
                streetSize: CGFloat, compass: CGFloat, compassSize: CGFloat, credit: CGFloat, serial: CGFloat) =
            story ? (118, 10.5, 142, 34, 2, 18, 382, 196, 509, 537)
                  : (50, 9.5, 66, 30, 1, 16, 262, 150, 370, 390)
        ZStack(alignment: .top) {
            WoolBackground(fillsScreen: false)
            ChartBorder(inset: story ? 14 : 12, band: story ? 4.5 : 4, step: story ? 12 : 11)
            CardCaps(rendezvous.label, size: k.labelSize, tracking: story ? 2.6 : 2.4, colour: Palette.brass)
                .baseline(k.label)
            VStack(spacing: 0) {
                Text(rendezvous.name)
                    .typeface(.fixed(size: k.nameSize, weight: .semibold))
                    .foregroundStyle(Palette.ivory)
                    .multilineTextAlignment(.center)
                    .lineLimit(k.nameLines)
                    .minimumScaleFactor(0.6)
                if let street = rendezvous.street {
                    Text(street)
                        .typeface(.fixed(size: k.streetSize, italic: true))
                        .italic()
                        .foregroundStyle(Palette.mist)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.top, story ? 6 : 4)
                }
                if let town = rendezvous.town {
                    CardCaps(town, size: story ? 9.5 : 9, tracking: 1.8, colour: Palette.seaGrey)
                        .lineLimit(1)
                        .padding(.top, story ? 9 : 7)
                }
            }
            .frame(width: format.width - 64)
            .offset(y: k.words)
            // The needle on the pub: the card turned a little, the pointer
            // straight up at the name, as on the compass when you're facing it.
            CompassView(pose: .still(card: -32, pointer: 32), patina: patina, serial: serial, usesShaders: false)
                .frame(width: k.compassSize, height: k.compassSize)
                .offset(y: k.compass - k.compassSize / 2)
            if let credit = rendezvous.attribution {
                // Google's attribution where no logo is drawn: its words in a
                // plain sans, regular, 12 pt or more, light on the plain wool.
                Text(verbatim: credit)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(Palette.mist.opacity(0.9))
                    .baseline(k.credit)
            }
            SerialLine(rendezvous.serial, size: story ? 9 : 8.5)
                .baseline(k.serial)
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
    let serial: Int
    var patina: Double = 0

    @Environment(\.dismiss) private var dismiss
    @AppStorage(DefaultsKey.keepsakeFormat) private var savedFormat: KeepsakeFormat = .story
    @State private var format: KeepsakeFormat
    @State private var proof: UIImage?
    @State private var file: URL?

    init(pub: Pub, serial: Int, patina: Double = 0) {
        self.pub = pub
        self.serial = serial
        self.patina = patina
        let saved = KeepsakeFormat(rawValue: UserDefaults.standard.string(forKey: DefaultsKey.keepsakeFormat) ?? "") ?? .story
        _format = State(initialValue: LaunchOptions.isDemo ? (LaunchOptions.format ?? .story) : saved)
    }

    private var rendezvous: Rendezvous { Rendezvous(pub: pub, serial: serial) }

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
                    Button("Done") { dismiss() }.fontWeight(.semibold)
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
            Text(format.caption)
                .capsLabel(.caption2)
                .foregroundStyle(Palette.seaGrey)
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
        let image = Self.render(rendezvous, format: format, serial: serial, patina: patina)
        proof = image
        file = image.flatMap { ShareCards.writeFile($0, named: "Rendezvous") }
    }

    /// The card as a PNG at 3x, as the keepsakes are rendered.
    static func render(_ rendezvous: Rendezvous, format: KeepsakeFormat, serial: Int, patina: Double) -> UIImage? {
        let card = RendezvousCard(rendezvous: rendezvous, format: format, serial: serial, patina: patina)
            .environment(\.colorScheme, .dark)
            .environment(\.dynamicTypeSize, .large)
        let renderer = ImageRenderer(content: card)
        renderer.scale = KeepsakeFormat.scale
        renderer.isOpaque = true
        return renderer.uiImage
    }
}
