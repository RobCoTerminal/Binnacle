import SwiftUI
import BinnacleCore

/// Plain values for a share card, so it can be rendered off-screen.
struct ServiceRecord {
    var rankTitle: String
    var pubs: Int
    var countries: Int
    var pins: [BadgeID]
    var patina: Double
    var serial: Int
    var since: Date

    @MainActor
    init(model: AppModel) {
        rankTitle = model.rankProgress.current.title
        pubs = model.logbook.distinctPubCount
        countries = model.countriesVisited
        pins = model.earnedInOrder.map(\.id)
        patina = model.patina
        serial = model.logbook.serialNumber
        since = model.logbook.commissionedOn
    }
}

/// Renders the cards people share: a service record and single pins.
/// 360 × 640 points at 3× is 1080 × 1920, the size stories expect.
@MainActor
enum ShareCards {
    static func serviceRecord(_ record: ServiceRecord) -> Image? {
        render(ServiceRecordCard(record: record))
    }

    static func pin(_ badge: EarnedBadge, serial: Int) -> Image? {
        render(PinCard(badge: badge, serial: serial))
    }

    private static func render<Content: View>(_ content: Content) -> Image? {
        let renderer = ImageRenderer(content: content.environment(\.colorScheme, .dark))
        renderer.scale = 3
        guard let image = renderer.uiImage else { return nil }
        return Image(uiImage: image)
    }
}

struct ServiceRecordCard: View {
    let record: ServiceRecord

    var body: some View {
        ZStack {
            WoolBackground(fillsScreen: false)
            VStack(spacing: 0) {
                Text("Service record")
                    .font(.system(size: 11, weight: .semibold).width(.expanded))
                    .tracking(2.4)
                    .textCase(.uppercase)
                    .foregroundStyle(Palette.brass)
                    .padding(.top, 40)

                CompassView(pose: .still(card: -18, pointer: nil), patina: record.patina, serial: record.serial, usesShaders: false)
                    .frame(width: 236, height: 236)
                    .padding(.top, 30)
                    .padding(.bottom, 26)

                Text(record.rankTitle)
                    .font(.system(size: 34, weight: .semibold, design: .serif))
                    .foregroundStyle(Palette.ivory)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                HStack(spacing: 26) {
                    figure(record.pubs, record.pubs == 1 ? "pub" : "pubs")
                    figure(record.countries, record.countries == 1 ? "country" : "countries")
                    figure(record.pins.count, record.pins.count == 1 ? "pin" : "pins")
                }
                .padding(.top, 16)

                if !record.pins.isEmpty {
                    RibbonRack(badges: record.pins, ribbonWidth: 34)
                        .padding(.top, 22)
                }

                Spacer(minLength: 12)

                HStack(spacing: 14) {
                    ForEach(record.pins.prefix(5), id: \.self) { PinView(badge: $0, size: 44) }
                }
                .padding(.bottom, 22)

                Text("Binnacle No. \(String(format: "%04d", record.serial)) · since \(record.since.formatted(.dateTime.month(.wide).year()))")
                    .font(.system(size: 10, weight: .medium, design: .serif))
                    .italic()
                    .foregroundStyle(Palette.seaGrey)
                    .padding(.bottom, 30)
            }
            .padding(.horizontal, 28)
        }
        .frame(width: 360, height: 640)
    }

    private func figure(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.system(size: 22, weight: .semibold, design: .serif))
                .foregroundStyle(Palette.brassLight)
            Text(label)
                .font(.system(size: 9, weight: .semibold).width(.expanded))
                .tracking(1.4)
                .textCase(.uppercase)
                .foregroundStyle(Palette.seaGrey)
        }
    }
}

struct PinCard: View {
    let badge: EarnedBadge
    let serial: Int

    var body: some View {
        let definition = BadgeCatalog.definition(badge.id)
        ZStack {
            WoolBackground(fillsScreen: false)
            VStack(spacing: 0) {
                Text(definition.isSealed ? "Sealed orders opened" : "Pin awarded")
                    .font(.system(size: 11, weight: .semibold).width(.expanded))
                    .tracking(2.4)
                    .textCase(.uppercase)
                    .foregroundStyle(Palette.brass)
                    .padding(.top, 64)
                Spacer()
                PinView(badge: badge.id, size: 200)
                Spacer()
                Text(definition.title)
                    .font(.system(size: 36, weight: .semibold, design: .serif))
                    .foregroundStyle(Palette.ivory)
                Text(definition.citation)
                    .font(.system(size: 17, design: .serif))
                    .italic()
                    .foregroundStyle(Palette.mist)
                    .multilineTextAlignment(.center)
                    .padding(.top, 10)
                    .padding(.horizontal, 36)
                Text("Awarded at \(badge.pubName)")
                    .font(.system(size: 10, weight: .semibold).width(.expanded))
                    .tracking(1.6)
                    .textCase(.uppercase)
                    .foregroundStyle(Palette.seaGrey)
                    .padding(.top, 18)
                Spacer()
                Text("Binnacle No. \(String(format: "%04d", serial))")
                    .font(.system(size: 10, weight: .medium, design: .serif))
                    .italic()
                    .foregroundStyle(Palette.seaGrey)
                    .padding(.bottom, 30)
            }
        }
        .frame(width: 360, height: 640)
    }
}

#Preview("Service record") {
    ServiceRecordCard(record: ServiceRecord(model: AppModel(demo: true)))
}
