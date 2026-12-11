import SwiftUI
import BinnacleCore

struct LogbookView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var inspecting: BadgeID?
    @State private var sharing: Keepsake?
    @State private var showPapers = false
    @ScaledMetric(relativeTo: .largeTitle) private var rankTitleSize: CGFloat = 32
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 40) {
                    rankSection
                    pinsSection
                    logSection
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .background(LitWool())
            .navigationTitle("Logbook")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Palette.navyDeep, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { sharing = .serviceRecord } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("Share service record")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.fontWeight(.semibold)
                }
            }
            .sheet(item: $inspecting) { badge in
                PinDetailView(badge: badge, earned: model.earned[badge], record: ServiceRecord(model: model))
                    .presentationDetents([.medium, .large])
                    .presentationBackground(Palette.navyDeep)
            }
            .sheet(item: $sharing) { keepsake in
                KeepsakeSheet(keepsake: keepsake, record: ServiceRecord(model: model))
            }
            .sheet(isPresented: $showPapers) {
                if let promotion = model.currentPromotion {
                    PapersSheet(promotion: promotion, record: ServiceRecord(model: model))
                        .presentationBackground(Palette.navyDeep)
                }
            }
        }
        .tint(Palette.brassLight)
    }

    // MARK: Rank

    private var rankSection: some View {
        let progress = model.rankProgress
        return VStack(spacing: 14) {
            // The insignia opens the current rank's paper; Landsman has none.
            if model.currentPromotion != nil {
                Button { showPapers = true } label: {
                    LitRankInsignia(tier: progress.current.tier, size: 68)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(KeepsakeCopy.showPapers(progress.current))
            } else {
                LitRankInsignia(tier: progress.current.tier, size: 68)
            }
            Text(progress.current.title)
                .font(.system(size: rankTitleSize, weight: .semibold, design: .serif))
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.ivory)
            Text(progressLine(progress))
                .font(.system(.subheadline, design: .serif))
                .italic()
                .foregroundStyle(Palette.mist)
            RankGauge(fraction: progress.fraction)
                .padding(.horizontal, 48)
                .padding(.top, 2)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 34) { stats }
                VStack(spacing: 14) { stats }
            }
            .padding(.top, 10)
            if !model.earned.isEmpty {
                LitRibbonRack(badges: model.earnedInOrder.map(\.id))
                    .padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func progressLine(_ progress: (current: Rank, next: Rank?, fraction: Double)) -> String {
        guard let next = progress.next else { return "The top of the ladder." }
        let remaining = next.threshold - model.logbook.distinctPubCount
        if progress.current.tier == 0 { return "Your first pub makes you \(next.title)." }
        return "\(remaining) more \(remaining == 1 ? "pub" : "pubs") to \(next.title)"
    }

    @ViewBuilder private var stats: some View {
        stat(model.logbook.distinctPubCount, "pub", "pubs")
        stat(model.countriesVisited, "country", "countries")
        stat(model.earned.count, "pin", "pins")
    }

    private func stat(_ value: Int, _ singular: String, _ plural: String) -> some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.system(.title2, design: .serif, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Palette.brassLight)
            Text(value == 1 ? singular : plural)
                .capsLabel(.caption2)
                .foregroundStyle(Palette.seaGrey)
                .fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Pins

    private var pinsSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            SectionTitle("Pins")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: typeSize.isAccessibilitySize ? 2 : 3), spacing: 24) {
                ForEach(BadgeCatalog.all) { definition in
                    Button { inspecting = definition.id } label: {
                        PinCell(definition: definition, earned: model.earned[definition.id])
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: Log

    private var logSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            SectionTitle("The log")
            if model.logbook.entries.isEmpty {
                Text("Empty so far. Follow the needle.")
                    .font(.system(.body, design: .serif))
                    .italic()
                    .foregroundStyle(Palette.seaGrey)
            } else {
                let counted = Set(model.logbook.countedEntries.map(\.id))
                ForEach(model.logbook.nights) { night in
                    VStack(alignment: .leading, spacing: 12) {
                        Text(Self.nightTitle(night.id))
                            .capsLabel(.caption2)
                            .foregroundStyle(Palette.brass)
                        ForEach(night.entries) { entry in
                            LogRow(entry: entry, counts: counted.contains(entry.id))
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Palette.navyLift.opacity(0.55))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Palette.brass.opacity(0.18), lineWidth: 0.8))
                    )
                }
                Text("Only evening visits count, and no more than two pubs a night.")
                    .font(.footnote)
                    .foregroundStyle(Palette.seaGrey)
            }
        }
    }

    private static let keyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func nightTitle(_ key: String) -> String {
        guard let date = keyFormatter.date(from: key) else { return key }
        return date.formatted(.dateTime.weekday(.wide).day().month(.wide).year())
    }
}

private struct PinCell: View {
    let definition: BadgeDefinition
    let earned: EarnedBadge?

    var body: some View {
        VStack(spacing: 10) {
            // A tray of pins in a case: earned pins struck, sealed orders
            // under wax, the rest an empty place pressed into the wool.
            ZStack {
                if earned != nil {
                    LitPin(badge: definition.id, size: 76)
                } else if definition.isSealed {
                    RoomLit { WaxSeal(size: 62, light: $0) }
                } else {
                    RoomLit { EmptyPinPlace(badge: definition.id, size: 76, light: $0) }
                }
            }
            .frame(height: 80)
            Text(earned != nil || !definition.isSealed ? definition.title : "Sealed orders")
                .font(.system(.caption, design: .serif, weight: earned != nil ? .semibold : .regular))
                .foregroundStyle(earned != nil ? Palette.ivory : Palette.seaGrey)
                .multilineTextAlignment(.center)
                .lineLimit(2, reservesSpace: true)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        if earned != nil { return "\(definition.title), earned" }
        return definition.isSealed ? "Sealed orders, not yet earned" : "\(definition.title), not yet earned"
    }
}

private struct LogRow: View {
    let entry: LogEntry
    let counts: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.pubName)
                    .font(.system(.body, design: .serif, weight: .semibold))
                    .foregroundStyle(counts ? Palette.ivory : Palette.mist.opacity(0.7))
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(Palette.seaGrey)
            }
            Spacer()
            if !counts {
                Text("Not counted")
                    .capsLabel(.caption2)
                    .foregroundStyle(Palette.seaGrey)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        style.timeZone = entry.timeZone
        return [entry.locality, entry.date.formatted(style)].compactMap { $0 }.joined(separator: " · ")
    }
}

struct PinDetailView: View {
    let badge: BadgeID
    let earned: EarnedBadge?
    let record: ServiceRecord
    @State private var sharing: Keepsake?
    @ScaledMetric(relativeTo: .title) private var titleSize: CGFloat = 28

    var body: some View {
        let definition = BadgeCatalog.definition(badge)
        let revealed = earned != nil || !definition.isSealed
        VStack(spacing: 18) {
            Group {
                if earned != nil {
                    LitPin(badge: badge, size: 150)
                } else if definition.isSealed {
                    RoomLit { WaxSeal(size: 120, light: $0) }
                } else {
                    RoomLit { EmptyPinPlace(badge: badge, size: 150, light: $0) }
                }
            }
            .frame(height: 160)
            .padding(.top, 34)

            Text(revealed ? definition.title : "Sealed orders")
                .font(.system(size: titleSize, weight: .semibold, design: .serif))
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.ivory)
            Text(revealed ? definition.citation : "Opened only when the pin is earned.")
                .font(.system(.body, design: .serif))
                .italic()
                .foregroundStyle(Palette.mist)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            if let earned {
                Text("Awarded \(earned.date.formatted(date: .abbreviated, time: .omitted)) at \(earned.pubName)")
                    .capsLabel(.caption2)
                    .foregroundStyle(Palette.seaGrey)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                Button { sharing = .pin(earned) } label: {
                    Label("Share pin", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(GhostButtonStyle())
                .padding(.horizontal, 60)
                .padding(.top, 6)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .background(LitWool())
        .sheet(item: $sharing) { keepsake in
            KeepsakeSheet(keepsake: keepsake, record: record)
        }
    }
}

#Preview("Logbook") {
    LogbookView()
        .environment(AppModel(demo: true))
        .preferredColorScheme(.dark)
}
