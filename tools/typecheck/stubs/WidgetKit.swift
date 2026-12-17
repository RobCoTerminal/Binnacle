// WidgetKit (and the widget parts of SwiftUI it re-exports), as far as
// Binnacle's widgets use them. Signatures from developer.apple.com (iOS 26 SDK
// docs). Every file that uses these imports WidgetKit, so where Apple keeps a
// declaration in SwiftUI rather than WidgetKit, the real build still finds it.
@_exported import SwiftUI
import Foundation
import AppIntents

/// `protocol Widget`
public protocol Widget {
    associatedtype Body: WidgetConfiguration
    init()
    @MainActor @preconcurrency var body: Self.Body { get }
}

/// `protocol WidgetConfiguration`
public protocol WidgetConfiguration {}
public struct _StubWidgetConfiguration: WidgetConfiguration {}

/// `protocol WidgetBundle`
public protocol WidgetBundle {
    associatedtype Body: Widget
    init()
    @WidgetBundleBuilder @MainActor @preconcurrency var body: Self.Body { get }
}
extension WidgetBundle {
    @MainActor public static func main() {}
}
public struct _StubWidget: Widget {
    public init() {}
    public var body: _StubWidgetConfiguration { _StubWidgetConfiguration() }
}
@resultBuilder
public struct WidgetBundleBuilder {
    public static func buildBlock<each W: Widget>(_ widget: repeat each W) -> _StubWidget { _StubWidget() }
    public static func buildExpression<W: Widget>(_ widget: W) -> W { widget }
    public static func buildExpression<W: ControlWidget>(_ widget: W) -> _StubWidget { _StubWidget() }
}

/// `protocol TimelineEntry`
public protocol TimelineEntry {
    var date: Date { get }
}

/// `struct TimelineProviderContext`
public struct TimelineProviderContext {
    public var family: WidgetFamily { .systemSmall }
    public var isPreview: Bool { false }
    public var displaySize: CGSize { .zero }
}

/// `protocol TimelineProvider`
public protocol TimelineProvider {
    associatedtype Entry: TimelineEntry
    typealias Context = TimelineProviderContext
    func placeholder(in context: Self.Context) -> Self.Entry
    func getSnapshot(in context: Self.Context, completion: @escaping @Sendable (Self.Entry) -> Void)
    func getTimeline(in context: Self.Context, completion: @escaping @Sendable (Timeline<Self.Entry>) -> Void)
}

/// `struct TimelineReloadPolicy`
public struct TimelineReloadPolicy: Equatable, Sendable {
    public static let atEnd = TimelineReloadPolicy()
    public static let never = TimelineReloadPolicy()
    public static func after(_ date: Date) -> TimelineReloadPolicy { TimelineReloadPolicy() }
}

/// `struct Timeline<EntryType>` where EntryType: TimelineEntry
public struct Timeline<EntryType: TimelineEntry> {
    public let entries: [EntryType]
    public let policy: TimelineReloadPolicy
    public init(entries: [EntryType], policy: TimelineReloadPolicy) { self.entries = entries; self.policy = policy }
}
extension Timeline: Sendable where EntryType: Sendable {}

/// `enum WidgetFamily`: CaseIterable, Sendable
public enum WidgetFamily: Int, CaseIterable, Hashable, Sendable, CustomDebugStringConvertible {
    case systemSmall, systemMedium, systemLarge, systemExtraLarge, accessoryCircular, accessoryRectangular, accessoryInline
    public var debugDescription: String { "" }
}

/// `struct StaticConfiguration<Content>`: WidgetConfiguration where Content: View
public struct StaticConfiguration<Content: View>: WidgetConfiguration {
    @MainActor @preconcurrency
    public init<Provider: TimelineProvider>(kind: String, provider: Provider, @ViewBuilder content: @escaping (Provider.Entry) -> Content) {}
}

extension WidgetConfiguration {
    public func configurationDisplayName(_ displayName: LocalizedStringKey) -> some WidgetConfiguration { _StubWidgetConfiguration() }
    public func description(_ description: LocalizedStringKey) -> some WidgetConfiguration { _StubWidgetConfiguration() }
    public func supportedFamilies(_ families: [WidgetFamily]) -> some WidgetConfiguration { _StubWidgetConfiguration() }
    public func contentMarginsDisabled() -> some WidgetConfiguration { _StubWidgetConfiguration() }
    public func containerBackgroundRemovable(_ isRemovable: Bool = true) -> some WidgetConfiguration { _StubWidgetConfiguration() }
}

/// `struct WidgetRenderingMode`: Equatable, Hashable, Sendable (SwiftUI)
public struct WidgetRenderingMode: Equatable, Hashable, Sendable, CustomStringConvertible {
    public static let fullColor = WidgetRenderingMode(), accented = WidgetRenderingMode(), vibrant = WidgetRenderingMode()
    public var description: String { "" }
}

extension EnvironmentValues {
    /// SwiftUI: `var widgetRenderingMode: WidgetRenderingMode { get set }`
    public var widgetRenderingMode: WidgetRenderingMode { get { .fullColor } set {} }
    /// WidgetKit: `var widgetFamily: WidgetFamily { get }`
    public var widgetFamily: WidgetFamily { .systemSmall }
    /// SwiftUI: `var showsWidgetContainerBackground: Bool { get }`
    public var showsWidgetContainerBackground: Bool { true }
}

/// `struct ContainerBackgroundPlacement`
public struct ContainerBackgroundPlacement: Sendable {
    public static let widget = ContainerBackgroundPlacement()
}

/// `struct AccessoryWidgetBackground`: View
nonisolated public struct AccessoryWidgetBackground: _PrimitiveView { public init() {} }

/// `enum WidgetAccentedRenderingMode` (iOS 18)
public struct WidgetAccentedRenderingMode: Equatable, Hashable, Sendable {
    public static let accented = WidgetAccentedRenderingMode(), desaturated = WidgetAccentedRenderingMode()
    public static let accentedDesaturated = WidgetAccentedRenderingMode(), fullColor = WidgetAccentedRenderingMode()
}
extension Image {
    nonisolated public func widgetAccentedRenderingMode(_ renderingMode: WidgetAccentedRenderingMode?) -> Image { self }
}

extension View {
    nonisolated public func containerBackground<V: View>(for container: ContainerBackgroundPlacement, alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { _StubView() }
    nonisolated public func containerBackground<S: ShapeStyle>(_ style: S, for container: ContainerBackgroundPlacement) -> some View { _StubView() }
    nonisolated public func widgetURL(_ url: URL?) -> some View { _StubView() }
    nonisolated public func widgetAccentable(_ accentable: Bool = true) -> some View { _StubView() }
    nonisolated public func widgetLabel<Label: View>(@ViewBuilder label: () -> Label) -> some View { _StubView() }
    nonisolated public func widgetLabel(_ label: LocalizedStringKey) -> some View { _StubView() }
}

/// `class WidgetCenter`
public final class WidgetCenter: @unchecked Sendable {
    public static let shared = WidgetCenter()
    public func reloadAllTimelines() {}
    public func reloadTimelines(ofKind kind: String) {}
}

// MARK: Controls (iOS 18)

/// `protocol ControlWidget`
public protocol ControlWidget {
    associatedtype Body: ControlWidgetConfiguration
    init()
    @MainActor @preconcurrency var body: Self.Body { get }
}
/// `protocol ControlWidgetConfiguration`
public protocol ControlWidgetConfiguration {}
public struct _StubControlConfiguration: ControlWidgetConfiguration {}
/// `protocol ControlWidgetTemplate`
public protocol ControlWidgetTemplate {}
public struct _StubControlTemplate: ControlWidgetTemplate {}

/// `struct StaticControlConfiguration<Content>` where Content: ControlWidgetTemplate
public struct StaticControlConfiguration<Content: ControlWidgetTemplate>: ControlWidgetConfiguration {
    @MainActor @preconcurrency
    public init(kind: String, @ControlWidgetTemplateBuilder content: () -> Content) {}
}
@resultBuilder
public struct ControlWidgetTemplateBuilder {
    public static func buildBlock<C: ControlWidgetTemplate>(_ content: C) -> C { content }
}

/// `struct ControlWidgetButton<Content, Label, Action>`
public struct ControlWidgetButton<Label: View, Action: AppIntent>: ControlWidgetTemplate {
    /// "Creates a button template for a control that launches an app" (Action: OpenIntent)
    @MainActor @preconcurrency
    public init(action: Action, @ViewBuilder label: () -> Label) where Action: OpenIntent {}
}

extension ControlWidgetConfiguration {
    public func displayName(_ displayName: LocalizedStringResource) -> some ControlWidgetConfiguration { _StubControlConfiguration() }
    public func description(_ description: LocalizedStringResource) -> some ControlWidgetConfiguration { _StubControlConfiguration() }
}
