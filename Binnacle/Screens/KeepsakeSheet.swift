import SwiftUI
import UIKit
import BinnacleCore

/// Where a keepsake is shared from, and only ever on the user's tap: the
/// award sheet's Share, a pin's detail sheet, the logbook's toolbar (the
/// service record) and the paper from the logbook. Story or Post, a proof of
/// the card itself (what you see is what's sent), Name the pub for pins (off
/// each time), and the system share sheet: WhatsApp, Messages, Instagram,
/// Save Image and the rest. No caption or link goes with it.
struct KeepsakeSheet: View {
    let keepsake: Keepsake
    let record: ServiceRecord

    @Environment(\.dismiss) private var dismiss
    @AppStorage(DefaultsKey.keepsakeFormat) private var savedFormat: KeepsakeFormat = .story
    @State private var format: KeepsakeFormat
    @State private var namePub = false
    @State private var proof: UIImage?
    @State private var file: URL?

    init(keepsake: Keepsake, record: ServiceRecord) {
        self.keepsake = keepsake
        self.record = record
        // The format used last; the demo opens on Story, or on `-format`, and never saves.
        let saved = KeepsakeFormat(rawValue: UserDefaults.standard.string(forKey: DefaultsKey.keepsakeFormat) ?? "") ?? .story
        _format = State(initialValue: LaunchOptions.isDemo ? (LaunchOptions.format ?? .story) : saved)
    }

    private var lines: CardLines {
        KeepsakeCard(keepsake: keepsake, format: format, namePub: namePub, record: record).lines
    }

    private var isPin: Bool {
        if case .pin = keepsake { return true }
        return false
    }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: 18) {
                        formatPicker
                        proofView(maxHeight: max(220, proxy.size.height - (isPin ? 330 : 210)))
                        if isPin { namePubRow }
                        shareButton
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .background(LitWool())
            .navigationTitle(KeepsakeCopy.sheetTitle)
            .typesetTitle(KeepsakeCopy.sheetTitle)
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
        // Rendered again for each format and switch; the file is the proof.
        .task(id: "\(format.rawValue)-\(namePub)") { prepare() }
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
                // The card lies on the wool, its shadow cast by the room's light, as the paper's is.
                RoomLit { light in
                    let fall = light.shadow(height: 0.01)
                    Image(uiImage: proof)
                        .resizable()
                        .aspectRatio(aspect, contentMode: .fit)
                        .shadow(color: .black.opacity(light.shadowOpacity), radius: 6, x: fall.width * width, y: fall.height * width)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(lines.spoken(as: format))
                .accessibilityAddTraits(.isImage)
            } else {
                Color.clear
            }
        }
        .frame(width: width, height: height)
    }

    private var namePubRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(KeepsakeCopy.namePub, isOn: $namePub)
                .typeface(.serif(.body))
                .foregroundStyle(Palette.ivory)
                .tint(Palette.brass)
            Text(KeepsakeCopy.shareNote)
                .typeface(.menuNote)
                .foregroundStyle(Palette.seaGrey)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Palette.navyLift.opacity(0.55))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Palette.brass.opacity(0.18), lineWidth: 0.8))
        )
    }

    @ViewBuilder
    private var shareButton: some View {
        if let file, let proof {
            ShareLink(item: file, preview: SharePreview(keepsake.title, image: Image(uiImage: proof))) {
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
        let image = ShareCards.render(keepsake, format: format, namePub: namePub, record: record)
        proof = image
        file = image.flatMap { ShareCards.writeFile($0, named: keepsake.title) }
    }
}
