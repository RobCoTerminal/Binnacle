import SwiftUI
import UIKit
import BinnacleCore

struct CompassScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(DefaultsKey.distanceStyle) private var distanceStyle: DistanceStyle = .nautical
    @State private var showLogbook = false
    @State private var showSettings = false

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            header
            Spacer(minLength: 6)
            CompassDial(style: distanceStyle)
                .padding(.horizontal, 26)

            statusLine
                .frame(height: 30)
                .padding(.top, 12)
            Spacer(minLength: 6)

            BearingPlate(
                search: model.search,
                access: model.access,
                target: model.target,
                index: model.targetIndex,
                count: model.bearings.count,
                style: distanceStyle,
                onPrevious: { model.cycleTarget(-1) },
                onNext: { model.cycleTarget(1) }
            )
            .padding(.horizontal, 18)

            arrivalArea
                .frame(height: 84)
                .padding(.horizontal, 22)
        }
        .sheet(isPresented: $showLogbook) {
            LogbookView().environment(model)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView().environment(model)
        }
        .sheet(item: $model.award) { award in
            AwardView(badges: award.badges, serial: model.logbook.serialNumber)
        }
        .onAppear {
            model.start()
            startInstrument()
            openRequestedScreen()
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                model.start()
                instrument?.start()
            case .background:
                model.stop()
                instrument?.stop()
            default: break
            }
        }
        .onChange(of: reduceMotion) { _, calm in instrument?.calm = calm }
        .onChange(of: model.patina) { _, patina in instrument?.patina = patina }
    }

    /// Points the shared driver at this model's pubs and starts it. Onboarding
    /// may already have it running, aimed at a fixed bearing.
    private func startInstrument() {
        guard let instrument else { return }
        instrument.attach(model: model)
        instrument.calm = reduceMotion
        instrument.patina = model.patina
        instrument.start()
    }

    /// The two floating buttons. Their glass goes on the buttons rather than
    /// inside the labels, so a press dims the label and not the glass.
    private var header: some View {
        ChromeGlassGroup {
            HStack {
                Button { showLogbook = true } label: {
                    HStack(spacing: 12) {
                        RankInsignia(tier: model.rankProgress.current.tier, size: 38)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(model.rankProgress.current.title)
                                .font(.system(.subheadline, design: .serif, weight: .semibold))
                                .foregroundStyle(Palette.ivory)
                            Text("Logbook")
                                .capsLabel(.caption2)
                                .foregroundStyle(Palette.seaGrey)
                        }
                    }
                    .padding(.leading, 5)
                    .padding(.trailing, 16)
                    .padding(.vertical, 4)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .chromeGlass(.capsule)
                .accessibilityLabel("Logbook. Rank: \(model.rankProgress.current.title)")

                Spacer()

                Button { showSettings = true } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 17))
                        .foregroundStyle(Palette.brass)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .chromeGlass(.circle)
                .accessibilityLabel("Settings")
            }
        }
        // The capsule's own leading inset keeps the insignia where it was.
        .padding(.leading, 15)
        .padding(.trailing, 20)
        .padding(.top, 6)
    }

    @ViewBuilder private var statusLine: some View {
        Group {
            if let notice = model.notice {
                Text(notice).foregroundStyle(Palette.brassLight)
            } else if model.compassNeedsSwinging {
                Text("Swing the compass: trace a figure of eight").foregroundStyle(Palette.brassLight)
            } else if model.target != nil, !model.hasCompass {
                Text("No compass fitted. North is up.").foregroundStyle(Palette.seaGrey)
            } else if model.isOnCourse {
                Text("On course").foregroundStyle(Palette.brassLight)
            } else {
                Text(" ")
            }
        }
        .capsLabel(.caption2)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 24)
        .animation(.easeInOut(duration: 0.3), value: model.notice)
        .animation(.easeInOut(duration: 0.3), value: model.isOnCourse)
    }

    @ViewBuilder private var arrivalArea: some View {
        ZStack {
            if let arrival = model.arrival {
                if model.arrivalAlreadyLogged {
                    Label("\(arrival.pub.name) is in tonight's log", systemImage: "checkmark.seal")
                        .font(.system(.subheadline, design: .serif))
                        .foregroundStyle(Palette.mist)
                        .transition(.opacity)
                } else {
                    Button { model.logArrival() } label: {
                        Label("Log arrival", systemImage: "book.closed")
                    }
                    .buttonStyle(BrassButtonStyle())
                    .disabled(model.isLogging)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .accessibilityHint("Enters \(arrival.pub.name) in your log.")
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: model.arrival?.pub.id)
    }

    private func openRequestedScreen() {
        switch LaunchOptions.screen {
        case "logbook": showLogbook = true
        case "settings": showSettings = true
        case "award": model.presentSampleAward()
        default: break
        }
    }
}

/// The live compass with its spoken summary. It's the only part of the screen
/// that reads the heading, so a new heading redraws it and not the whole screen.
private struct CompassDial: View {
    var style: DistanceStyle

    @Environment(AppModel.self) private var model

    var body: some View {
        LiveCompass(
            isOnCourse: model.isOnCourse,
            patina: model.patina,
            serial: model.logbook.serialNumber,
            onDoubleTap: { model.retakeBearing() }
        )
        .accessibilityElement()
        .accessibilityLabel(summary)
        .accessibilityHint("Double-tap to point at the nearest pub again.")
        .accessibilityAction(.default) { model.retakeBearing() }
    }

    private var summary: String {
        guard let target = model.target else { return "Compass. No pub set." }
        let reading = DistanceText.reading(target.distance, style: style)
        var text = "Pointing to \(target.pub.name), \(reading.value) \(reading.unit) away."
        if let heading = model.heading {
            let off = Geo.signedDelta(from: heading, to: target.bearing)
            if abs(off) < 7 {
                text += " Straight ahead."
            } else {
                text += " \(Int(abs(off).rounded())) degrees to your \(off > 0 ? "right" : "left")."
            }
        }
        return text
    }
}

/// The brass nameplate under the compass: the pub, how far, and whether it's open.
struct BearingPlate: View {
    let search: AppModel.SearchState
    let access: AppModel.LocationAccess
    let target: Bearing?
    let index: Int?
    let count: Int
    let style: DistanceStyle
    var onPrevious: () -> Void
    var onNext: () -> Void

    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    Text(topLeft)
                    Spacer(minLength: 12)
                    Text(topRight).monospacedDigit()
                }
                VStack(spacing: 4) {
                    Text(topLeft)
                    Text(topRight).monospacedDigit()
                }
            }
            .capsLabel(.caption2)
            .engraved()

            HStack(spacing: 4) {
                chevron("chevron.left", label: "Previous pub", action: onPrevious)
                VStack(spacing: 8) {
                    Text(title)
                        .font(.system(.title2, design: .serif, weight: .semibold))
                        .engraved()
                        .multilineTextAlignment(.center)
                        .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                        .minimumScaleFactor(0.6)
                    details
                }
                .frame(maxWidth: .infinity)
                chevron("chevron.right", label: "Next pub", action: onNext)
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 20)
        .padding(.bottom, 18)
        .background(LitPlate())
        .animation(.easeInOut(duration: 0.25), value: target?.pub.id)
    }

    private var topLeft: String {
        if access == .denied { return "No position" }
        if let index, target != nil { return "Bearing \(index + 1) of \(count)" }
        return "Binnacle"
    }

    private var topRight: String {
        guard let target else { return "" }
        return String(format: "%03.0f° true", Geo.normalize(target.bearing.rounded()))
    }

    private var title: String {
        if access == .denied { return "Location is off" }
        if let target { return target.pub.name }
        switch search {
        case .waiting, .searching: return "Taking a bearing…"
        case .ready: return "Taking a bearing…"
        case .empty: return "No pubs in range"
        case .failed: return "Charts out of reach"
        }
    }

    @ViewBuilder private var details: some View {
        if access == .denied {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .font(.system(.subheadline, design: .serif, weight: .semibold))
            .engraved()
            .underline()
        } else if let target {
            let reading = DistanceText.reading(target.distance, style: style)
            // A distance never breaks; the row stacks instead, widest layout first.
            let distance = HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(reading.value)
                    .font(.system(.title3, design: .serif, weight: .semibold))
                    .monospacedDigit()
                Text(reading.unit).capsLabel(.caption2)
            }
            .fixedSize()
            let minutes = Text("\(DistanceText.walkingMinutes(target.distance)) min")
                .font(.system(.footnote, design: .serif))
            let statusText = Text(status(of: target.pub))
                .font(.system(.footnote, design: .serif))
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    distance
                    dot
                    minutes.fixedSize()
                    dot
                    statusText.fixedSize()
                }
                VStack(spacing: 4) {
                    distance
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        minutes.fixedSize()
                        dot
                        statusText.fixedSize()
                    }
                }
                // At the largest text sizes, minutes and status wrap rather than truncate.
                VStack(spacing: 4) {
                    distance
                    minutes
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    statusText
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .engraved()
        } else {
            Text(subtitle)
                .font(.system(.footnote, design: .serif))
                .engraved()
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
    }

    private var subtitle: String {
        switch search {
        case .empty: return "Nothing open within twelve kilometres."
        case .failed(let message): return message
        default: return "Finding the nearest pint."
        }
    }

    private var dot: some View {
        Circle().fill(Palette.brassDeep.opacity(0.6)).frame(width: 3, height: 3)
    }

    private func status(of pub: Pub) -> String {
        if pub.isOpen == true {
            if let closes = pub.closesAt { return "Open till " + closes.formatted(date: .omitted, time: .shortened) }
            return "Open now"
        }
        if let rating = pub.rating { return String(format: "%.1f rated", rating) }
        return "Hours unknown"
    }

    private func chevron(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .engraved()
                .frame(width: 34, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(count > 1 && target != nil ? 1 : 0)
        .disabled(count < 2 || target == nil)
        .accessibilityLabel(label)
    }
}

#Preview("Compass screen") {
    ZStack {
        LitWool()
        CompassScreen()
    }
    .environment(AppModel(demo: true))
    .environment(InstrumentDriver())
    .preferredColorScheme(.dark)
}
