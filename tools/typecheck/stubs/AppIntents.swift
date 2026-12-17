// AppIntents, as far as Binnacle's control uses it. Signatures from
// developer.apple.com (iOS 26 SDK docs): AppIntent, OpenIntent, AppEnum,
// Parameter, IntentResult, IntentDescription, TypeDisplayRepresentation,
// DisplayRepresentation; LocalizedStringResource is Foundation's on Darwin.
import Foundation

/// `struct LocalizedStringResource`: ExpressibleByStringInterpolation, Sendable (Foundation, iOS 16+)
public struct LocalizedStringResource: ExpressibleByStringInterpolation, Hashable, Sendable {
    public init(stringLiteral value: String) {}
    public init(stringInterpolation: DefaultStringInterpolation) {}
}

/// `struct IntentDescription`: Sendable
public struct IntentDescription: ExpressibleByStringLiteral, Sendable {
    public init(_ descriptionText: LocalizedStringResource, categoryName: LocalizedStringResource? = nil, searchKeywords: [LocalizedStringResource] = []) {}
    public init(stringLiteral value: String) {}
}

/// `struct TypeDisplayRepresentation`: ExpressibleByStringLiteral, Sendable
public struct TypeDisplayRepresentation: ExpressibleByStringInterpolation, Sendable {
    public init(name: LocalizedStringResource) {}
    public init(stringLiteral value: String) {}
    public init(stringInterpolation: DefaultStringInterpolation) {}
}

/// `struct DisplayRepresentation`: ExpressibleByStringInterpolation, Sendable
public struct DisplayRepresentation: ExpressibleByStringInterpolation, Sendable {
    public init(title: LocalizedStringResource, subtitle: LocalizedStringResource? = nil) {}
    public init(stringLiteral value: String) {}
    public init(stringInterpolation: DefaultStringInterpolation) {}
}

/// `protocol IntentResult`: Sendable
public protocol IntentResult: Sendable {}
public struct _IntentResultValue: IntentResult {}
extension IntentResult where Self == _IntentResultValue {
    /// `static func result() -> some IntentResult`
    public static func result() -> _IntentResultValue { _IntentResultValue() }
}

/// `protocol AppValue`, `protocol StaticDisplayRepresentable`
public protocol _IntentValue: Sendable {}
public protocol AppValue: _IntentValue {}
public protocol StaticDisplayRepresentable {
    static var typeDisplayRepresentation: TypeDisplayRepresentation { get }
}

/// `protocol AppEnum`: AppValue, CaseIterable, RawRepresentable, StaticDisplayRepresentable
public protocol AppEnum: AppValue, CaseIterable, RawRepresentable, StaticDisplayRepresentable where Self: Hashable {
    static var caseDisplayRepresentations: [Self: DisplayRepresentation] { get }
}

/// `@propertyWrapper final class IntentParameter<Value>`, spelled `@Parameter`
@propertyWrapper
public final class IntentParameter<Value: Sendable>: @unchecked Sendable {
    private var value: Value?
    public var wrappedValue: Value {
        get { value! }
        set { value = newValue }
    }
    public init(title: LocalizedStringResource, description: LocalizedStringResource? = nil) {}
    public init(title: LocalizedStringResource, description: LocalizedStringResource? = nil, default defaultValue: Value) { value = defaultValue }
}
public typealias Parameter = IntentParameter

/// `protocol AppIntent`: PersistentlyIdentifiable, Sendable, _SupportsAppDependencies
public protocol AppIntent: Sendable {
    associatedtype PerformResult: IntentResult
    static var title: LocalizedStringResource { get }
    static var description: IntentDescription { get }
    init()
    func perform() async throws -> PerformResult
}
extension AppIntent {
    public static var description: IntentDescription { IntentDescription(stringLiteral: "") }
}

/// `protocol OpenIntent`: SystemIntent; "The system automatically brings your app to the foreground"
public protocol OpenIntent: AppIntent {
    associatedtype Value: _IntentValue
    var target: Value { get set }
}
