import BinnacleCore
import SwiftUI
import WidgetKit

/// The Almanac: tonight's moon, drawn flat at its true phase and tilt, and
/// the evening's turns (sunset, the lamp lit at civil dusk, the moon, sunrise)
/// where you are. One widget in five sizes: above the clock, round and
/// oblong on the Lock Screen, small and medium on the Home Screen.
struct AlmanacWidget: Widget {
    static let kind = "com.example.binnacle.almanac"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: AlmanacProvider()) { entry in
            AlmanacWidgetView(entry: entry)
        }
        .configurationDisplayName("Almanac")
        .description("See tonight's moon, and when dusk falls where you are.")
        .supportedFamilies([.accessoryInline, .accessoryCircular, .accessoryRectangular, .systemSmall, .systemMedium])
    }
}

struct AlmanacEntry: TimelineEntry {
    var date: Date
    var page: AlmanacPage
}

/// One fix, the sky's events worked out once around it, and a day of entries
/// at the moments a line turns over (`AlmanacPage.entryDates`). The timeline
/// is asked for again after six hours (45 minutes when location is allowed
/// but no fix came), well inside WidgetKit's daily budget; the app also asks
/// for a reload when its location permission changes.
struct AlmanacProvider: TimelineProvider {
    static let reloadAfter: TimeInterval = 6 * 3600
    /// When location reaches the widgets but no fix came.
    static let retryAfter: TimeInterval = 45 * 60

    /// Shown redacted while the widget loads, so only its shape matters.
    func placeholder(in context: Context) -> AlmanacEntry {
        let now = Date()
        return AlmanacEntry(date: now, page: AlmanacSample.page(at: now))
    }

    /// The gallery's preview and the first look: the kept fix only, no wait.
    func getSnapshot(in context: Context, completion: @escaping @Sendable (AlmanacEntry) -> Void) {
        // WidgetKit's context isn't Sendable: read what's needed before the task.
        let isPreview = context.isPreview
        Task { @MainActor in
            let now = Date()
            let fixer = WidgetFix()
            let fix = isPreview ? fixer.keptFix(now: now) : await fixer.fix(now: now, timeout: 3)
            let page = AlmanacPage(at: now, position: fix?.coordinate, fixDate: fix?.date,
                                   positionAllowed: fixer.isAllowed && !isPreview)
            completion(AlmanacEntry(date: now, page: page))
        }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<AlmanacEntry>) -> Void) {
        Task { @MainActor in
            let now = Date()
            let fixer = WidgetFix()
            let fix = await fixer.fix(now: now)
            let allowed = fixer.isAllowed
            let events = fix.map { AlmanacPage.events(around: now, through: now.addingTimeInterval(24 * 3600), at: $0.coordinate) } ?? []
            let entries = AlmanacPage.entryDates(from: now, hours: 24, events: events).map { date in
                AlmanacEntry(date: date, page: AlmanacPage(at: date, position: fix?.coordinate, events: fix == nil ? nil : events,
                                                           fixDate: fix?.date, positionAllowed: allowed))
            }
            // Without a fix while location is allowed, try again sooner.
            let again = fix == nil && allowed ? Self.retryAfter : Self.reloadAfter
            completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(again))))
        }
    }
}

struct AlmanacWidgetView: View {
    var entry: AlmanacEntry

    @Environment(\.widgetFamily) private var family

    var body: some View {
        AlmanacFace(page: entry.page, family: AlmanacFamily(family))
            // Flat wool on the Home Screen; the Lock Screen and StandBy take
            // the background away and show the face on their own.
            .containerBackground(for: .widget) { Palette.navy }
            .widgetURL(BinnacleLink.compass)
    }
}

extension AlmanacFamily {
    init(_ family: WidgetFamily) {
        switch family {
        case .accessoryInline: self = .inline
        case .accessoryCircular: self = .circular
        case .accessoryRectangular: self = .rectangular
        case .systemMedium, .systemLarge, .systemExtraLarge: self = .medium
        default: self = .small
        }
    }
}
