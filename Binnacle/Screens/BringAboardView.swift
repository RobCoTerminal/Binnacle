import SwiftUI
import UIKit
import BinnacleCore

// Bringing aboard (docs/social.md, "Where it lives"; docs/harbour-api.md,
// "Bringing aboard"). In person by default: your code, good for 5 minutes,
// scanned in Binnacle; then both phones show the same three words, and when
// they match and both people tap Bring aboard, you're crew. A link works too,
// its words read on a call. The exchange itself is `BringAboardSession`'s;
// this sheet shows it. Waiting shows as words, never a spinner.

struct BringAboardView: View {
    @Environment(HarbourModel.self) private var harbour: HarbourModel?
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var name = ""
    @State private var nameRefused = false
    @State private var scanning = false
    @State private var camera = CameraAccess.undetermined
    /// Why a code or a link couldn't be started.
    @State private var refusal: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if let harbour {
                        content(harbour)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity)
            }
            .background(LitWool())
            .navigationTitle(HarbourText.bringAboard)
            .typesetTitle(HarbourText.bringAboard)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Palette.navyDeep, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(harbour?.bringAboard?.stage.isOver == true ? HarbourText.done : HarbourText.cancel) { finish() }
                }
            }
        }
        .tint(Palette.brassLight)
        .onAppear {
            // The demo goes straight to its fixed exchange: Rona asking.
            if let harbour, harbour.isDemo, harbour.bringAboard == nil { _ = harbour.startBringAboard(link: false) }
            name = harbour?.offeredName ?? ""
        }
    }

    @ViewBuilder private func content(_ harbour: HarbourModel) -> some View {
        if let session = harbour.bringAboard {
            BringAboardExchange(session: session, offeredName: harbour.offeredName, haptics: model.haptics)
        } else if scanning {
            scanner(harbour)
        } else if harbour.offeredName == nil, harbour.canTalk {
            nameStep(harbour)
        } else {
            choose(harbour)
        }
    }

    // MARK: Your name, first

    /// No name for new crew yet: it's asked once, and offered to each friend.
    private func nameStep(_ harbour: HarbourModel) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(HarbourText.yourName)
                .capsLabel(.caption)
                .accessibilityIdentifier(CapsLabel.identifier)
                .foregroundStyle(Palette.brass)
            TextField(HarbourText.yourName, text: $name)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .typeface(.serif(.title3))
                .foregroundStyle(Palette.ivory)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Palette.navyDeep.opacity(0.6)))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Palette.brass.opacity(0.4), lineWidth: 0.8))
            Text(HarbourText.nameRule)
                .typeface(.menuNote)
                .foregroundStyle(nameRefused ? Palette.signalText : Palette.seaGrey)
            Text(HarbourText.yourNameFooter)
                .typeface(.menuNote)
                .foregroundStyle(Palette.seaGrey)
            Button(HarbourText.save) {
                nameRefused = !harbour.setOfferedName(name)
            }
            .buttonStyle(BrassButtonStyle())
            .padding(.top, 6)
        }
    }

    // MARK: Choosing how

    private func choose(_ harbour: HarbourModel) -> some View {
        let blocked = blockedLine(harbour)
        return VStack(spacing: 12) {
            LanternMark(lit: true, size: 34)
                .padding(.bottom, 4)
            Button(HarbourText.showCode) { start(link: false, harbour) }
                .buttonStyle(BrassButtonStyle())
            Button(HarbourText.scanCode) { startScanning() }
                .buttonStyle(GhostButtonStyle())
            Button(HarbourText.sendLink) { start(link: true, harbour) }
                .buttonStyle(GhostButtonStyle())
            if let line = refusal ?? blocked {
                Text(line)
                    .typeface(.menuNote)
                    .foregroundStyle(Palette.brassLight)
                    .multilineTextAlignment(.center)
                    .padding(.top, 6)
            }
        }
        .disabled(blocked != nil)
    }

    /// Why nothing can start: the harbour isn't open, or the crew is full.
    private func blockedLine(_ harbour: HarbourModel) -> String? {
        if !harbour.canTalk, !harbour.isDemo { return harbour.refusal ?? HarbourText.noWord }
        if harbour.crewIsFull { return HarbourText.crewFull }
        return nil
    }

    private func start(link: Bool, _ harbour: HarbourModel) {
        refusal = nil
        if harbour.startBringAboard(link: link) == nil {
            refusal = blockedLine(harbour) ?? HarbourText.noWord
        }
    }

    // MARK: Scanning

    private func startScanning() {
        refusal = nil
        camera = CameraAccess.now
        switch camera {
        case .granted:
            scanning = true
        case .denied:
            scanning = true
        case .undetermined:
            Task {
                let allowed = await CameraAccess.ask()
                camera = allowed ? .granted : .denied
                scanning = true
            }
        }
    }

    @ViewBuilder private func scanner(_ harbour: HarbourModel) -> some View {
        if camera == .granted {
            VStack(spacing: 14) {
                CodeScanner { text in
                    // Anything that isn't a harbour code is passed over; the camera keeps looking.
                    if harbour.scan(text) != nil { scanning = false }
                }
                .frame(height: 300)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Palette.brass.opacity(0.6), lineWidth: 0.9))
                .accessibilityLabel(HarbourText.scanCode)
                Text(HarbourText.scanHint)
                    .typeface(.serif(.subheadline))
                    .foregroundStyle(Palette.mist)
                    .multilineTextAlignment(.center)
            }
        } else {
            VStack(spacing: 14) {
                Text(HarbourText.cameraOff)
                    .typeface(.serif(.subheadline))
                    .foregroundStyle(Palette.mist)
                    .multilineTextAlignment(.center)
                Button(HarbourText.openSettings) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(GhostButtonStyle())
            }
        }
    }

    // MARK: Done

    private func finish() {
        if let session = harbour?.bringAboard, !session.stage.isOver { session.cancel() }
        harbour?.endBringAboard()
        dismiss()
    }
}

// MARK: - The exchange

/// One bring-aboard as it goes: the code (or the link), the three words to
/// compare, the name you'll keep for them, and how it ended.
private struct BringAboardExchange: View {
    @Bindable var session: BringAboardSession
    let offeredName: String?
    let haptics: Haptics
    @State private var labelRefused = false
    @State private var codeImage: UIImage?
    @State private var codeFor: String?
    @Environment(\.displayScale) private var displayScale
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The code's side, the same at every text size so it stays scannable.
    private static let codeSide: CGFloat = 216

    var body: some View {
        VStack(spacing: 18) {
            if session.role == .opener {
                if session.link { linkPanel } else { codeCard }
            }
            stagePanel
            if let problem = session.problem {
                Text(problem)
                    .typeface(.menuNote)
                    .foregroundStyle(Palette.brassLight)
                    .multilineTextAlignment(.center)
            }
        }
        .onChange(of: session.stage) { _, stage in
            if stage == .comparing, session.role == .opener, let them = session.offeredByThem {
                Announcer.say(HarbourText.asking(them))
            }
        }
    }

    // MARK: The code, in person

    /// The code on an ivory card, with whose it is and how long it's good for.
    /// Smart Invert leaves it alone.
    @ViewBuilder private var codeCard: some View {
        if session.stage == .starting || session.stage == .showing || session.stage == .comparing || session.stage == .waiting {
            VStack(spacing: 10) {
                ZStack {
                    if let codeImage {
                        Image(uiImage: codeImage)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                    }
                }
                .frame(width: Self.codeSide, height: Self.codeSide)
                .accessibilityIgnoresInvertColors(true)
                if let offeredName {
                    Text(HarbourText.codeCaption(name: offeredName, minutes: BringAboard.ttl(link: false) / 60))
                        .typeface(.serif(.subheadline))
                        .foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(18)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Palette.ivory)
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Palette.brass, lineWidth: 1.2))
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(HarbourText.showCode)
            .accessibilityValue(offeredName.map { HarbourText.codeCaption(name: $0, minutes: BringAboard.ttl(link: false) / 60) } ?? "")
            .onAppear(perform: makeCode)
            .onChange(of: session.code) { _, _ in makeCode() }
        }
    }

    /// Made once for each code.
    private func makeCode() {
        guard let code = session.code, code != codeFor else { return }
        codeFor = code
        codeImage = InviteCode.image(for: code, side: Self.codeSide, scale: displayScale)
    }

    // MARK: A link, not together

    @ViewBuilder private var linkPanel: some View {
        if let code = session.code, let url = URL(string: code), session.stage == .showing {
            VStack(spacing: 12) {
                ShareLink(item: url, preview: SharePreview(HarbourText.linkInvitation, image: url)) {
                    Text(HarbourText.sendLink)
                }
                .buttonStyle(BrassButtonStyle())
                Text(HarbourText.goodFor(minutes: BringAboard.ttl(link: true) / 60))
                    .typeface(.menuNote)
                    .foregroundStyle(Palette.seaGrey)
            }
        }
    }

    // MARK: Where it's got to

    @ViewBuilder private var stagePanel: some View {
        switch session.stage {
        case .starting:
            line(HarbourText.askingTheHarbour)
        case .showing:
            line(session.link ? HarbourText.compareWordsByLink : HarbourText.waitingForScan)
        case .comparing:
            comparing
        case .waiting:
            VStack(spacing: 12) {
                wordsView
                line(HarbourText.waitingForReply)
            }
            .panel()
        case .aboard(let name):
            VStack(spacing: 12) {
                HarbourGlyph(icon: .crew, size: 34).foregroundStyle(Palette.brassLight)
                Text(HarbourText.aboard(name))
                    .typeface(.serif(.title3, weight: .semibold))
                    .foregroundStyle(Palette.ivory)
                    .multilineTextAlignment(.center)
            }
            .panel()
        case .ended(let ending):
            line(ending).panel()
        }
    }

    /// The three words, the name you'll keep for them, and the two buttons.
    private var comparing: some View {
        VStack(spacing: 14) {
            if session.role == .opener, let them = session.offeredByThem {
                Text(HarbourText.asking(them))
                    .typeface(.serif(.title3, weight: .semibold))
                    .foregroundStyle(Palette.ivory)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
            }
            Text(session.link ? HarbourText.compareWordsByLink : HarbourText.compareWords)
                .typeface(.serif(.subheadline))
                .foregroundStyle(Palette.mist)
                .multilineTextAlignment(.center)
            wordsView
            if session.role == .opener || session.offeredByThem != nil {
                nameField
            }
            buttons
        }
        .panel()
    }

    /// "GALE · OAR · TIDE" in large spaced caps; one word to a line at the
    /// accessibility sizes. VoiceOver reads "Gale, oar, tide."
    @ViewBuilder private var wordsView: some View {
        if let words = session.words {
            Text(typeSize.isAccessibilitySize ? words.map { $0.uppercased() }.joined(separator: "\n") : PairingWords.line(words))
                .typeface(.serif(.title2, weight: .semibold))
                .tracking(3)
                .foregroundStyle(Palette.brassLight)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(PairingWords.spoken(words))
        }
    }

    /// The label you'll keep for them: the name they offered, yours to change.
    private var nameField: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Text(HarbourText.theirName)
                    .typeface(.serif(.subheadline))
                    .foregroundStyle(Palette.seaGrey)
                TextField(HarbourText.theirName, text: $session.theirName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .multilineTextAlignment(.trailing)
                    .typeface(.serif(.body))
                    .foregroundStyle(Palette.ivory)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Palette.navyDeep.opacity(0.6)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Palette.brass.opacity(0.4), lineWidth: 0.8))
            if labelRefused {
                Text(HarbourText.nameRule)
                    .typeface(.menuNote)
                    .foregroundStyle(Palette.signalText)
            }
        }
    }

    private var buttons: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10))
            : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            Button(HarbourText.notThem) { session.notThem() }
                .buttonStyle(GhostButtonStyle())
            Button(HarbourText.bringAboard) {
                labelRefused = !session.bringAboard()
            }
            .buttonStyle(BrassButtonStyle())
        }
    }

    private func line(_ words: String) -> some View {
        Text(words)
            .typeface(.serif(.subheadline))
            .foregroundStyle(Palette.mist)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private extension View {
    /// The exchange's panel: the board's cloth, a brass hairline round it.
    func panel() -> some View {
        padding(18)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Palette.navy)
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Palette.brass.opacity(0.5), lineWidth: 0.8))
            )
    }
}
