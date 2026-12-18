// A SwiftUI stand-in for type-checking the app on Linux. It declares only what
// the app uses, each with the public signature Apple documents for the iOS 26
// SDK (developer.apple.com/tutorials/data/documentation/swiftui/...json, read
// December 2026): labels, generics, defaults, isolation (`@MainActor`,
// `nonisolated`), Sendable conformances and result builders. The docs now show
// some iOS 26.4/27 respellings (`@ContentBuilder`, `@export(implementation)`,
// `task(name:file:line:)`); those are written here as the iOS 26.2 SDK has them
// (`@ViewBuilder`, `@ToolbarContentBuilder`, plain `task(priority:_:)`).
// Bodies are placeholders.
@_exported import FoundationGaps
@_exported import Observation
@_exported import UIKit
// For Font(CTFont) (the share cards, 18 Dec 2026); not re-exported, as on Darwin.
import CoreText

// MARK: - View and builders

@MainActor @preconcurrency
public protocol View {
    associatedtype Body: View
    @ViewBuilder @MainActor @preconcurrency var body: Self.Body { get }
}

extension Never: View {
    public typealias Body = Never
    nonisolated public var body: Never { fatalError() }
}

/// Primitive views (body == Never), like SwiftUI's own.
public protocol _PrimitiveView: View where Body == Never {}
extension _PrimitiveView {
    nonisolated public var body: Never { fatalError() }
}

/// Stands in for the hidden concrete type behind each `some View` result.
nonisolated public struct _StubView: _PrimitiveView { public init() {} }

/// `@frozen struct EquatableView<Content>: View where Content: Equatable, Content: View`
nonisolated public struct EquatableView<Content>: _PrimitiveView where Content: Equatable, Content: View {
    public init(content: Content) {}
}
extension View where Self: Equatable {
    /// `@inlinable nonisolated public func equatable() -> EquatableView<Self>`
    nonisolated public func equatable() -> EquatableView<Self> { EquatableView(content: self) }
}

nonisolated public struct EmptyView: _PrimitiveView, Sendable { public init() {} }
nonisolated public struct AnyView: _PrimitiveView {
    public init<V: View>(_ view: V) {}
    public init<V: View>(erasing view: V) {}
}
nonisolated public struct TupleView<T>: _PrimitiveView {
    public var value: T
    public init(_ value: T) { self.value = value }
}
nonisolated public struct _ConditionalContent<TrueContent, FalseContent>: _PrimitiveView where TrueContent: View, FalseContent: View {}

extension Optional: View where Wrapped: View {
    public typealias Body = Never
    nonisolated public var body: Never { fatalError() }
}

@resultBuilder
public struct ViewBuilder {
    public static func buildExpression<Content>(_ content: Content) -> Content where Content: View { content }
    public static func buildBlock() -> EmptyView { EmptyView() }
    public static func buildBlock<Content>(_ content: Content) -> Content where Content: View { content }
    @_disfavoredOverload
    public static func buildBlock<each Content>(_ content: repeat each Content) -> TupleView<(repeat each Content)> where repeat each Content: View {
        TupleView((repeat each content))
    }
    public static func buildIf<Content>(_ content: Content?) -> Content? where Content: View { content }
    public static func buildEither<TrueContent, FalseContent>(first: TrueContent) -> _ConditionalContent<TrueContent, FalseContent> where TrueContent: View, FalseContent: View { _ConditionalContent() }
    public static func buildEither<TrueContent, FalseContent>(second: FalseContent) -> _ConditionalContent<TrueContent, FalseContent> where TrueContent: View, FalseContent: View { _ConditionalContent() }
    public static func buildLimitedAvailability<Content>(_ content: Content) -> AnyView where Content: View { AnyView(content) }
}

// MARK: - Modifiers

@MainActor @preconcurrency
public protocol ViewModifier {
    associatedtype Body: View
    typealias Content = _ViewModifier_Content<Self>
    @ViewBuilder @MainActor @preconcurrency func body(content: Self.Content) -> Self.Body
}
nonisolated public struct _ViewModifier_Content<Modifier>: _PrimitiveView where Modifier: ViewModifier {}

nonisolated public struct ModifiedContent<Content, Modifier> {
    public var content: Content
    public var modifier: Modifier
    public init(content: Content, modifier: Modifier) { self.content = content; self.modifier = modifier }
}
extension ModifiedContent: Sendable where Content: Sendable, Modifier: Sendable {}
extension ModifiedContent: View where Content: View, Modifier: ViewModifier {
    public typealias Body = Never
    nonisolated public var body: Never { fatalError() }
}

nonisolated public struct AccessibilityAttachmentModifier: ViewModifier {
    public typealias Body = Never
    public func body(content: Content) -> Never { fatalError() }
}

extension View {
    nonisolated public func modifier<T>(_ modifier: T) -> ModifiedContent<Self, T> { ModifiedContent(content: self, modifier: modifier) }
}

// MARK: - Geometry and small value types

nonisolated public struct UnitPoint: Hashable, Sendable {
    public var x: CGFloat
    public var y: CGFloat
    public init() { x = 0; y = 0 }
    public init(x: CGFloat, y: CGFloat) { self.x = x; self.y = y }
    public static let zero = UnitPoint(x: 0, y: 0)
    public static let center = UnitPoint(x: 0.5, y: 0.5)
    public static let leading = UnitPoint(x: 0, y: 0.5)
    public static let trailing = UnitPoint(x: 1, y: 0.5)
    public static let top = UnitPoint(x: 0.5, y: 0)
    public static let bottom = UnitPoint(x: 0.5, y: 1)
    public static let topLeading = UnitPoint(x: 0, y: 0)
    public static let topTrailing = UnitPoint(x: 1, y: 0)
    public static let bottomLeading = UnitPoint(x: 0, y: 1)
    public static let bottomTrailing = UnitPoint(x: 1, y: 1)
}

nonisolated public struct Angle: Hashable, Comparable, Sendable {
    public var radians: Double
    public var degrees: Double { get { radians * 180 / .pi } set { radians = newValue * .pi / 180 } }
    public init() { radians = 0 }
    public init(radians: Double) { self.radians = radians }
    public init(degrees: Double) { radians = degrees * .pi / 180 }
    public static func radians(_ radians: Double) -> Angle { Angle(radians: radians) }
    public static func degrees(_ degrees: Double) -> Angle { Angle(degrees: degrees) }
    public static var zero: Angle { Angle() }
    public static func < (lhs: Angle, rhs: Angle) -> Bool { lhs.radians < rhs.radians }
}

nonisolated public struct HorizontalAlignment: Equatable, Sendable {
    public static let leading = HorizontalAlignment()
    public static let center = HorizontalAlignment()
    public static let trailing = HorizontalAlignment()
}
nonisolated public struct VerticalAlignment: Equatable, Sendable {
    public static let top = VerticalAlignment()
    public static let center = VerticalAlignment()
    public static let bottom = VerticalAlignment()
    public static let firstTextBaseline = VerticalAlignment()
    public static let lastTextBaseline = VerticalAlignment()
}
// ViewDimensions (iOS 13): a view's size and its alignment guides, for alignmentGuide(_:computeValue:).
public struct ViewDimensions: Equatable {
    public var width: CGFloat { 0 }
    public var height: CGFloat { 0 }
    public subscript(guide: HorizontalAlignment) -> CGFloat { 0 }
    public subscript(guide: VerticalAlignment) -> CGFloat { 0 }
    public subscript(explicit guide: HorizontalAlignment) -> CGFloat? { nil }
    public subscript(explicit guide: VerticalAlignment) -> CGFloat? { nil }
}
nonisolated public struct Alignment: Equatable, Sendable {
    public var horizontal: HorizontalAlignment
    public var vertical: VerticalAlignment
    public init(horizontal: HorizontalAlignment, vertical: VerticalAlignment) { self.horizontal = horizontal; self.vertical = vertical }
    public static let center = Alignment(horizontal: .center, vertical: .center)
    public static let leading = Alignment(horizontal: .leading, vertical: .center)
    public static let trailing = Alignment(horizontal: .trailing, vertical: .center)
    public static let top = Alignment(horizontal: .center, vertical: .top)
    public static let bottom = Alignment(horizontal: .center, vertical: .bottom)
    public static let topLeading = Alignment(horizontal: .leading, vertical: .top)
    public static let topTrailing = Alignment(horizontal: .trailing, vertical: .top)
    public static let bottomLeading = Alignment(horizontal: .leading, vertical: .bottom)
    public static let bottomTrailing = Alignment(horizontal: .trailing, vertical: .bottom)
}

public enum Edge: Int8, CaseIterable, Hashable, Sendable {
    case top, leading, bottom, trailing
    public struct Set: OptionSet, Sendable {
        public let rawValue: Int8
        public init(rawValue: Int8) { self.rawValue = rawValue }
        public static let top = Set(rawValue: 1)
        public static let leading = Set(rawValue: 2)
        public static let bottom = Set(rawValue: 4)
        public static let trailing = Set(rawValue: 8)
        public static let all: Set = [.top, .leading, .bottom, .trailing]
        public static let horizontal: Set = [.leading, .trailing]
        public static let vertical: Set = [.top, .bottom]
    }
}

nonisolated public struct EdgeInsets: Equatable, Sendable {
    public var top: CGFloat, leading: CGFloat, bottom: CGFloat, trailing: CGFloat
    public init() { top = 0; leading = 0; bottom = 0; trailing = 0 }
    public init(top: CGFloat, leading: CGFloat, bottom: CGFloat, trailing: CGFloat) { self.top = top; self.leading = leading; self.bottom = bottom; self.trailing = trailing }
}

public enum Axis: Int8, CaseIterable, Sendable {
    case horizontal, vertical
    public struct Set: OptionSet, Sendable {
        public let rawValue: Int8
        public init(rawValue: Int8) { self.rawValue = rawValue }
        public static let horizontal = Set(rawValue: 1)
        public static let vertical = Set(rawValue: 2)
    }
}

public struct SafeAreaRegions: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let container = SafeAreaRegions(rawValue: 1)
    public static let keyboard = SafeAreaRegions(rawValue: 2)
    public static let all: SafeAreaRegions = [.container, .keyboard]
}

public enum ContentMode: Hashable, CaseIterable, Sendable { case fit, fill }
public enum ColorScheme: CaseIterable, Hashable, Sendable { case light, dark }
public enum ColorSchemeContrast: CaseIterable, Hashable, Sendable { case standard, increased }
public enum TextAlignment: Hashable, CaseIterable, Sendable { case leading, center, trailing }
public enum Visibility: Hashable, CaseIterable, Sendable { case automatic, visible, hidden }
/// SwiftUICore.swiftinterface (iOS 26.2 SDK): `public enum LegibilityWeight : Swift.Hashable, Swift.Sendable { case regular, bold }`
public enum LegibilityWeight: Hashable, Sendable { case regular, bold }
public enum BlendMode: Hashable, Sendable {
    case normal, multiply, screen, overlay, darken, lighten, colorDodge, colorBurn, softLight, hardLight
    case difference, exclusion, hue, saturation, color, luminosity, sourceAtop, destinationOver, destinationOut, plusDarker, plusLighter
}
public enum ColorRenderingMode: Hashable, Sendable { case nonLinear, linear, extendedLinear }
public enum RoundedCornerStyle: Hashable, Sendable { case circular, continuous }
public enum ScenePhase: Comparable, Hashable, Sendable { case background, inactive, active }

public enum DynamicTypeSize: Hashable, Comparable, CaseIterable, Sendable {
    case xSmall, small, medium, large, xLarge, xxLarge, xxxLarge
    case accessibility1, accessibility2, accessibility3, accessibility4, accessibility5
    public var isAccessibilitySize: Bool { self >= .accessibility1 }
}

nonisolated public struct ScrollIndicatorVisibility: Equatable {
    public static var automatic: ScrollIndicatorVisibility { .init() }
    public static var visible: ScrollIndicatorVisibility { .init() }
    public static var hidden: ScrollIndicatorVisibility { .init() }
    public static var never: ScrollIndicatorVisibility { .init() }
}
nonisolated public struct ScrollBounceBehavior: Sendable {
    public static var automatic: ScrollBounceBehavior { .init() }
    public static var always: ScrollBounceBehavior { .init() }
    public static var basedOnSize: ScrollBounceBehavior { .init() }
}
nonisolated public struct PresentationDetent: Hashable, Sendable {
    public static let medium = PresentationDetent()
    public static let large = PresentationDetent()
}
/// Equatable, Hashable; not Sendable in the SDK.
nonisolated public struct AccessibilityChildBehavior: Hashable {
    nonisolated(unsafe) public static let ignore = AccessibilityChildBehavior()
    nonisolated(unsafe) public static let contain = AccessibilityChildBehavior()
    nonisolated(unsafe) public static let combine = AccessibilityChildBehavior()
}
nonisolated public struct AccessibilityActionKind: Equatable, Sendable {
    public static let `default` = AccessibilityActionKind()
    public static let escape = AccessibilityActionKind()
    public static let magicTap = AccessibilityActionKind()
}
/// `enum AccessibilityAdjustmentDirection: Sendable` (iOS 13)
public enum AccessibilityAdjustmentDirection: Hashable, Sendable { case increment, decrement }
/// `struct AccessibilityTraits: SetAlgebra, Sendable`
nonisolated public struct AccessibilityTraits: OptionSet, Sendable {
    public let rawValue: UInt64
    public init(rawValue: UInt64) { self.rawValue = rawValue }
    public init() { rawValue = 0 }
    public static let isButton = AccessibilityTraits(rawValue: 1)
    public static let isHeader = AccessibilityTraits(rawValue: 2)
    public static let isSelected = AccessibilityTraits(rawValue: 4)
    // SwiftUICore.swiftinterface: `public static let isImage: AccessibilityTraits`
    public static let isImage = AccessibilityTraits(rawValue: 128)
    public static let isModal = AccessibilityTraits(rawValue: 8)
    public static let isStaticText = AccessibilityTraits(rawValue: 16)
    public static let updatesFrequently = AccessibilityTraits(rawValue: 32)
}
/// `@propertyWrapper @frozen struct AccessibilityFocusState<Value>: DynamicProperty where Value: Hashable` (iOS 15)
@propertyWrapper
public struct AccessibilityFocusState<Value>: DynamicProperty where Value: Hashable {
    @propertyWrapper
    public struct Binding: Sendable {
        // Placeholder so the wrapper has an initialiser as visible as the type; the SDK's has none the app can use.
        public init() {}
        public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
        public var projectedValue: AccessibilityFocusState<Value>.Binding { self }
    }
    public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
    public var projectedValue: AccessibilityFocusState<Value>.Binding { fatalError() }
    public init() where Value == Bool {}
}
extension AccessibilityFocusState: Sendable where Value: Sendable {}

nonisolated public struct GestureMask: OptionSet, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }
    public static let none = GestureMask([])
    public static let gesture = GestureMask(rawValue: 1)
    public static let subviews = GestureMask(rawValue: 2)
    public static let all: GestureMask = [.gesture, .subviews]
}
nonisolated public struct TextInputAutocapitalization: Sendable {
    public static var never: TextInputAutocapitalization { .init() }
    public static var words: TextInputAutocapitalization { .init() }
    public static var sentences: TextInputAutocapitalization { .init() }
    public static var characters: TextInputAutocapitalization { .init() }
}
nonisolated public struct ButtonRole: Equatable, Sendable {
    public static let destructive = ButtonRole()
    public static let cancel = ButtonRole()
}
nonisolated public struct PinnedScrollableViews: OptionSet, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }
}
nonisolated public struct NavigationPath: Equatable { public init() {} }

public struct GeometryProxy {
    public var size: CGSize { .zero }
    public subscript<T>(anchor: Anchor<T>) -> T { fatalError() }
    public var safeAreaInsets: EdgeInsets { EdgeInsets() }
}

// MARK: - Preferences and anchors

/// `protocol PreferenceKey` (nonisolated)
public protocol PreferenceKey {
    associatedtype Value
    static var defaultValue: Self.Value { get }
    static func reduce(value: inout Self.Value, nextValue: () -> Self.Value)
}
extension PreferenceKey where Self.Value: ExpressibleByNilLiteral {
    public static var defaultValue: Self.Value { nil }
}
/// `@frozen struct Anchor<Value>`; Sendable, Equatable, Hashable when Value is.
public struct Anchor<Value> {
    public struct Source {
        init() {}
    }
}
extension Anchor: Sendable where Value: Sendable {}
extension Anchor: Equatable where Value: Equatable { public static func == (a: Anchor, b: Anchor) -> Bool { true } }
extension Anchor.Source: Sendable where Value: Sendable {}
extension Anchor.Source where Value == CGRect {
    public static func rect(_ r: CGRect) -> Anchor<Value>.Source { .init() }
    public static var bounds: Anchor<CGRect>.Source { .init() }
}

// MARK: - Shape styles

public protocol ShapeStyle: Sendable {}

nonisolated public struct ForegroundStyle: ShapeStyle { public init() {} }
extension ShapeStyle where Self == ForegroundStyle {
    public static var foreground: ForegroundStyle { ForegroundStyle() }
}

nonisolated public struct AnyShapeStyle: ShapeStyle {
    public init<S>(_ style: S) where S: ShapeStyle {}
}

/// `@frozen struct Color`: ShapeStyle, View, Hashable, Sendable.
nonisolated public struct Color: Hashable, CustomStringConvertible, Sendable, ShapeStyle, _PrimitiveView {
    public enum RGBColorSpace: Hashable, Sendable { case sRGB, sRGBLinear, displayP3 }
    public init(_ colorSpace: Color.RGBColorSpace = .sRGB, red: Double, green: Double, blue: Double, opacity: Double = 1) {}
    public init(_ colorSpace: Color.RGBColorSpace = .sRGB, white: Double, opacity: Double = 1) {}
    public init(uiColor: UIColor) {}
    public func opacity(_ opacity: Double) -> Color { self }
    public var description: String { "" }
    public static let black = Color(white: 0)
    public static let white = Color(white: 1)
    public static let gray = Color(white: 0.5)
    public static let red = Color(red: 1, green: 0, blue: 0)
    public static let clear = Color(white: 0, opacity: 0)
    public static let primary = Color(white: 0)
    public static let secondary = Color(white: 0)
    public static let accentColor = Color(white: 0)
}

/// `@frozen struct Gradient`: Hashable, ShapeStyle, Sendable.
nonisolated public struct Gradient: Hashable, Sendable, ShapeStyle {
    public struct Stop: Hashable, Sendable {
        public var color: Color
        public var location: CGFloat
        public init(color: Color, location: CGFloat) { self.color = color; self.location = location }
    }
    public var stops: [Gradient.Stop]
    public init(stops: [Gradient.Stop]) { self.stops = stops }
    public init(colors: [Color]) { stops = [] }
}

nonisolated public struct LinearGradient: ShapeStyle, _PrimitiveView, Sendable {
    public init(gradient: Gradient, startPoint: UnitPoint, endPoint: UnitPoint) {}
    public init(colors: [Color], startPoint: UnitPoint, endPoint: UnitPoint) {}
    public init(stops: [Gradient.Stop], startPoint: UnitPoint, endPoint: UnitPoint) {}
}
nonisolated public struct RadialGradient: ShapeStyle, _PrimitiveView, Sendable {
    public init(gradient: Gradient, center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) {}
    public init(colors: [Color], center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) {}
}
nonisolated public struct EllipticalGradient: ShapeStyle, _PrimitiveView, Sendable {
    public init(gradient: Gradient, center: UnitPoint = .center, startRadiusFraction: CGFloat = 0, endRadiusFraction: CGFloat = 0.5) {}
    public init(colors: [Color], center: UnitPoint = .center, startRadiusFraction: CGFloat = 0, endRadiusFraction: CGFloat = 0.5) {}
}
nonisolated public struct AngularGradient: ShapeStyle, _PrimitiveView, Sendable {
    public init(gradient: Gradient, center: UnitPoint, startAngle: Angle = .zero, endAngle: Angle = .zero) {}
    public init(colors: [Color], center: UnitPoint, startAngle: Angle, endAngle: Angle) {}
    public init(gradient: Gradient, center: UnitPoint, angle: Angle = .zero) {}
    public init(colors: [Color], center: UnitPoint, angle: Angle = .zero) {}
}

// MARK: - Shapes

/// `protocol VectorArithmetic: AdditiveArithmetic`; Double and CGFloat conform.
public protocol VectorArithmetic: AdditiveArithmetic {
    mutating func scale(by rhs: Double)
    var magnitudeSquared: Double { get }
}
extension Double: VectorArithmetic {
    public mutating func scale(by rhs: Double) { self *= rhs }
    public var magnitudeSquared: Double { self * self }
}
extension CGFloat: VectorArithmetic {
    public mutating func scale(by rhs: Double) { self *= CGFloat(rhs) }
    public var magnitudeSquared: Double { Double(self * self) }
}
/// `@frozen struct EmptyAnimatableData: VectorArithmetic`
public struct EmptyAnimatableData: VectorArithmetic, Sendable {
    public init() {}
    public static var zero: EmptyAnimatableData { .init() }
    public static func + (lhs: EmptyAnimatableData, rhs: EmptyAnimatableData) -> EmptyAnimatableData { .init() }
    public static func - (lhs: EmptyAnimatableData, rhs: EmptyAnimatableData) -> EmptyAnimatableData { .init() }
    public static func == (lhs: EmptyAnimatableData, rhs: EmptyAnimatableData) -> Bool { true }
    public mutating func scale(by rhs: Double) {}
    public var magnitudeSquared: Double { 0 }
}
/// `@frozen struct AnimatablePair<First, Second>: VectorArithmetic where First: VectorArithmetic, Second: VectorArithmetic`,
/// with `var first`, `var second`, `init(_ first:, _ second:)`;
/// `extension AnimatablePair: Sendable where First: Sendable, Second: Sendable`.
public struct AnimatablePair<First, Second>: VectorArithmetic where First: VectorArithmetic, Second: VectorArithmetic {
    public var first: First
    public var second: Second
    public init(_ first: First, _ second: Second) { self.first = first; self.second = second }
    public static var zero: AnimatablePair<First, Second> { .init(.zero, .zero) }
    public static func + (lhs: AnimatablePair<First, Second>, rhs: AnimatablePair<First, Second>) -> AnimatablePair<First, Second> { .init(lhs.first + rhs.first, lhs.second + rhs.second) }
    public static func - (lhs: AnimatablePair<First, Second>, rhs: AnimatablePair<First, Second>) -> AnimatablePair<First, Second> { .init(lhs.first - rhs.first, lhs.second - rhs.second) }
    public static func == (lhs: AnimatablePair<First, Second>, rhs: AnimatablePair<First, Second>) -> Bool { lhs.first == rhs.first && lhs.second == rhs.second }
    public mutating func scale(by rhs: Double) { first.scale(by: rhs); second.scale(by: rhs) }
    public var magnitudeSquared: Double { first.magnitudeSquared + second.magnitudeSquared }
}
extension AnimatablePair: Sendable where First: Sendable, Second: Sendable {}
/// `protocol Animatable` (nonisolated): `associatedtype AnimatableData: VectorArithmetic`,
/// `var animatableData { get set }`, with SwiftUI's two defaults.
public protocol Animatable {
    associatedtype AnimatableData: VectorArithmetic
    var animatableData: Self.AnimatableData { get set }
}
extension Animatable where Self: VectorArithmetic {
    public var animatableData: Self { get { self } set { self = newValue } }
}
extension Animatable where Self.AnimatableData == EmptyAnimatableData {
    public var animatableData: EmptyAnimatableData { get { EmptyAnimatableData() } set {} }
}

nonisolated public struct FillStyle: Equatable, Sendable {
    public var isEOFilled: Bool
    public var isAntialiased: Bool
    public init(eoFill: Bool = false, antialiased: Bool = true) { isEOFilled = eoFill; isAntialiased = antialiased }
}
nonisolated public struct StrokeStyle: Equatable, Sendable {
    public var lineWidth: CGFloat
    public init(lineWidth: CGFloat = 1, lineCap: CGLineCap = .butt, lineJoin: CGLineJoin = .miter, miterLimit: CGFloat = 10, dash: [CGFloat] = [CGFloat](), dashPhase: CGFloat = 0) { self.lineWidth = lineWidth }
}

/// `nonisolated protocol Shape: Sendable, Animatable, View`
nonisolated public protocol Shape: Sendable, Animatable, View {
    func path(in rect: CGRect) -> Path
}
extension Shape {
    nonisolated public var body: _ShapeView<Self, ForegroundStyle> { _ShapeView() }
}

/// `protocol InsettableShape: Shape`
nonisolated public protocol InsettableShape: Shape {
    associatedtype InsetShape: InsettableShape
    nonisolated func inset(by amount: CGFloat) -> Self.InsetShape
}

/// `nonisolated protocol ShapeView<Content>: View` (iOS 17)
nonisolated public protocol ShapeView<Content>: View {
    associatedtype Content: Shape
    var shape: Content { get }
}
nonisolated public struct _ShapeView<Content, Style>: ShapeView, _PrimitiveView where Content: Shape, Style: ShapeStyle {
    public var shape: Content { fatalError() }
}
nonisolated public struct StrokeShapeView<Content, Style, Background>: ShapeView, _PrimitiveView where Content: Shape, Style: ShapeStyle, Background: View {
    public var shape: Content { fatalError() }
}
nonisolated public struct StrokeBorderShapeView<Content, Style, Background>: ShapeView, _PrimitiveView where Content: InsettableShape, Style: ShapeStyle, Background: View {
    public var shape: Content { fatalError() }
}

extension Shape {
    // iOS 17
    nonisolated public func fill<S>(_ content: S = .foreground, style: FillStyle = FillStyle()) -> _ShapeView<Self, S> where S: ShapeStyle { _ShapeView() }
    nonisolated public func stroke<S>(_ content: S, style: StrokeStyle, antialiased: Bool = true) -> StrokeShapeView<Self, S, EmptyView> where S: ShapeStyle { StrokeShapeView() }
    nonisolated public func stroke<S>(_ content: S, lineWidth: CGFloat = 1, antialiased: Bool = true) -> StrokeShapeView<Self, S, EmptyView> where S: ShapeStyle { StrokeShapeView() }
    // iOS 13 (superseded by the iOS 17 forms above)
    @_disfavoredOverload nonisolated public func fill<S>(_ content: S, style: FillStyle = FillStyle()) -> some View where S: ShapeStyle { _StubView() }
    @_disfavoredOverload nonisolated public func stroke<S>(_ content: S, lineWidth: CGFloat = 1) -> some View where S: ShapeStyle { _StubView() }
    @_disfavoredOverload nonisolated public func stroke<S>(_ content: S, style: StrokeStyle) -> some View where S: ShapeStyle { _StubView() }

    nonisolated public func trim(from startFraction: CGFloat = 0, to endFraction: CGFloat = 1) -> some Shape { _TrimmedShape<Self>() }
}
nonisolated public struct _TrimmedShape<S: Shape>: Shape {
    public func path(in rect: CGRect) -> Path { Path() }
}

extension InsettableShape {
    // iOS 17
    nonisolated public func strokeBorder<S>(_ content: S = .foreground, lineWidth: CGFloat = 1, antialiased: Bool = true) -> StrokeBorderShapeView<Self, S, EmptyView> where S: ShapeStyle { StrokeBorderShapeView() }
    // iOS 13
    @_disfavoredOverload nonisolated public func strokeBorder<S>(_ content: S, lineWidth: CGFloat = 1, antialiased: Bool = true) -> some View where S: ShapeStyle { _StubView() }
}

nonisolated public struct _InsetShape<Base: Shape>: InsettableShape {
    public func path(in rect: CGRect) -> Path { Path() }
    public func inset(by amount: CGFloat) -> _InsetShape<Base> { self }
}

nonisolated public struct Circle: InsettableShape, Sendable {
    public init() {}
    public func path(in rect: CGRect) -> Path { Path() }
    public func inset(by amount: CGFloat) -> _InsetShape<Circle> { _InsetShape() }
}
nonisolated public struct Rectangle: InsettableShape, Sendable {
    public init() {}
    public func path(in rect: CGRect) -> Path { Path() }
    public func inset(by amount: CGFloat) -> _InsetShape<Rectangle> { _InsetShape() }
}
nonisolated public struct Capsule: InsettableShape, Sendable {
    public var style: RoundedCornerStyle
    public init(style: RoundedCornerStyle = .continuous) { self.style = style }
    public func path(in rect: CGRect) -> Path { Path() }
    public func inset(by amount: CGFloat) -> _InsetShape<Capsule> { _InsetShape() }
}
nonisolated public struct RoundedRectangle: InsettableShape, Sendable {
    public var cornerSize: CGSize
    public var style: RoundedCornerStyle
    public init(cornerSize: CGSize, style: RoundedCornerStyle = .continuous) { self.cornerSize = cornerSize; self.style = style }
    public init(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) { cornerSize = CGSize(width: cornerRadius, height: cornerRadius); self.style = style }
    public func path(in rect: CGRect) -> Path { Path() }
    public func inset(by amount: CGFloat) -> _InsetShape<RoundedRectangle> { _InsetShape() }
}
/// `@frozen struct RectangleCornerRadii: Equatable, Animatable` (iOS 16)
nonisolated public struct RectangleCornerRadii: Equatable, Sendable {
    public init(topLeading: CGFloat = 0, bottomLeading: CGFloat = 0, bottomTrailing: CGFloat = 0, topTrailing: CGFloat = 0) {}
}
/// `@frozen struct UnevenRoundedRectangle: Shape` (iOS 16), and InsettableShape.
nonisolated public struct UnevenRoundedRectangle: InsettableShape, Sendable {
    public var cornerRadii: RectangleCornerRadii
    public var style: RoundedCornerStyle
    public init(cornerRadii: RectangleCornerRadii, style: RoundedCornerStyle = .continuous) { self.cornerRadii = cornerRadii; self.style = style }
    public init(topLeadingRadius: CGFloat = 0, bottomLeadingRadius: CGFloat = 0, bottomTrailingRadius: CGFloat = 0, topTrailingRadius: CGFloat = 0, style: RoundedCornerStyle = .continuous) {
        cornerRadii = RectangleCornerRadii(); self.style = style
    }
    public func path(in rect: CGRect) -> Path { Path() }
    public func inset(by amount: CGFloat) -> _InsetShape<UnevenRoundedRectangle> { _InsetShape() }
}

/// `@frozen struct AnyShape: Shape, Sendable` (iOS 16)
nonisolated public struct AnyShape: Shape, Sendable {
    public init<S>(_ shape: S) where S: Shape {}
    public func path(in rect: CGRect) -> Path { Path() }
}
nonisolated public struct DefaultGlassEffectShape: Shape, Sendable {
    public init() {}
    public func path(in rect: CGRect) -> Path { Path() }
}

/// `@frozen struct Path: Shape, Equatable, Sendable`
nonisolated public struct Path: Shape, Equatable, Sendable {
    public init() {}
    public init(_ rect: CGRect) {}
    public init(ellipseIn rect: CGRect) {}
    public init(roundedRect rect: CGRect, cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) {}
    public init(_ callback: (inout Path) -> ()) {}
    public func path(in _: CGRect) -> Path { self }
    public var isEmpty: Bool { true }
    public var boundingRect: CGRect { .zero }
    public mutating func move(to end: CGPoint) {}
    public mutating func addLine(to end: CGPoint) {}
    public mutating func addQuadCurve(to end: CGPoint, control: CGPoint) {}
    public mutating func addCurve(to end: CGPoint, control1: CGPoint, control2: CGPoint) {}
    public mutating func closeSubpath() {}
    public mutating func addRect(_ rect: CGRect, transform: CGAffineTransform = .identity) {}
    public mutating func addEllipse(in rect: CGRect, transform: CGAffineTransform = .identity) {}
    public mutating func addPath(_ path: Path, transform: CGAffineTransform = .identity) {}
    public mutating func addArc(center: CGPoint, radius: CGFloat, startAngle: Angle, endAngle: Angle, clockwise: Bool, transform: CGAffineTransform = .identity) {}
    public func strokedPath(_ style: StrokeStyle) -> Path { self }
    public func applying(_ transform: CGAffineTransform) -> Path { self }
    /// SwiftUI: `mutating func addLines(_ lines: [CGPoint])`
    public mutating func addLines(_ lines: [CGPoint]) {}
    public func union(_ other: Path, eoFill: Bool = false) -> Path { self }
    public func intersection(_ other: Path, eoFill: Bool = false) -> Path { self }
    public func subtracting(_ other: Path, eoFill: Bool = false) -> Path { self }
    // SwiftUICore.swiftinterface: `public func offsetBy(dx: CGFloat, dy: CGFloat) -> Path`
    public func offsetBy(dx: CGFloat, dy: CGFloat) -> Path { self }
}

// MARK: - Text and fonts

nonisolated public struct Font: Hashable, Sendable {
    public struct Weight: Hashable, Sendable {
        public static let ultraLight = Weight(), thin = Weight(), light = Weight(), regular = Weight(), medium = Weight()
        public static let semibold = Weight(), bold = Weight(), heavy = Weight(), black = Weight()
    }
    public enum Design: Hashable, Sendable { case `default`, serif, rounded, monospaced }
    public enum TextStyle: CaseIterable, Hashable, Sendable, Codable {
        case largeTitle, title, title2, title3, headline, subheadline, body, callout, footnote, caption, caption2, extraLargeTitle, extraLargeTitle2
    }
    public struct Width: Hashable, Sendable {
        public var value: CGFloat
        public init(_ value: CGFloat) { self.value = value }
        public static let compressed = Width(-0.3), condensed = Width(-0.2), standard = Width(0), expanded = Width(0.2)
    }
    public static let largeTitle = Font(), title = Font(), title2 = Font(), title3 = Font(), headline = Font()
    public static let subheadline = Font(), body = Font(), callout = Font(), footnote = Font(), caption = Font(), caption2 = Font()
    // Font.custom, as in SwiftUICore.swiftinterface (iOS 26.2 SDK); fixedSize: iOS 14
    public static func custom(_ name: String, size: CGFloat) -> Font { Font() }
    public static func custom(_ name: String, size: CGFloat, relativeTo textStyle: Font.TextStyle) -> Font { Font() }
    public static func custom(_ name: String, fixedSize: CGFloat) -> Font { Font() }
    // font/system(size:weight:design:) iOS 16
    public static func system(size: CGFloat, weight: Font.Weight? = nil, design: Font.Design? = nil) -> Font { Font() }
    // font/system(size:weight:design:)-73a88 iOS 13 (deprecated later)
    @_disfavoredOverload
    public static func system(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> Font { Font() }
    // font/system(_:design:weight:) iOS 16
    public static func system(_ style: Font.TextStyle, design: Font.Design? = nil, weight: Font.Weight? = nil) -> Font { Font() }
    public func weight(_ weight: Font.Weight) -> Font { self }
    public func width(_ width: Font.Width) -> Font { self }
    public func italic() -> Font { self }
    // font/init(_:) (iOS 13): `init(_ font: CTFont)`; the share cards draw with
    // the very fonts they measure (added 18 Dec 2026).
    public init(_ font: CTFont) {}
    // The stand-in's own, for its static fonts above; internal, so the app can't call it.
    init() {}
    public func monospacedDigit() -> Font { self }
}

public protocol _FormatSpecifiable: Equatable {}
extension Int: _FormatSpecifiable {}
extension Int8: _FormatSpecifiable {}
extension Int16: _FormatSpecifiable {}
extension Int32: _FormatSpecifiable {}
extension Int64: _FormatSpecifiable {}
extension UInt: _FormatSpecifiable {}
extension UInt8: _FormatSpecifiable {}
extension UInt16: _FormatSpecifiable {}
extension UInt32: _FormatSpecifiable {}
extension UInt64: _FormatSpecifiable {}
extension Float: _FormatSpecifiable {}
extension Double: _FormatSpecifiable {}
extension CGFloat: _FormatSpecifiable {}

/// `@frozen struct LocalizedStringKey: Equatable, ExpressibleByStringInterpolation, Sendable`
nonisolated public struct LocalizedStringKey: Equatable, ExpressibleByStringInterpolation, Sendable {
    public init(_ value: String) {}
    public init(stringLiteral value: String) {}
    public init(stringInterpolation: LocalizedStringKey.StringInterpolation) {}
    public struct StringInterpolation: StringInterpolationProtocol {
        public init(literalCapacity: Int, interpolationCount: Int) {}
        public mutating func appendLiteral(_ literal: String) {}
        public mutating func appendInterpolation(_ string: String) {}
        public mutating func appendInterpolation<Subject>(_ subject: Subject, formatter: Formatter? = nil) where Subject: ReferenceConvertible {}
        public mutating func appendInterpolation<Subject>(_ subject: Subject, formatter: Formatter? = nil) where Subject: NSObject {}
        public mutating func appendInterpolation<F>(_ input: F.FormatInput, format: F) where F: FormatStyle, F.FormatInput: Equatable, F.FormatOutput == String {}
        public mutating func appendInterpolation<T>(_ value: T) where T: _FormatSpecifiable {}
        public mutating func appendInterpolation<T>(_ value: T, specifier: String) where T: _FormatSpecifiable {}
        public mutating func appendInterpolation(_ text: Text) {}
        public mutating func appendInterpolation(_ image: Image) {}
    }
}

/// `@frozen struct Text: Equatable, Sendable, View`
nonisolated public struct Text: Equatable, Sendable, _PrimitiveView {
    public enum Case: Hashable, Sendable { case uppercase, lowercase }
    public struct LineStyle: Hashable, Sendable {
        public struct Pattern: Sendable {
            public static let solid = Pattern(), dot = Pattern(), dash = Pattern()
        }
    }
    public init(verbatim content: String) {}
    @_disfavoredOverload
    public init<S>(_ content: S) where S: StringProtocol {}
    public init(_ key: LocalizedStringKey, tableName: String? = nil, bundle: Bundle? = nil, comment: StaticString? = nil) {}
    public init(_ image: Image) {}
    public init(_ attributedContent: AttributedString) {}
    nonisolated public func font(_ font: Font?) -> Text { self }
    nonisolated public func fontWeight(_ weight: Font.Weight?) -> Text { self }
    nonisolated public func foregroundStyle<S>(_ style: S) -> Text where S: ShapeStyle { self }
    nonisolated public func italic() -> Text { self }
    nonisolated public func bold() -> Text { self }
    nonisolated public func monospacedDigit() -> Text { self }
    nonisolated public func tracking(_ tracking: CGFloat) -> Text { self }
    // text/baselineoffset(_:) (iOS 13): `nonisolated func baselineOffset(_ baselineOffset: CGFloat) -> Text`
    nonisolated public func baselineOffset(_ baselineOffset: CGFloat) -> Text { self }
    nonisolated public func kerning(_ kerning: CGFloat) -> Text { self }
    nonisolated public func underline(_ isActive: Bool = true, color: Color? = nil) -> Text { self }
    nonisolated public func underline(_ isActive: Bool = true, pattern: Text.LineStyle.Pattern, color: Color? = nil) -> Text { self }
    public static func + (lhs: Text, rhs: Text) -> Text { lhs }
}

/// `@frozen struct Image: Equatable, Sendable, Transferable, View`
nonisolated public struct Image: Equatable, Sendable, Transferable, _PrimitiveView {
    public init(_ name: String, bundle: Bundle? = nil) {}
    public init(systemName: String) {}
    public init(uiImage: UIImage) {}
    public enum Scale: Hashable, Sendable { case small, medium, large }
    // swiftui/image/resizable(capinsets:resizingmode:): `func resizable(capInsets: EdgeInsets = EdgeInsets(),
    //   resizingMode: Image.ResizingMode = .stretch) -> Image`
    public enum ResizingMode: Hashable, Sendable { case tile, stretch }
    public func resizable(capInsets: EdgeInsets = EdgeInsets(), resizingMode: Image.ResizingMode = .stretch) -> Image { self }
    // swiftui/image/renderingmode(_:): `func renderingMode(_ renderingMode: Image.TemplateRenderingMode?) -> Image`
    public enum TemplateRenderingMode: Hashable, Sendable { case template, original }
    public func renderingMode(_ renderingMode: Image.TemplateRenderingMode?) -> Image { self }
}

// MARK: - Canvas

/// `@frozen struct GraphicsContext`
public struct GraphicsContext {
    public var opacity: Double { get { 1 } set {} }
    public var blendMode: GraphicsContext.BlendMode { get { .normal } set {} }
    public struct BlendMode: Equatable, Sendable {
        public static var normal: BlendMode { .init() }
        // SwiftUICore.swiftinterface: `@inlinable public static var destinationOut: GraphicsContext.BlendMode`
        public static var destinationOut: BlendMode { .init() }
    }
    public struct ClipOptions: OptionSet, Sendable { public let rawValue: UInt32; public init(rawValue: UInt32) { self.rawValue = rawValue } }
    public struct FilterOptions: OptionSet, Sendable { public let rawValue: UInt32; public init(rawValue: UInt32) { self.rawValue = rawValue } }
    public struct BlurOptions: OptionSet, Sendable { public let rawValue: UInt32; public init(rawValue: UInt32) { self.rawValue = rawValue } }
    public struct GradientOptions: OptionSet, Sendable { public let rawValue: UInt32; public init(rawValue: UInt32) { self.rawValue = rawValue } }
    public struct Filter: Sendable {
        public static func blur(radius: CGFloat, options: GraphicsContext.BlurOptions = BlurOptions()) -> GraphicsContext.Filter { Filter() }
    }
    public struct Shading: Sendable {
        public static var foreground: GraphicsContext.Shading { Shading() }
        public static func color(_ color: Color) -> GraphicsContext.Shading { Shading() }
        public static func color(_ colorSpace: Color.RGBColorSpace = .sRGB, red: Double, green: Double, blue: Double, opacity: Double = 1) -> GraphicsContext.Shading { Shading() }
        public static func color(_ colorSpace: Color.RGBColorSpace = .sRGB, white: Double, opacity: Double = 1) -> GraphicsContext.Shading { Shading() }
        public static func style<S>(_ style: S) -> GraphicsContext.Shading where S: ShapeStyle { Shading() }
        public static func linearGradient(_ gradient: Gradient, startPoint: CGPoint, endPoint: CGPoint, options: GraphicsContext.GradientOptions = GradientOptions()) -> GraphicsContext.Shading { Shading() }
        public static func radialGradient(_ gradient: Gradient, center: CGPoint, startRadius: CGFloat, endRadius: CGFloat, options: GraphicsContext.GradientOptions = GradientOptions()) -> GraphicsContext.Shading { Shading() }
        public static func conicGradient(_ gradient: Gradient, center: CGPoint, angle: Angle = Angle(), options: GraphicsContext.GradientOptions = GradientOptions()) -> GraphicsContext.Shading { Shading() }
    }
    public struct ResolvedText {
        // SwiftUICore.swiftinterface: `public func measure(in size: CGSize) -> CGSize`
        public func measure(in size: CGSize) -> CGSize { .zero }
    }
    public struct ResolvedImage {}
    public mutating func translateBy(x: CGFloat, y: CGFloat) {}
    public mutating func scaleBy(x: CGFloat, y: CGFloat) {}
    public mutating func rotate(by angle: Angle) {}
    public mutating func concatenate(_ matrix: CGAffineTransform) {}
    public mutating func clip(to path: Path, style: FillStyle = FillStyle(), options: GraphicsContext.ClipOptions = ClipOptions()) {}
    public mutating func addFilter(_ filter: GraphicsContext.Filter, options: GraphicsContext.FilterOptions = FilterOptions()) {}
    public func fill(_ path: Path, with shading: GraphicsContext.Shading, style: FillStyle = FillStyle()) {}
    public func stroke(_ path: Path, with shading: GraphicsContext.Shading, style: StrokeStyle) {}
    public func stroke(_ path: Path, with shading: GraphicsContext.Shading, lineWidth: CGFloat = 1) {}
    public func resolve(_ text: Text) -> GraphicsContext.ResolvedText { ResolvedText() }
    public func draw(_ text: Text, at point: CGPoint, anchor: UnitPoint = .center) {}
    public func draw(_ text: GraphicsContext.ResolvedText, at point: CGPoint, anchor: UnitPoint = .center) {}
    public func draw(_ image: Image, at point: CGPoint, anchor: UnitPoint = .center) {}
    public func drawLayer(content: (inout GraphicsContext) throws -> Void) rethrows {}
}

/// `nonisolated struct Canvas<Symbols> where Symbols: View`
nonisolated public struct Canvas<Symbols>: _PrimitiveView where Symbols: View {
    public init(opaque: Bool = false, colorMode: ColorRenderingMode = .nonLinear, rendersAsynchronously: Bool = false, renderer: @escaping (inout GraphicsContext, CGSize) -> Void) where Symbols == EmptyView {}
}

// MARK: - Shaders (iOS 17)

nonisolated public struct Shader: Equatable, Sendable, ShapeStyle {
    public struct Argument: Equatable, Sendable {
        public static func float<T>(_ x: T) -> Shader.Argument where T: BinaryFloatingPoint { Argument() }
        public static func float2<T>(_ x: T, _ y: T) -> Shader.Argument where T: BinaryFloatingPoint { Argument() }
        public static func float3<T>(_ x: T, _ y: T, _ z: T) -> Shader.Argument where T: BinaryFloatingPoint { Argument() }
        public static func float4<T>(_ x: T, _ y: T, _ z: T, _ w: T) -> Shader.Argument where T: BinaryFloatingPoint { Argument() }
        public static func float2(_ point: CGPoint) -> Shader.Argument { Argument() }
        public static func float2(_ size: CGSize) -> Shader.Argument { Argument() }
        public static func floatArray(_ array: [Float]) -> Shader.Argument { Argument() }
        public static func color(_ color: Color) -> Shader.Argument { Argument() }
        public static func image(_ image: Image) -> Shader.Argument { Argument() }
        public static var boundingRect: Shader.Argument { Argument() }
    }
    public init(function: ShaderFunction, arguments: [Shader.Argument]) {}
    public var dithersColor: Bool { get { false } set {} }
    // swiftui/shader/usagetype (iOS 18): `struct UsageType`; swiftui/shader/compile(as:):
    //   `func compile(as type: Shader.UsageType) async throws`
    public struct UsageType: Hashable, Sendable {
        public static let colorEffect = UsageType(), distortionEffect = UsageType(), layerEffect = UsageType()
    }
    public func compile(as type: Shader.UsageType) async throws {}
}
@dynamicCallable
nonisolated public struct ShaderFunction: Equatable, Sendable {
    public func dynamicallyCall(withArguments args: [Shader.Argument]) -> Shader { Shader(function: self, arguments: args) }
}
@dynamicMemberLookup
nonisolated public struct ShaderLibrary: Equatable, Sendable {
    public static let `default` = ShaderLibrary()
    public static subscript(dynamicMember name: String) -> ShaderFunction { ShaderFunction() }
    public subscript(dynamicMember name: String) -> ShaderFunction { ShaderFunction() }
}

// MARK: - Liquid Glass (iOS 26)

@available(iOS 26.0, *)
nonisolated public struct Glass: Equatable, Sendable {
    public static var regular: Glass { Glass() }
    public static var clear: Glass { Glass() }
    public static var identity: Glass { Glass() }
    public func interactive(_ isEnabled: Bool = true) -> Glass { self }
    public func tint(_ color: Color?) -> Glass { self }
}
@available(iOS 26.0, *)
@MainActor @preconcurrency
public struct GlassEffectContainer<Content>: View, Sendable where Content: View {
    @MainActor @preconcurrency public init(spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {}
    public typealias Body = Never
    public var body: Never { fatalError() }
}

// MARK: - Animation and transitions

nonisolated public struct Animation: Hashable, Sendable {
    public static let `default` = Animation()
    public static func easeInOut(duration: TimeInterval) -> Animation { Animation() }
    public static var easeInOut: Animation { Animation() }
    public static func easeOut(duration: TimeInterval) -> Animation { Animation() }
    public static func easeIn(duration: TimeInterval) -> Animation { Animation() }
    public static func linear(duration: TimeInterval) -> Animation { Animation() }
    public static func spring(response: Double = 0.5, dampingFraction: Double = 0.825, blendDuration: TimeInterval = 0) -> Animation { Animation() }
    public static func interpolatingSpring(mass: Double = 1.0, stiffness: Double, damping: Double, initialVelocity: Double = 0.0) -> Animation { Animation() }
    public func delay(_ delay: TimeInterval) -> Animation { self }
}

/// `func withAnimation<Result>(_ animation: Animation? = .default, _ body: () throws -> Result) rethrows -> Result`
public func withAnimation<Result>(_ animation: Animation? = .default, _ body: () throws -> Result) rethrows -> Result { try body() }

/// `@frozen struct AnyTransition` (not Sendable; its statics are `nonisolated(unsafe)`)
public struct AnyTransition {
    nonisolated(unsafe) public static let opacity = AnyTransition()
    nonisolated(unsafe) public static let identity = AnyTransition()
    nonisolated(unsafe) public static let scale = AnyTransition()
    public static func move(edge: Edge) -> AnyTransition { AnyTransition() }
    public func combined(with other: AnyTransition) -> AnyTransition { self }
}
@MainActor @preconcurrency public protocol Transition {}

// MARK: - Gestures

public protocol CoordinateSpaceProtocol {}
nonisolated public struct LocalCoordinateSpace: CoordinateSpaceProtocol { public init() {} }
extension CoordinateSpaceProtocol where Self == LocalCoordinateSpace {
    public static var local: LocalCoordinateSpace { LocalCoordinateSpace() }
}
public enum CoordinateSpace: Hashable {
    case global, local
}

@MainActor @preconcurrency
public protocol Gesture<Value> {
    associatedtype Value
    associatedtype Body: Gesture
}
nonisolated public struct _EndedGesture<Content>: Gesture where Content: Gesture {
    public typealias Value = Content.Value
    public typealias Body = Never
}
extension Never: Gesture { public typealias Value = Never }
extension Gesture {
    nonisolated public func onEnded(_ action: @escaping (Self.Value) -> Void) -> _EndedGesture<Self> { _EndedGesture() }
}
nonisolated public struct _ChangedGesture<Content>: Gesture where Content: Gesture {
    public typealias Value = Content.Value
    public typealias Body = Never
}
extension Gesture where Self.Value: Equatable {
    // `@MainActor @preconcurrency public func onChanged(_ action: @escaping (Self.Value) -> Void) -> _ChangedGesture<Self>`
    @MainActor @preconcurrency public func onChanged(_ action: @escaping (Self.Value) -> Void) -> _ChangedGesture<Self> { _ChangedGesture() }
}
/// `@frozen struct Transaction` (iOS 13)
public struct Transaction {
    public init() {}
    /// `public var disablesAnimations: Swift.Bool { get set }` (SwiftUICore.swiftinterface, in an iOS 16 extension; iOS 13 in Apple's docs)
    public var disablesAnimations: Bool = false
}
/// `public func withTransaction<Result>(_ transaction: SwiftUICore.Transaction, _ body: () throws -> Result) rethrows -> Result` (iOS 13)
public func withTransaction<Result>(_ transaction: Transaction, _ body: () throws -> Result) rethrows -> Result { try body() }
/// `@_alwaysEmitIntoClient public func withTransaction<R, V>(_ keyPath: Swift.WritableKeyPath<SwiftUICore.Transaction, V>, _ value: V, _ body: () throws -> R) rethrows -> R` (iOS 13)
public func withTransaction<R, V>(_ keyPath: WritableKeyPath<Transaction, V>, _ value: V, _ body: () throws -> R) rethrows -> R {
    var transaction = Transaction()
    transaction[keyPath: keyPath] = value
    return try withTransaction(transaction, body)
}
/// `@propertyWrapper @frozen struct GestureState<Value>: DynamicProperty` (iOS 13). Read-only to the view.
@propertyWrapper
public struct GestureState<Value>: DynamicProperty {
    public init(wrappedValue: Value) {}
    public init(initialValue: Value) {}
    public init(wrappedValue: Value, resetTransaction: Transaction) {}
    public var wrappedValue: Value { fatalError() }
    public var projectedValue: GestureState<Value> { self }
}
extension GestureState where Value: ExpressibleByNilLiteral {
    public init(resetTransaction: Transaction = Transaction()) {}
}
/// `@frozen struct GestureStateGesture<Base, State>: Gesture where Base: Gesture` (iOS 13)
nonisolated public struct GestureStateGesture<Base, State>: Gesture where Base: Gesture {
    public typealias Value = Base.Value
    public typealias Body = Never
}
extension Gesture {
    // `@inlinable public func updating<State>(_ state: GestureState<State>, body: @escaping (Self.Value, inout State, inout Transaction) -> Void) -> GestureStateGesture<Self, State>`
    nonisolated public func updating<State>(_ state: GestureState<State>, body: @escaping (Self.Value, inout State, inout Transaction) -> Void) -> GestureStateGesture<Self, State> { GestureStateGesture() }
}
/// `struct DragGesture: Gesture` (iOS 13); `Value.velocity` is iOS 17, @_alwaysEmitIntoClient.
nonisolated public struct DragGesture: Gesture {
    public struct Value: Equatable, Sendable {
        public var time: Date
        public var location: CGPoint
        public var startLocation: CGPoint
        public var translation: CGSize { .zero }
        public var velocity: CGSize { .zero }
        public var predictedEndLocation: CGPoint { .zero }
        public var predictedEndTranslation: CGSize { .zero }
    }
    public typealias Body = Never
    public var minimumDistance: CGFloat
    @_disfavoredOverload
    public init(minimumDistance: CGFloat = 10, coordinateSpace: CoordinateSpace = .local) { self.minimumDistance = minimumDistance }
    public init(minimumDistance: CGFloat = 10, coordinateSpace: some CoordinateSpaceProtocol = .local) { self.minimumDistance = minimumDistance }
}
nonisolated public struct SpatialTapGesture: Gesture {
    public struct Value: Equatable, Sendable {
        public var location: CGPoint
    }
    public typealias Body = Never
    public init(count: Int = 1, coordinateSpace: some CoordinateSpaceProtocol = .local) {}
    @_disfavoredOverload
    public init(count: Int = 1, coordinateSpace: CoordinateSpace = .local) {}
}

// MARK: - Haptics (iOS 17)

nonisolated public struct SensoryFeedback: Equatable, Sendable {
    public struct Weight: Equatable, Sendable {
        public static let light = Weight(), medium = Weight(), heavy = Weight()
    }
    public enum Flexibility: Equatable, Sendable { case rigid, solid, soft }
    public static let success = SensoryFeedback(), warning = SensoryFeedback(), error = SensoryFeedback(), selection = SensoryFeedback()
    public static func impact(weight: SensoryFeedback.Weight = .medium, intensity: Double = 1.0) -> SensoryFeedback { SensoryFeedback() }
    public static func impact(flexibility: SensoryFeedback.Flexibility, intensity: Double = 1.0) -> SensoryFeedback { SensoryFeedback() }
}

// MARK: - Layout containers

nonisolated public struct ZStack<Content>: _PrimitiveView where Content: View {
    public init(alignment: Alignment = .center, @ViewBuilder content: () -> Content) {}
}
nonisolated public struct VStack<Content>: _PrimitiveView where Content: View {
    public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {}
}
nonisolated public struct HStack<Content>: _PrimitiveView where Content: View {
    public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {}
}
nonisolated public struct GeometryReader<Content>: _PrimitiveView where Content: View {
    public init(@ViewBuilder content: @escaping (GeometryProxy) -> Content) {}
}
nonisolated public struct Spacer: _PrimitiveView, Sendable {
    public init(minLength: CGFloat? = nil) {}
}
nonisolated public struct ViewThatFits<Content>: _PrimitiveView where Content: View {
    public init(in axes: Axis.Set = [.horizontal, .vertical], @ViewBuilder content: () -> Content) {}
}
nonisolated public struct ScrollView<Content>: _PrimitiveView where Content: View {
    @_disfavoredOverload
    public init(_ axes: Axis.Set = .vertical, showsIndicators: Bool = true, @ViewBuilder content: () -> Content) {}
    public init(_ axes: Axis.Set = .vertical, @ViewBuilder content: () -> Content) {}
}
/// `@frozen struct Group<Content>`; View when Content: View
nonisolated public struct Group<Content> {}
extension Group: View, _PrimitiveView where Content: View {
    nonisolated public init(@ViewBuilder content: () -> Content) {}
}

nonisolated public struct GridItem: Equatable, Sendable {
    public enum Size: Equatable, Sendable {
        case fixed(CGFloat)
        case flexible(minimum: CGFloat = 10, maximum: CGFloat = .infinity)
        case adaptive(minimum: CGFloat, maximum: CGFloat = .infinity)
    }
    public init(_ size: GridItem.Size = .flexible(), spacing: CGFloat? = nil, alignment: Alignment? = nil) {}
}
nonisolated public struct LazyVGrid<Content>: _PrimitiveView where Content: View {
    public init(columns: [GridItem], alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, pinnedViews: PinnedScrollableViews = .init(), @ViewBuilder content: () -> Content) {}
}

/// `@preconcurrency protocol Layout: Sendable, Animatable`
/// Requirements as in SwiftUICore.swiftinterface (iOS 16): `associatedtype Cache = Void`,
/// `typealias Subviews = LayoutSubviews`, `makeCache(subviews:)` (defaulted where
/// `Cache == ()`), `sizeThatFits(proposal:subviews:cache:)`,
/// `placeSubviews(in:proposal:subviews:cache:)`. The rest have SDK defaults and
/// aren't declared here.
@preconcurrency public protocol Layout: Sendable, Animatable {
    associatedtype Cache = Void
    typealias Subviews = LayoutSubviews
    func makeCache(subviews: Self.Subviews) -> Self.Cache
    func sizeThatFits(proposal: ProposedViewSize, subviews: Self.Subviews, cache: inout Self.Cache) -> CGSize
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Self.Subviews, cache: inout Self.Cache)
}
extension Layout where Self.Cache == () {
    public func makeCache(subviews: Self.Subviews) -> Self.Cache { () }
}
extension Layout {
    public func callAsFunction<V>(@ViewBuilder _ content: () -> V) -> some View where V: View { _StubView() }
}
/// `@frozen struct ProposedViewSize: Equatable`
public struct ProposedViewSize: Equatable, Sendable {
    public var width: CGFloat?
    public var height: CGFloat?
    public static let zero = ProposedViewSize(width: 0, height: 0)
    public static let unspecified = ProposedViewSize(width: nil, height: nil)
    public static let infinity = ProposedViewSize(width: .infinity, height: .infinity)
    public init(width: CGFloat?, height: CGFloat?) { (self.width, self.height) = (width, height) }
    public init(_ size: CGSize) { self.init(width: size.width, height: size.height) }
    public func replacingUnspecifiedDimensions(by size: CGSize = CGSize(width: 10, height: 10)) -> CGSize {
        CGSize(width: width ?? size.width, height: height ?? size.height)
    }
}
/// `struct LayoutSubview: Equatable`
public struct LayoutSubview: Equatable {
    public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize { .zero }
    public func place(at position: CGPoint, anchor: UnitPoint = .topLeading, proposal: ProposedViewSize) {}
    public static func == (a: LayoutSubview, b: LayoutSubview) -> Bool { true }
}
/// `struct LayoutSubviews: Equatable, RandomAccessCollection, Sendable`
public struct LayoutSubviews: Equatable, RandomAccessCollection, Sendable {
    public typealias Element = LayoutSubview
    public typealias Index = Int
    public var startIndex: Int { 0 }
    public var endIndex: Int { 0 }
    public subscript(index: Int) -> LayoutSubview { LayoutSubview() }
}
nonisolated public struct AnyLayout: Layout, Sendable {
    public init<L>(_ layout: L) where L: Layout {}
    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { .zero }
    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {}
}
nonisolated public struct VStackLayout: Layout, Sendable {
    public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil) {}
    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { .zero }
    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {}
}
nonisolated public struct HStackLayout: Layout, Sendable {
    public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil) {}
    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { .zero }
    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {}
}

/// `struct ForEach<Data, ID, Content> where Data: RandomAccessCollection, ID: Hashable`
nonisolated public struct ForEach<Data, ID, Content> where Data: RandomAccessCollection, ID: Hashable {
    public var data: Data
    public var content: (Data.Element) -> Content
}
extension ForEach: View, _PrimitiveView where Content: View {
    public init(_ data: Data, id: KeyPath<Data.Element, ID>, @ViewBuilder content: @escaping (Data.Element) -> Content) { self.data = data; self.content = content }
    public init(_ data: Data, @ViewBuilder content: @escaping (Data.Element) -> Content) where ID == Data.Element.ID, Data.Element: Identifiable { self.data = data; self.content = content }
    public init(_ data: Range<Int>, @ViewBuilder content: @escaping (Int) -> Content) where Data == Range<Int>, ID == Int { self.data = data; self.content = content }
}

// MARK: - Controls

nonisolated public struct Button<Label>: _PrimitiveView where Label: View {
    @preconcurrency public init(action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> Label) {}
    @preconcurrency public init(role: ButtonRole?, action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> Label) {}
}
extension Button where Label == Text {
    @preconcurrency nonisolated public init(_ titleKey: LocalizedStringKey, action: @escaping @MainActor () -> Void) {}
    @_disfavoredOverload @preconcurrency nonisolated public init<S>(_ title: S, action: @escaping @MainActor () -> Void) where S: StringProtocol {}
    @preconcurrency nonisolated public init(_ titleKey: LocalizedStringKey, role: ButtonRole?, action: @escaping @MainActor () -> Void) {}
    @_disfavoredOverload @preconcurrency nonisolated public init<S>(_ title: S, role: ButtonRole?, action: @escaping @MainActor () -> Void) where S: StringProtocol {}
}

nonisolated public struct Label<Title, Icon>: _PrimitiveView where Title: View, Icon: View {
    public init(@ViewBuilder title: () -> Title, @ViewBuilder icon: () -> Icon) {}
}
extension Label where Title == Text, Icon == Image {
    nonisolated public init(_ titleKey: LocalizedStringKey, systemImage name: String) {}
    @_disfavoredOverload nonisolated public init<S>(_ title: S, systemImage name: String) where S: StringProtocol {}
}

// LabelStyle (iOS 14): the four built-in styles and View.labelStyle(_:).
@preconcurrency @MainActor public protocol LabelStyle {}
nonisolated public struct TitleOnlyLabelStyle: LabelStyle { public init() {} }
nonisolated public struct IconOnlyLabelStyle: LabelStyle { public init() {} }
nonisolated public struct TitleAndIconLabelStyle: LabelStyle { public init() {} }
nonisolated public struct DefaultLabelStyle: LabelStyle { public init() {} }
extension LabelStyle where Self == TitleOnlyLabelStyle { nonisolated public static var titleOnly: TitleOnlyLabelStyle { .init() } }
extension LabelStyle where Self == IconOnlyLabelStyle { nonisolated public static var iconOnly: IconOnlyLabelStyle { .init() } }
extension LabelStyle where Self == TitleAndIconLabelStyle { nonisolated public static var titleAndIcon: TitleAndIconLabelStyle { .init() } }
extension LabelStyle where Self == DefaultLabelStyle { nonisolated public static var automatic: DefaultLabelStyle { .init() } }
extension View {
    nonisolated public func labelStyle<S>(_ style: S) -> some View where S: LabelStyle { _StubView() }
}

nonisolated public struct Toggle<Label>: _PrimitiveView where Label: View {
    public init(isOn: Binding<Bool>, @ViewBuilder label: () -> Label) {}
}
extension Toggle where Label == Text {
    nonisolated public init(_ titleKey: LocalizedStringKey, isOn: Binding<Bool>) {}
    @_disfavoredOverload nonisolated public init<S>(_ title: S, isOn: Binding<Bool>) where S: StringProtocol {}
}

nonisolated public struct Picker<Label, SelectionValue, Content>: _PrimitiveView where Label: View, SelectionValue: Hashable, Content: View {
    public init(selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {}
}
extension Picker where Label == Text {
    nonisolated public init(_ titleKey: LocalizedStringKey, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content) {}
    @_disfavoredOverload nonisolated public init<S>(_ title: S, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content) where S: StringProtocol {}
}

nonisolated public struct SecureField<Label>: _PrimitiveView where Label: View {}
extension SecureField where Label == Text {
    nonisolated public init(_ titleKey: LocalizedStringKey, text: Binding<String>) {}
    @_disfavoredOverload nonisolated public init<S>(_ title: S, text: Binding<String>) where S: StringProtocol {}
}

/// `struct LabeledContent<Label, Content>`
nonisolated public struct LabeledContent<Label, Content> {}
extension LabeledContent: View, _PrimitiveView where Label: View, Content: View {}
extension LabeledContent where Label == Text, Content == Text {
    public init<S>(_ titleKey: LocalizedStringKey, value: S) where S: StringProtocol {}
    @_disfavoredOverload public init<S1, S2>(_ title: S1, value: S2) where S1: StringProtocol, S2: StringProtocol {}
}

nonisolated public struct Form<Content>: _PrimitiveView where Content: View {
    public init(@ViewBuilder content: () -> Content) {}
}

/// `struct Section<Parent, Content, Footer>`
nonisolated public struct Section<Parent, Content, Footer> {}
extension Section: View, _PrimitiveView where Parent: View, Content: View, Footer: View {
    public init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Parent, @ViewBuilder footer: () -> Footer) {}
}
extension Section where Parent: View, Content: View, Footer == EmptyView {
    public init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Parent) {}
}
extension Section where Parent == EmptyView, Content: View, Footer: View {
    public init(@ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {}
}
extension Section where Parent == EmptyView, Content: View, Footer == EmptyView {
    public init(@ViewBuilder content: () -> Content) {}
}

nonisolated public struct NavigationStack<Data, Root>: _PrimitiveView where Root: View {
    public init(@ViewBuilder root: () -> Root) where Data == NavigationPath {}
}

// MARK: - Sharing and rendering

/// CoreTransferable: `@preconcurrency protocol Transferable: Sendable`
@preconcurrency public protocol Transferable: Sendable {}
extension Never: Transferable {}
// CoreTransferable (Apple's documentation, not the cached interface): `extension URL: Transferable` (iOS 16)
extension URL: Transferable {}

nonisolated public struct SharePreview<Image, Icon> where Image: Transferable, Icon: Transferable {}
extension SharePreview where Image: Transferable, Icon == Never {
    public init(_ titleKey: LocalizedStringKey, image: Image) {}
    public init(_ title: Text, image: Image) {}
    @_disfavoredOverload public init<S>(_ title: S, image: Image) where S: StringProtocol {}
}

nonisolated public struct ShareLink<Data, PreviewImage, PreviewIcon, Label>: _PrimitiveView where Data: RandomAccessCollection, PreviewImage: Transferable, PreviewIcon: Transferable, Label: View, Data.Element: Transferable {
    public init<I>(item: I, subject: Text? = nil, message: Text? = nil, preview: SharePreview<PreviewImage, PreviewIcon>, @ViewBuilder label: () -> Label) where Data == CollectionOfOne<I>, I: Transferable {}
}

/// `final class ImageRenderer<Content> where Content: View` (Observable, ObservableObject)
final public class ImageRenderer<Content> where Content: View {
    @MainActor public init(content view: Content) {}
    @MainActor final public var content: Content { fatalError() }
    @MainActor final public var scale: CGFloat { get { 1 } set {} }
    @MainActor final public var isOpaque: Bool { get { false } set {} }
    @MainActor final public var uiImage: UIImage? { nil }
}

// MARK: - State and environment

public protocol DynamicProperty {}

/// `@frozen @propertyWrapper @dynamicMemberLookup struct Binding<Value>`: Sendable
@propertyWrapper @dynamicMemberLookup
public struct Binding<Value>: DynamicProperty, @unchecked Sendable {
    public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
    public var projectedValue: Binding<Value> { self }
    // H3 (backup SwiftUI.swift.before-h3): `@preconcurrency` and `@_inheritActorContext` on both
    // closures, as the cached iOS 26.2 interface has them (SwiftUICore.swiftinterface, line 11557),
    // so closures written on the main actor stay there.
    @preconcurrency public init(@_inheritActorContext get: @escaping @isolated(any) @Sendable () -> Value, @_inheritActorContext set: @escaping @isolated(any) @Sendable (Value) -> Void) {}
    public init(projectedValue: Binding<Value>) {}
    public static func constant(_ value: Value) -> Binding<Value> { fatalError() }
    public subscript<Subject>(dynamicMember keyPath: WritableKeyPath<Value, Subject>) -> Binding<Subject> { fatalError() }
}

/// `@frozen @propertyWrapper struct State<Value>`: DynamicProperty, Sendable
@propertyWrapper
public struct State<Value>: DynamicProperty, @unchecked Sendable {
    public init(wrappedValue value: Value) {}
    public init(initialValue value: Value) {}
    public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
    public var projectedValue: Binding<Value> { fatalError() }
}
extension State where Value: ExpressibleByNilLiteral {
    public init() {}
}

/// `@frozen @propertyWrapper struct AppStorage<Value>`: DynamicProperty, Sendable
@propertyWrapper
public struct AppStorage<Value>: DynamicProperty, @unchecked Sendable {
    public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
    public var projectedValue: Binding<Value> { fatalError() }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == Bool {}
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == Int {}
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == Double {}
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == String {}
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == URL {}
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == Data {}
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value: RawRepresentable, Value.RawValue == Int {}
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value: RawRepresentable, Value.RawValue == String {}
    public init(_ key: String, store: UserDefaults? = nil) where Value == String? {}
}

/// `@propertyWrapper struct ScaledMetric<Value> where Value: BinaryFloatingPoint`: Sendable
@propertyWrapper
public struct ScaledMetric<Value>: DynamicProperty, @unchecked Sendable where Value: BinaryFloatingPoint {
    public init(wrappedValue: Value, relativeTo textStyle: Font.TextStyle) {}
    public init(wrappedValue: Value) {}
    public var wrappedValue: Value { fatalError() }
}

/// `@dynamicMemberLookup @propertyWrapper struct Bindable<Value>`: Identifiable, Sendable
@propertyWrapper @dynamicMemberLookup
public struct Bindable<Value>: @unchecked Sendable {
    public var wrappedValue: Value
    public var projectedValue: Bindable<Value> { self }
    public subscript<Subject>(dynamicMember keyPath: ReferenceWritableKeyPath<Value, Subject>) -> Binding<Subject> { fatalError() }
    // bindable/init(wrappedvalue:): "Available when Value conforms to Observable"
    public init(wrappedValue: Value) where Value: AnyObject, Value: Observable { self.wrappedValue = wrappedValue }
    public init(_ wrappedValue: Value) where Value: AnyObject, Value: Observable { self.wrappedValue = wrappedValue }
}

/// `struct EnvironmentValues`
public struct EnvironmentValues: CustomStringConvertible {
    public init() {}
    public var description: String { "" }
    public var accessibilityReduceTransparency: Bool { false }
    public var accessibilityReduceMotion: Bool { false }
    public var colorSchemeContrast: ColorSchemeContrast { .standard }
    public var displayScale: CGFloat { get { 3 } set {} }
    public var isEnabled: Bool { get { true } set {} }
    public var scenePhase: ScenePhase { get { .active } set {} }
    public var dynamicTypeSize: DynamicTypeSize { get { .large } set {} }
    public var colorScheme: ColorScheme { get { .dark } set {} }
    public var dismiss: DismissAction { DismissAction() }
    @MainActor @preconcurrency public var openURL: OpenURLAction { get { OpenURLAction() } set {} }
    // SwiftUICore.swiftinterface (iOS 26.2 SDK): `public var legibilityWeight: SwiftUICore.LegibilityWeight? { get set }`
    public var legibilityWeight: LegibilityWeight? { get { nil } set {} }
    // SwiftUI: `var isLuminanceReduced: Bool { get set }` (Always On)
    public var isLuminanceReduced: Bool { get { false } set {} }
}

/// `@frozen @propertyWrapper struct Environment<Value>`: DynamicProperty, Sendable
@propertyWrapper
public struct Environment<Value>: DynamicProperty, @unchecked Sendable {
    public init(_ keyPath: KeyPath<EnvironmentValues, Value>) {}
    public init(_ objectType: Value.Type) where Value: AnyObject, Value: Observable {}
    public init<T>(_ objectType: T.Type) where Value == T?, T: AnyObject, T: Observable {}
    public var wrappedValue: Value { fatalError() }
}

@MainActor @preconcurrency
public struct DismissAction: Sendable {
    nonisolated init() {}
    @MainActor @preconcurrency public func callAsFunction() {}
}
@MainActor @preconcurrency
public struct OpenURLAction: Sendable {
    nonisolated init() {}
    @MainActor @preconcurrency public func callAsFunction(_ url: URL) {}
}

// MARK: - Button and picker styles

@MainActor @preconcurrency
public protocol ButtonStyle {
    associatedtype Body: View
    typealias Configuration = ButtonStyleConfiguration
    @ViewBuilder @MainActor @preconcurrency func makeBody(configuration: Self.Configuration) -> Self.Body
}
public struct ButtonStyleConfiguration {
    nonisolated public struct Label: _PrimitiveView {}
    public let role: ButtonRole?
    public let label: ButtonStyleConfiguration.Label
    public let isPressed: Bool
}

@MainActor @preconcurrency
public protocol PrimitiveButtonStyle {
    associatedtype Body: View
}
nonisolated public struct PlainButtonStyle: PrimitiveButtonStyle {
    public typealias Body = Never
    public init() {}
}
extension PrimitiveButtonStyle where Self == PlainButtonStyle {
    @MainActor @preconcurrency public static var plain: PlainButtonStyle { PlainButtonStyle() }
}

public protocol PickerStyle {}
nonisolated public struct SegmentedPickerStyle: PickerStyle { public init() {} }
extension PickerStyle where Self == SegmentedPickerStyle {
    public static var segmented: SegmentedPickerStyle { SegmentedPickerStyle() }
}
nonisolated public struct MenuPickerStyle: PickerStyle { public init() {} }
extension PickerStyle where Self == MenuPickerStyle {
    public static var menu: MenuPickerStyle { MenuPickerStyle() }
}
nonisolated public struct NavigationLinkPickerStyle: PickerStyle { public init() {} }
extension PickerStyle where Self == NavigationLinkPickerStyle {
    public static var navigationLink: NavigationLinkPickerStyle { NavigationLinkPickerStyle() }
}

// MARK: - Toolbars and navigation

@MainActor @preconcurrency
public protocol ToolbarContent {
    associatedtype Body: ToolbarContent
    @ToolbarContentBuilder @MainActor @preconcurrency var body: Self.Body { get }
}
extension Never: ToolbarContent {}
public protocol _PrimitiveToolbarContent: ToolbarContent where Body == Never {}
extension _PrimitiveToolbarContent {
    nonisolated public var body: Never { fatalError() }
}
nonisolated public struct TupleToolbarContent<T>: _PrimitiveToolbarContent {
    public init(_ value: T) {}
}

@resultBuilder
public struct ToolbarContentBuilder {
    public static func buildExpression<Content>(_ content: Content) -> Content where Content: ToolbarContent { content }
    public static func buildBlock<Content>(_ content: Content) -> Content where Content: ToolbarContent { content }
    @_disfavoredOverload
    public static func buildBlock<each Content>(_ content: repeat each Content) -> TupleToolbarContent<(repeat each Content)> where repeat each Content: ToolbarContent { TupleToolbarContent((repeat each content)) }
}

/// No Sendable conformance in the SDK.
nonisolated public struct ToolbarItemPlacement {
    nonisolated(unsafe) public static let automatic = ToolbarItemPlacement()
    nonisolated(unsafe) public static let principal = ToolbarItemPlacement()
    nonisolated(unsafe) public static let confirmationAction = ToolbarItemPlacement()
    nonisolated(unsafe) public static let cancellationAction = ToolbarItemPlacement()
    public static var topBarLeading: ToolbarItemPlacement { ToolbarItemPlacement() }
    public static var topBarTrailing: ToolbarItemPlacement { ToolbarItemPlacement() }
    // SwiftUI.swiftinterface (iOS 26.2 SDK), ToolbarItemPlacement: `@available(iOS 14.0, *)
    // @_alwaysEmitIntoClient public static var title: SwiftUI.ToolbarItemPlacement` (._title on
    // iOS 26, .principal before); developer.apple.com/documentation/swiftui/toolbaritemplacement/title
    public static var title: ToolbarItemPlacement { ToolbarItemPlacement() }
}
nonisolated public struct ToolbarPlacement {
    public static var automatic: ToolbarPlacement { ToolbarPlacement() }
    public static var navigationBar: ToolbarPlacement { ToolbarPlacement() }
}
nonisolated public struct ToolbarItem<ID, Content>: _PrimitiveToolbarContent where Content: View {}
extension ToolbarItem where ID == () {
    nonisolated public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) {}
}

public enum NavigationBarItem {
    public enum TitleDisplayMode: Hashable, Sendable { case automatic, inline, large }
}

// MARK: - App and scenes

@MainActor @preconcurrency
public protocol App {
    associatedtype Body: Scene
    @SceneBuilder @MainActor @preconcurrency var body: Self.Body { get }
    @MainActor @preconcurrency init()
}
extension App {
    @MainActor @preconcurrency public static func main() {}
}
@MainActor @preconcurrency
public protocol Scene {
    associatedtype Body: Scene
    @SceneBuilder @MainActor @preconcurrency var body: Self.Body { get }
}
extension Never: Scene {}
@resultBuilder
public struct SceneBuilder {
    public static func buildExpression<Content>(_ content: Content) -> Content where Content: Scene { content }
    public static func buildBlock<Content>(_ content: Content) -> Content where Content: Scene { content }
}
nonisolated public struct WindowGroup<Content>: Scene where Content: View {
    public typealias Body = Never
    public var body: Never { fatalError() }
    public init(@ViewBuilder content: () -> Content) {}
}

// MARK: - Previews

/// `@freestanding(declaration) macro Preview(_ name: String? = nil, @ViewBuilder body: @escaping @MainActor () -> any View)`.
/// check.sh rewrites `#Preview(...) {` to a call of this function, so the
/// preview's body is type-checked the way the macro's expansion would be.
@MainActor public func _harnessPreview(_ name: String? = nil, @ViewBuilder body: @escaping @MainActor () -> any View) -> Int { 0 }

// MARK: - View modifiers (`extension View`, all `nonisolated` in the SDK)

extension View {
    // Layout
    nonisolated public func frame(width: CGFloat? = nil, height: CGFloat? = nil, alignment: Alignment = .center) -> some View { _StubView() }
    nonisolated public func frame(minWidth: CGFloat? = nil, idealWidth: CGFloat? = nil, maxWidth: CGFloat? = nil, minHeight: CGFloat? = nil, idealHeight: CGFloat? = nil, maxHeight: CGFloat? = nil, alignment: Alignment = .center) -> some View { _StubView() }
    nonisolated public func aspectRatio(_ aspectRatio: CGFloat? = nil, contentMode: ContentMode) -> some View { _StubView() }
    nonisolated public func aspectRatio(_ aspectRatio: CGSize, contentMode: ContentMode) -> some View { _StubView() }
    nonisolated public func offset(_ offset: CGSize) -> some View { _StubView() }
    nonisolated public func offset(x: CGFloat = 0, y: CGFloat = 0) -> some View { _StubView() }
    nonisolated public func padding(_ insets: EdgeInsets) -> some View { _StubView() }
    nonisolated public func padding(_ length: CGFloat) -> some View { _StubView() }
    nonisolated public func padding(_ edges: Edge.Set = .all, _ length: CGFloat? = nil) -> some View { _StubView() }
    nonisolated public func fixedSize() -> some View { _StubView() }
    nonisolated public func fixedSize(horizontal: Bool, vertical: Bool) -> some View { _StubView() }
    // iOS 13 (SwiftUICore, @inlinable): layoutPriority(_ value: Double)
    nonisolated public func layoutPriority(_ value: Double) -> some View { _StubView() }
    nonisolated public func ignoresSafeArea(_ regions: SafeAreaRegions = .all, edges: Edge.Set = .all) -> some View { _StubView() }
    // iOS 14 (SwiftUICore): overlayPreferenceValue(_:alignment:_:); anchorPreference iOS 13
    nonisolated public func overlayPreferenceValue<K, V>(_ key: K.Type, alignment: Alignment = .center, @ViewBuilder _ transform: @escaping (K.Value) -> V) -> some View where K: PreferenceKey, V: View { _StubView() }
    nonisolated public func anchorPreference<A, K>(key _: K.Type = K.self, value: Anchor<A>.Source, transform: @escaping (Anchor<A>) -> K.Value) -> some View where K: PreferenceKey { _StubView() }
    // iOS 16, back-deployed (@_alwaysEmitIntoClient); transform is @Sendable, T: Equatable & Sendable
    @preconcurrency nonisolated public func onGeometryChange<T>(for type: T.Type, of transform: @escaping @Sendable (GeometryProxy) -> T, action: @escaping (_ newValue: T) -> Void) -> some View where T: Equatable, T: Sendable { _StubView() }
    nonisolated public func clipped(antialiased: Bool = false) -> some View { _StubView() }

    // Overlays and backgrounds
    // The iOS 13 view forms are soft-deprecated ("Use overlay(alignment:content:)");
    // a value that is both a View and a ShapeStyle (a gradient) compiles in Xcode,
    // so one overload must be disfavoured. Which one does not change any result type.
    @_disfavoredOverload nonisolated public func overlay<Overlay>(_ overlay: Overlay, alignment: Alignment = .center) -> some View where Overlay: View { _StubView() }
    nonisolated public func overlay<V>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View where V: View { _StubView() }
    // view/mask(alignment:_:) (iOS 15): `nonisolated func mask<Mask>(alignment: Alignment = .center,
    //   @ViewBuilder _ mask: () -> Mask) -> some View where Mask : View` (added 18 Dec 2026)
    nonisolated public func mask<Mask>(alignment: Alignment = .center, @ViewBuilder _ mask: () -> Mask) -> some View where Mask: View { _StubView() }
    nonisolated public func overlay<S>(_ style: S, ignoresSafeAreaEdges edges: Edge.Set = .all) -> some View where S: ShapeStyle { _StubView() }
    @_disfavoredOverload nonisolated public func background<Background>(_ background: Background, alignment: Alignment = .center) -> some View where Background: View { _StubView() }
    nonisolated public func background<V>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View where V: View { _StubView() }
    nonisolated public func background<S>(_ style: S, ignoresSafeAreaEdges edges: Edge.Set = .all) -> some View where S: ShapeStyle { _StubView() }

    // Layout (iOS 13)
    nonisolated public func alignmentGuide(_ g: HorizontalAlignment, computeValue: @escaping @Sendable (ViewDimensions) -> CGFloat) -> some View { _StubView() }
    nonisolated public func alignmentGuide(_ g: VerticalAlignment, computeValue: @escaping @Sendable (ViewDimensions) -> CGFloat) -> some View { _StubView() }
    nonisolated public func hidden() -> some View { _StubView() }

    // Rendering
    nonisolated public func opacity(_ opacity: Double) -> some View { _StubView() }
    nonisolated public func colorMultiply(_ color: Color) -> some View { _StubView() }
    nonisolated public func blur(radius: CGFloat, opaque: Bool = false) -> some View { _StubView() }
    nonisolated public func brightness(_ amount: Double) -> some View { _StubView() }
    nonisolated public func saturation(_ amount: Double) -> some View { _StubView() }
    nonisolated public func blendMode(_ blendMode: BlendMode) -> some View { _StubView() }
    nonisolated public func compositingGroup() -> some View { _StubView() }
    nonisolated public func clipShape<S>(_ shape: S, style: FillStyle = FillStyle()) -> some View where S: Shape { _StubView() }
    nonisolated public func shadow(color: Color = Color(.sRGBLinear, white: 0, opacity: 0.33), radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> some View { _StubView() }
    nonisolated public func rotationEffect(_ angle: Angle, anchor: UnitPoint = .center) -> some View { _StubView() }
    nonisolated public func rotation3DEffect(_ angle: Angle, axis: (x: CGFloat, y: CGFloat, z: CGFloat), anchor: UnitPoint = .center, anchorZ: CGFloat = 0, perspective: CGFloat = 1) -> some View { _StubView() }
    nonisolated public func scaleEffect(_ scale: CGSize, anchor: UnitPoint = .center) -> some View { _StubView() }
    nonisolated public func scaleEffect(_ s: CGFloat, anchor: UnitPoint = .center) -> some View { _StubView() }
    // SwiftUICore.swiftinterface: `scaleEffect(x: CGFloat = 1.0, y: CGFloat = 1.0, anchor: UnitPoint = .center)`
    nonisolated public func scaleEffect(x: CGFloat = 1.0, y: CGFloat = 1.0, anchor: UnitPoint = .center) -> some View { _StubView() }
    nonisolated public func layerEffect(_ shader: Shader, maxSampleOffset: CGSize, isEnabled: Bool = true) -> some View { _StubView() }
    nonisolated public func colorEffect(_ shader: Shader, isEnabled: Bool = true) -> some View { _StubView() }
    nonisolated public func preferredColorScheme(_ colorScheme: ColorScheme?) -> some View { _StubView() }
    nonisolated public func tint(_ tint: Color?) -> some View { _StubView() }
    nonisolated public func tint<S>(_ tint: S?) -> some View where S: ShapeStyle { _StubView() }
    @available(iOS 26.0, *)
    nonisolated public func glassEffect(_ glass: Glass = .regular, in shape: some Shape = DefaultGlassEffectShape()) -> some View { _StubView() }

    // Text
    nonisolated public func font(_ font: Font?) -> some View { _StubView() }
    nonisolated public func fontWeight(_ weight: Font.Weight?) -> some View { _StubView() }
    nonisolated public func foregroundStyle<S>(_ style: S) -> some View where S: ShapeStyle { _StubView() }
    nonisolated public func tracking(_ tracking: CGFloat) -> some View { _StubView() }
    nonisolated public func textCase(_ textCase: Text.Case?) -> some View { _StubView() }
    nonisolated public func italic(_ isActive: Bool = true) -> some View { _StubView() }
    nonisolated public func underline(_ isActive: Bool = true, pattern: Text.LineStyle.Pattern = .solid, color: Color? = nil) -> some View { _StubView() }
    nonisolated public func monospacedDigit() -> some View { _StubView() }
    nonisolated public func multilineTextAlignment(_ alignment: TextAlignment) -> some View { _StubView() }
    nonisolated public func lineLimit(_ number: Int?) -> some View { _StubView() }
    nonisolated public func lineLimit(_ limit: Int, reservesSpace: Bool) -> some View { _StubView() }
    nonisolated public func lineLimit(_ limit: ClosedRange<Int>) -> some View { _StubView() }
    nonisolated public func lineLimit(_ limit: PartialRangeFrom<Int>) -> some View { _StubView() }
    nonisolated public func lineLimit(_ limit: PartialRangeThrough<Int>) -> some View { _StubView() }
    nonisolated public func minimumScaleFactor(_ factor: CGFloat) -> some View { _StubView() }
    nonisolated public func dynamicTypeSize(_ size: DynamicTypeSize) -> some View { _StubView() }
    nonisolated public func dynamicTypeSize<T>(_ range: T) -> some View where T: RangeExpression, T.Bound == DynamicTypeSize { _StubView() }
    nonisolated public func textInputAutocapitalization(_ autocapitalization: TextInputAutocapitalization?) -> some View { _StubView() }
    nonisolated public func autocorrectionDisabled(_ disable: Bool = true) -> some View { _StubView() }

    // Interaction
    nonisolated public func allowsHitTesting(_ enabled: Bool) -> some View { _StubView() }
    nonisolated public func disabled(_ disabled: Bool) -> some View { _StubView() }
    nonisolated public func contentShape<S>(_ shape: S, eoFill: Bool = false) -> some View where S: Shape { _StubView() }
    nonisolated public func simultaneousGesture<T>(_ gesture: T, including mask: GestureMask = .all) -> some View where T: Gesture { _StubView() }
    nonisolated public func gesture<T>(_ gesture: T, including mask: GestureMask = .all) -> some View where T: Gesture { _StubView() }
    nonisolated public func onTapGesture(count: Int = 1, perform action: @escaping () -> Void) -> some View { _StubView() }
    nonisolated public func sensoryFeedback<T>(_ feedback: SensoryFeedback, trigger: T) -> some View where T: Equatable { _StubView() }
    nonisolated public func sensoryFeedback<T>(_ feedback: SensoryFeedback, trigger: T, condition: @escaping (T, T) -> Bool) -> some View where T: Equatable { _StubView() }
    nonisolated public func buttonStyle<S>(_ style: S) -> some View where S: ButtonStyle { _StubView() }
    nonisolated public func buttonStyle<S>(_ style: S) -> some View where S: PrimitiveButtonStyle { _StubView() }
    nonisolated public func pickerStyle<S>(_ style: S) -> some View where S: PickerStyle { _StubView() }
    nonisolated public func tag<V>(_ tag: V, includeOptional: Bool = true) -> some View where V: Hashable { _StubView() }

    // Animation
    nonisolated public func animation<V>(_ animation: Animation?, value: V) -> some View where V: Equatable { _StubView() }
    nonisolated public func transition(_ t: AnyTransition) -> some View { _StubView() }
    nonisolated public func transition<T>(_ transition: T) -> some View where T: Transition { _StubView() }

    // Lifecycle and state
    nonisolated public func onAppear(perform action: (() -> Void)? = nil) -> some View { _StubView() }
    nonisolated public func onDisappear(perform action: (() -> Void)? = nil) -> some View { _StubView() }
    nonisolated public func onChange<V>(of value: V, initial: Bool = false, _ action: @escaping () -> Void) -> some View where V: Equatable { _StubView() }
    nonisolated public func onChange<V>(of value: V, initial: Bool = false, _ action: @escaping (_ oldValue: V, _ newValue: V) -> Void) -> some View where V: Equatable { _StubView() }
    // iOS 26.2 spelling (the iOS 26.4 docs add name:file:line:). `@_inheritActorContext`
    // is underscored, so the docs omit it; without it no `.task` body could touch view state.
    nonisolated public func task(priority: TaskPriority = .userInitiated, @_inheritActorContext _ action: sending @escaping @isolated(any) () async -> Void) -> some View { _StubView() }
    nonisolated public func task<T>(id value: T, priority: TaskPriority = .userInitiated, @_inheritActorContext _ action: sending @escaping @isolated(any) () async -> Void) -> some View where T: Equatable { _StubView() }
    nonisolated public func environment<T>(_ object: T?) -> some View where T: AnyObject, T: Observable { _StubView() }
    nonisolated public func environment<V>(_ keyPath: WritableKeyPath<EnvironmentValues, V>, _ value: V) -> some View { _StubView() }

    // Accessibility
    nonisolated public func accessibilityHidden(_ hidden: Bool) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { fatalError() }
    nonisolated public func accessibilityElement(children: AccessibilityChildBehavior = .ignore) -> some View { _StubView() }
    // swiftui/view/accessibilityidentifier(_:) (iOS 14.0)
    nonisolated public func accessibilityIdentifier(_ identifier: String) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { fatalError() }
    nonisolated public func accessibilityLabel(_ label: Text) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { fatalError() }
    nonisolated public func accessibilityLabel(_ labelKey: LocalizedStringKey) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { fatalError() }
    @_disfavoredOverload nonisolated public func accessibilityLabel<S>(_ label: S) -> ModifiedContent<Self, AccessibilityAttachmentModifier> where S: StringProtocol { fatalError() }
    nonisolated public func accessibilityHint(_ hint: Text) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { fatalError() }
    nonisolated public func accessibilityHint(_ hintKey: LocalizedStringKey) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { fatalError() }
    @_disfavoredOverload nonisolated public func accessibilityHint<S>(_ hint: S) -> ModifiedContent<Self, AccessibilityAttachmentModifier> where S: StringProtocol { fatalError() }
    nonisolated public func accessibilityValue(_ valueDescription: Text) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { fatalError() }
    nonisolated public func accessibilityValue(_ valueKey: LocalizedStringKey) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { fatalError() }
    @_disfavoredOverload nonisolated public func accessibilityValue<S>(_ value: S) -> ModifiedContent<Self, AccessibilityAttachmentModifier> where S: StringProtocol { fatalError() }
    nonisolated public func accessibilityAction(_ actionKind: AccessibilityActionKind = .default, _ handler: @escaping () -> Void) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { fatalError() }
    nonisolated public func accessibilityAdjustableAction(_ handler: @escaping (AccessibilityAdjustmentDirection) -> Void) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { fatalError() }
    nonisolated public func accessibilityAddTraits(_ traits: AccessibilityTraits) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { fatalError() }
    nonisolated public func accessibilityInputLabels(_ inputLabels: [Text]) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { fatalError() }
    nonisolated public func accessibilityInputLabels(_ inputLabelKeys: [LocalizedStringKey]) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { fatalError() }
    @_disfavoredOverload nonisolated public func accessibilityInputLabels<S>(_ inputLabels: [S]) -> ModifiedContent<Self, AccessibilityAttachmentModifier> where S: StringProtocol { fatalError() }
    // iOS 15
    nonisolated public func accessibilityFocused(_ condition: AccessibilityFocusState<Bool>.Binding) -> some View { _StubView() }

    // Presentation
    nonisolated public func sheet<Content>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> Content) -> some View where Content: View { _StubView() }
    nonisolated public func sheet<Item, Content>(item: Binding<Item?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (Item) -> Content) -> some View where Item: Identifiable, Content: View { _StubView() }
    nonisolated public func presentationBackground<S>(_ style: S) -> some View where S: ShapeStyle { _StubView() }
    nonisolated public func presentationDetents(_ detents: Set<PresentationDetent>) -> some View { _StubView() }
    nonisolated public func confirmationDialog<A, M>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M) -> some View where A: View, M: View { _StubView() }
    @_disfavoredOverload nonisolated public func confirmationDialog<S, A, M>(_ title: S, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M) -> some View where S: StringProtocol, A: View, M: View { _StubView() }

    // Scrolling and lists
    nonisolated public func scrollIndicators(_ visibility: ScrollIndicatorVisibility, axes: Axis.Set = [.vertical, .horizontal]) -> some View { _StubView() }
    nonisolated public func scrollBounceBehavior(_ behavior: ScrollBounceBehavior, axes: Axis.Set = [.vertical]) -> some View { _StubView() }
    nonisolated public func scrollContentBackground(_ visibility: Visibility) -> some View { _StubView() }
    // iOS 16: scrollDisabled(_:) (SwiftUI.swiftinterface: View extension, iOS 16.0)
    nonisolated public func scrollDisabled(_ disabled: Bool) -> some View { _StubView() }
    // iOS 17.0: scrollIndicatorsFlash(trigger:) and scrollIndicatorsFlash(onAppear:)
    nonisolated public func scrollIndicatorsFlash(trigger value: some Equatable) -> some View { _StubView() }
    nonisolated public func scrollIndicatorsFlash(onAppear: Bool) -> some View { _StubView() }
    // iOS 13.0+: func statusBarHidden(_ hidden: Bool = true) -> some View
    nonisolated public func statusBarHidden(_ hidden: Bool = true) -> some View { _StubView() }
    // iOS 16.0+: func persistentSystemOverlays(_ visibility: Visibility) -> some View
    nonisolated public func persistentSystemOverlays(_ visibility: Visibility) -> some View { _StubView() }
    nonisolated public func listRowBackground<V>(_ view: V?) -> some View where V: View { _StubView() }
    nonisolated public func listRowInsets(_ insets: EdgeInsets?) -> some View { _StubView() }

    // Navigation and toolbars
    nonisolated public func navigationTitle(_ title: Text) -> some View { _StubView() }
    nonisolated public func navigationTitle(_ titleKey: LocalizedStringKey) -> some View { _StubView() }
    @_disfavoredOverload nonisolated public func navigationTitle<S>(_ title: S) -> some View where S: StringProtocol { _StubView() }
    nonisolated public func navigationBarTitleDisplayMode(_ displayMode: NavigationBarItem.TitleDisplayMode) -> some View { _StubView() }
    // iOS 16
    nonisolated public func navigationDestination<V>(isPresented: Binding<Bool>, @ViewBuilder destination: () -> V) -> some View where V: View { _StubView() }
    nonisolated public func toolbarBackground<S>(_ style: S, for bars: ToolbarPlacement...) -> some View where S: ShapeStyle { _StubView() }
    nonisolated public func toolbarBackground(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View { _StubView() }
    nonisolated public func toolbar<Content>(@ViewBuilder content: () -> Content) -> some View where Content: View { _StubView() }
    nonisolated public func toolbar<Content>(@ToolbarContentBuilder content: () -> Content) -> some View where Content: ToolbarContent { _StubView() }
}

// MARK: - Added for the harbour, H3 (backup: SwiftUI.swift.before-h3)

// From the cached iOS 26.2 interface (scratchpad/sdkiface/SwiftUI.swiftinterface, line 22626):
// `@preconcurrency @MainActor public protocol UIViewRepresentable : View where Self.Body == Never`,
// its requirements (makeUIView, updateUIView, static dismantleUIView, makeCoordinator), the
// default `dismantleUIView` and, where Coordinator == (), `makeCoordinator`; and
// `@preconcurrency @MainActor public struct UIViewRepresentableContext<Representable>` (line 22680).
@MainActor @preconcurrency
public protocol UIViewRepresentable: View where Self.Body == Never {
    associatedtype UIViewType: UIView
    func makeUIView(context: Self.Context) -> Self.UIViewType
    func updateUIView(_ uiView: Self.UIViewType, context: Self.Context)
    static func dismantleUIView(_ uiView: Self.UIViewType, coordinator: Self.Coordinator)
    associatedtype Coordinator = Void
    func makeCoordinator() -> Self.Coordinator
    typealias Context = UIViewRepresentableContext<Self>
}
extension UIViewRepresentable where Self.Coordinator == () {
    public func makeCoordinator() -> Self.Coordinator { () }
}
extension UIViewRepresentable {
    public static func dismantleUIView(_ uiView: Self.UIViewType, coordinator: Self.Coordinator) {}
    nonisolated public var body: Never { fatalError() }
}
@MainActor @preconcurrency
public struct UIViewRepresentableContext<Representable> where Representable: UIViewRepresentable {
    public let coordinator: Representable.Coordinator
    public var environment: EnvironmentValues { fatalError() }
}

// SwiftUI.swiftinterface 5266: `@MainActor @preconcurrency public struct TextField<Label> : View where Label : View`
// (not Sendable); 5380: `init<S>(_ title: S, text: Binding<String>) where S : StringProtocol`;
// 5304: `init<S>(_ title: S, text: Binding<String>, axis: Axis) where S : StringProtocol` (iOS 16).
@MainActor @preconcurrency
public struct TextField<Label>: _PrimitiveView where Label: View {}
extension TextField where Label == Text {
    @_disfavoredOverload nonisolated public init<S>(_ title: S, text: Binding<String>) where S: StringProtocol {}
    @_disfavoredOverload nonisolated public init<S>(_ title: S, text: Binding<String>, axis: Axis) where S: StringProtocol {}
}

// SwiftUI.swiftinterface 11362: `public struct NavigationLink<Label, Destination> : View`;
// 11363: `init(@ViewBuilder destination: () -> Destination, @ViewBuilder label: () -> Label)` (iOS 16).
@MainActor @preconcurrency
public struct NavigationLink<Label, Destination>: _PrimitiveView where Label: View, Destination: View {
    public init(@ViewBuilder destination: () -> Destination, @ViewBuilder label: () -> Label) {}
}

// SwiftUI.swiftinterface 19372: `@frozen public struct ScrollViewReader<Content> : View`,
// `init(@ViewBuilder content: @escaping (ScrollViewProxy) -> Content)`; 19387: `public struct ScrollViewProxy`
// (Sendable unavailable), `func scrollTo<ID>(_ id: ID, anchor: UnitPoint? = nil) where ID : Hashable`.
@MainActor @preconcurrency
public struct ScrollViewReader<Content>: _PrimitiveView where Content: View {
    public var content: (ScrollViewProxy) -> Content
    public init(@ViewBuilder content: @escaping (ScrollViewProxy) -> Content) { self.content = content }
}
public struct ScrollViewProxy {
    public func scrollTo<ID>(_ id: ID, anchor: UnitPoint? = nil) where ID: Hashable {}
}

// SwiftUICore.swiftinterface 1275: `@frozen public enum HorizontalEdge : Int8, CaseIterable, Codable`
public enum HorizontalEdge: Int8, CaseIterable, Codable, Sendable {
    case leading, trailing
}

// SwiftUICore.swiftinterface 6463: `public enum Interpolation : Sendable` (none, low, medium, high);
// 6481: `public func interpolation(_ interpolation: Image.Interpolation) -> Image`
extension Image {
    public enum Interpolation: Hashable, Sendable { case none, low, medium, high }
    public func interpolation(_ interpolation: Image.Interpolation) -> Image { self }
}

extension View {
    // SwiftUI.swiftinterface 16419: `nonisolated public func swipeActions<T>(edge: HorizontalEdge = .trailing,
    //   allowsFullSwipe: Bool = true, @ViewBuilder content: () -> T) -> some View where T : View` (iOS 15)
    nonisolated public func swipeActions<T>(edge: HorizontalEdge = .trailing, allowsFullSwipe: Bool = true, @ViewBuilder content: () -> T) -> some View where T: View { _StubView() }
    // 9896: `nonisolated public func contextMenu<MenuItems>(@ViewBuilder menuItems: () -> MenuItems) -> some View where MenuItems : View`
    nonisolated public func contextMenu<MenuItems>(@ViewBuilder menuItems: () -> MenuItems) -> some View where MenuItems: View { _StubView() }
    // 24795: `nonisolated public func accessibilityAction(named name: Text, _ handler: @escaping () -> Void)
    //   -> ModifiedContent<Self, AccessibilityAttachmentModifier>`
    nonisolated public func accessibilityAction(named name: Text, _ handler: @escaping () -> Void) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { fatalError() }
    // 16790: `@inlinable nonisolated public func accessibilityIgnoresInvertColors(_ active: Bool = true) -> some View`
    nonisolated public func accessibilityIgnoresInvertColors(_ active: Bool = true) -> some View { _StubView() }
    // swiftui/view/accessibilityshowslargecontentviewer(_:), iOS 15.0: `nonisolated func
    //   accessibilityShowsLargeContentViewer<V>(@ContentBuilder _ largeContentView: () -> V) -> some View where V : View`
    //   (`@ContentBuilder` written as the iOS 26.2 SDK has it, `@ViewBuilder`).
    nonisolated public func accessibilityShowsLargeContentViewer<V>(@ViewBuilder _ largeContentView: () -> V) -> some View where V: View { _StubView() }
    // swiftui/view/accessibilityshowslargecontentviewer(), iOS 15.0: `nonisolated func accessibilityShowsLargeContentViewer() -> some View`
    nonisolated public func accessibilityShowsLargeContentViewer() -> some View { _StubView() }
    // SwiftUICore.swiftinterface 18664: `@inlinable nonisolated public func id<ID>(_ id: ID) -> some View where ID : Hashable`
    nonisolated public func id<ID>(_ id: ID) -> some View where ID: Hashable { _StubView() }
    // SwiftUICore.swiftinterface 7476: `@inlinable nonisolated public func scaledToFit() -> some View`
    nonisolated public func scaledToFit() -> some View { _StubView() }
    // developer.apple.com/documentation/swiftui/view/scaledtofill() (JSON read 18 Dec 2026):
    // `nonisolated func scaledToFill() -> some View`, iOS 13.
    nonisolated public func scaledToFill() -> some View { _StubView() }
    // SwiftUICore.swiftinterface 5637: `@inlinable nonisolated public func position(x: CGFloat = 0, y: CGFloat = 0) -> some View`
    nonisolated public func position(x: CGFloat = 0, y: CGFloat = 0) -> some View { _StubView() }
}

/// `protocol EnvironmentKey`
public protocol EnvironmentKey {
    associatedtype Value
    static var defaultValue: Value { get }
}
extension EnvironmentValues {
    public subscript<K: EnvironmentKey>(key: K.Type) -> K.Value {
        get { K.defaultValue }
        set {}
    }
}

extension View {
    /// `nonisolated func onOpenURL(perform action: @escaping (URL) -> ()) -> some View`
    nonisolated public func onOpenURL(perform action: @escaping (URL) -> ()) -> some View { _StubView() }
}

extension View {
    /// `nonisolated func background<S, T>(_ style: S, in shape: T, fillStyle: FillStyle = FillStyle()) -> some View where S : ShapeStyle, T : Shape`
    nonisolated public func background<S: ShapeStyle, T: Shape>(_ style: S, in shape: T, fillStyle: FillStyle = FillStyle()) -> some View { _StubView() }
}
