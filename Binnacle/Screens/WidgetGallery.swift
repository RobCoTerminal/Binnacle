import BinnacleCore
import SwiftUI
import WidgetKit

/// `-demo -screen widgets`: the Almanac's faces as the widget draws them
/// (`Shared/AlmanacFaces.swift`), for CI to shoot, since a simulator can't
/// place a widget from the command line. Leith's sky at fixed moments on
/// 17 December 2026, in Leith's time, at the iPhone 11's widget sizes
/// (Apple's table for a 414-point-wide screen) and one at the iPhone SE's.
/// `-widgets home` (the default) is the Home Screen in full colour,
/// `lock` the Lock Screen's three in its vibrant ink and Always On,
/// `tinted` the Clear and Tinted Home Screens' accented ink, the faces with
/// no position, and the SE's medium. Never seen outside the demo.
struct WidgetGallery: View {
    private static let london = TimeZone(identifier: "Europe/London")!

    /// The faces format their times in the phone's own zone, so the page
    /// sets Leith's before it draws (demo only, never saved).
    private static let inLeith: Void = { NSTimeZone.default = london }()

    private struct Moment {
        var caption: String
        var date: Date
        var position: Coordinate? = AlmanacSample.leith
        var allowed = true
    }

    private static func at(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = london
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    private let afternoon = Moment(caption: "13:00 · the afternoon", date: at(2026, 12, 17, 13, 0))
    private let twilight = Moment(caption: "16:05 · after sunset, before the lamp", date: at(2026, 12, 17, 16, 5))
    private let night = Moment(caption: "21:40 · the moon up", date: at(2026, 12, 17, 21, 40))
    private let morning = Moment(caption: "03:10 · toward morning", date: at(2026, 12, 18, 3, 10))
    /// Unst, Shetland's north, at midsummer: the sun never gets 6° down,
    /// so the lamp is never fully lit (twilight all night).
    private let simmerDim = Moment(caption: "Unst, 21 June, 23:30 · the simmer dim", date: at(2027, 6, 21, 23, 30),
                                   position: AlmanacSample.unst)
    private let unknown = Moment(caption: "21:40 · no position, allowed", date: at(2026, 12, 17, 21, 40), position: nil)
    private let notAllowed = Moment(caption: "21:40 · location off for widgets", date: at(2026, 12, 17, 21, 40),
                                    position: nil, allowed: false)

    init() { _ = Self.inLeith }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(verbatim: heading)
                    .font(WidgetType.words(12, .semibold))
                    .tracking(1.7)
                    .foregroundStyle(Palette.seaGrey)
                    .padding(.bottom, 4)
                switch LaunchOptions.widgets ?? "home" {
                case "lock": lock
                case "tinted": tinted
                default: home
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .accessibilityHidden(true)
    }

    private var heading: String {
        switch LaunchOptions.widgets ?? "home" {
        case "lock": "ALMANAC · LOCK SCREEN · LEITH"
        case "tinted": "ALMANAC · TINTED, NO POSITION, SE · LEITH"
        default: "ALMANAC · HOME SCREEN · LEITH, 17 DECEMBER"
        }
    }

    // MARK: Pages

    private var home: some View {
        VStack(alignment: .leading, spacing: 12) {
            tile(.medium, twilight)
            tile(.medium, night)
            HStack(alignment: .top, spacing: 22) {
                tile(.small, afternoon)
                tile(.small, morning)
            }
        }
    }

    private var lock: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach([twilight, night, morning, simmerDim], id: \.caption) { lockRow($0) }
            lockRow(night, alwaysOn: true)
        }
        .padding(14)
        .background(
            LinearGradient(colors: [Color(hex: 0x1B2433), Color(hex: 0x0B0F16)], startPoint: .top, endPoint: .bottom),
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
        .environment(\.widgetRenderingMode, .vibrant)
    }

    private var tinted: some View {
        VStack(alignment: .leading, spacing: 12) {
            tile(.medium, night, mode: .accented)
            HStack(alignment: .top, spacing: 22) {
                tile(.small, night, mode: .accented)
                tile(.small, notAllowed)
            }
            tile(.medium, unknown)
            tile(.medium, twilight, size: CGSize(width: 321, height: 148), extra: "iPhone SE")
        }
    }

    // MARK: Pieces

    private static let smallSide: CGFloat = 169
    private static let mediumSize = CGSize(width: 360, height: 169)

    /// A Home Screen tile: the face inside the system's 16-point margins, on
    /// the wool, or on a grey glass for the accented ink.
    private func tile(_ family: AlmanacFamily, _ moment: Moment, mode: WidgetRenderingMode = .fullColor,
                      size: CGSize? = nil, extra: String? = nil) -> some View {
        let frame = size ?? (family == .medium ? Self.mediumSize : CGSize(width: Self.smallSide, height: Self.smallSide))
        let accented = mode == .accented
        return VStack(alignment: .leading, spacing: 5) {
            AlmanacFace(page: page(moment), family: family)
                .environment(\.widgetRenderingMode, mode)
                .padding(16)
                .frame(width: frame.width, height: frame.height)
                .background(
                    accented
                        ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x5D6672), Color(hex: 0x3A414B)],
                                                       startPoint: .topLeading, endPoint: .bottomTrailing))
                        : AnyShapeStyle(Palette.navy),
                    in: RoundedRectangle(cornerRadius: 22, style: .continuous)
                )
            caption([moment.caption, accented ? "tinted" : nil, extra].compactMap { $0 }.joined(separator: " · "))
                .frame(width: frame.width, alignment: .leading)
        }
    }

    /// The Lock Screen's three for one moment: above the clock, round and oblong.
    private func lockRow(_ moment: Moment, alwaysOn: Bool = false) -> some View {
        let page = page(moment)
        return VStack(alignment: .leading, spacing: 8) {
            AlmanacFace(page: page, family: .inline)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.92))
                .frame(width: 248, height: 22, alignment: .leading)
            HStack(spacing: 14) {
                AlmanacFace(page: page, family: .circular).frame(width: 76, height: 76)
                AlmanacFace(page: page, family: .rectangular).frame(width: 160, height: 72)
            }
            caption(moment.caption + (alwaysOn ? " · Always On" : ""))
        }
        .environment(\.isLuminanceReduced, alwaysOn)
    }

    private func caption(_ text: String) -> some View {
        Text(verbatim: text)
            .font(WidgetType.words(11, .regular, italic: true))
            .foregroundStyle(Palette.seaGrey.opacity(0.8))
            .lineLimit(1)
    }

    private func page(_ moment: Moment) -> AlmanacPage {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Self.london
        return AlmanacSample.page(at: moment.date, position: moment.position, fixDate: moment.date,
                                  positionAllowed: moment.allowed, calendar: calendar)
    }
}
