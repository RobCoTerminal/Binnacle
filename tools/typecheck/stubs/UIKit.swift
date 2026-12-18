// UIKit stand-in: only what the app uses, with the iOS 26 SDK's signatures
// (developer.apple.com/documentation/uikit/...).
@_exported import FoundationGaps
// UIKit brings QuartzCore with it (UIView.layer is a CALayer). Added for the
// harbour, H3; check.sh now builds QuartzCore before UIKit.
@_exported import QuartzCore
// For UIFont's toll-free bridge to CTFont (the share cards, 18 Dec 2026). Not
// re-exported: a file that names CTFont imports CoreText, as on Darwin.
import CoreText

// uikit/uifeedbackgenerator: @MainActor class, Sendable
@MainActor open class UIFeedbackGenerator: NSObject, @unchecked Sendable {
    nonisolated public override init() { super.init() }
    open func prepare() {}
}

// uikit/uiimpactfeedbackgenerator
@MainActor open class UIImpactFeedbackGenerator: UIFeedbackGenerator, @unchecked Sendable {
    public enum FeedbackStyle: Int, @unchecked Sendable {
        case light = 0, medium = 1, heavy = 2, soft = 3, rigid = 4
    }
    public init(style: UIImpactFeedbackGenerator.FeedbackStyle) { super.init() }
    open func impactOccurred() {}
    open func impactOccurred(intensity: CGFloat) {}
}

// uikit/uiselectionfeedbackgenerator
@MainActor open class UISelectionFeedbackGenerator: UIFeedbackGenerator, @unchecked Sendable {
    open func selectionChanged() {}
}

// uikit/uinotificationfeedbackgenerator
@MainActor open class UINotificationFeedbackGenerator: UIFeedbackGenerator, @unchecked Sendable {
    public enum FeedbackType: Int, @unchecked Sendable {
        case success = 0, warning = 1, error = 2
    }
    open func notificationOccurred(_ notificationType: UINotificationFeedbackGenerator.FeedbackType) {}
}

// uikit/uiapplication: @MainActor class; `nonisolated class let openSettingsURLString: String`
@MainActor open class UIApplication: NSObject, @unchecked Sendable {
    nonisolated public static let openSettingsURLString: String = "app-settings:"
    // --- Added for the harbour, H3 (backup: UIKit.swift.before-h3). ---
    // uikit/uiapplication/shared (iOS 2): `class var shared: UIApplication { get }`,
    // saved at scratchpad/h3/docs2/uikit_uiapplication_shared.json.
    open class var shared: UIApplication { UIApplication() }
    // uikit/uiapplication/isidletimerdisabled (iOS 2): `var isIdleTimerDisabled: Bool { get set }`,
    // saved at scratchpad/h3/docs/uikit_uiapplication_isidletimerdisabled.json.
    open var isIdleTimerDisabled: Bool = false
}

// uikit/uiimage: class UIImage, Sendable
open class UIImage: NSObject, @unchecked Sendable {
    public override init() { super.init() }
    // --- Added for the harbour, H3 (backup: UIKit.swift.before-h3). ---
    // uikit/uiimage/init(cgimage:scale:orientation:)-2ouhh (iOS 4):
    //   `init(cgImage: CGImage, scale: CGFloat, orientation: UIImage.Orientation)`
    // uikit/uiimage/orientation: `enum Orientation` (Int raw values, Sendable).
    // Saved at scratchpad/h3/docs3/uikit_uiimage_*.json.
    public init(cgImage: CGImage, scale: CGFloat, orientation: UIImage.Orientation) { super.init() }
    // uikit/uiimage/init(named:): `init?(named name: String)` (iOS 2)
    public init?(named name: String) { return nil }
    public enum Orientation: Int, @unchecked Sendable {
        case up = 0, down = 1, left = 2, right = 3, upMirrored = 4, downMirrored = 5, leftMirrored = 6, rightMirrored = 7
    }
}
// uikit/uiimage/pngdata(): `func pngData() -> Data?` (iOS 2; a function in UIKit's Swift overlay)
extension UIImage {
    public func pngData() -> Data? { nil }
}
// uikit/uiimage/cgimage: `var cgImage: CGImage? { get }` (iOS 2)
extension UIImage {
    public var cgImage: CGImage? { nil }
}

// uikit/uicolor
open class UIColor: NSObject, @unchecked Sendable {}

// uikit/uiaccessibility: `UIAccessibility.post(notification:argument:)` (iOS 3,
// Swift name since iOS 12), `UIAccessibility.Notification.announcement`.
// Stubbed @MainActor, the stricter reading; the app calls it from the main actor.
public enum UIAccessibility {
    public struct Notification: Hashable, RawRepresentable, @unchecked Sendable {
        public let rawValue: UInt32
        public init(rawValue: UInt32) { self.rawValue = rawValue }
        public static let announcement = Notification(rawValue: 1008)
        public static let layoutChanged = Notification(rawValue: 1001)
        public static let screenChanged = Notification(rawValue: 1000)
    }
    @MainActor public static func post(notification: UIAccessibility.Notification, argument: Any?) {}
}

// uikit/nsattributedstring/key/accessibilityspeechqueueannouncement (iOS 11.0):
// `static let accessibilitySpeechQueueAnnouncement: NSAttributedString.Key`
// (UIAccessibilitySpeechAttributeQueueAnnouncement); its value is an NSNumber
// holding a Bool: true queues the announcement behind speech under way.
extension NSAttributedString.Key {
    public static let accessibilitySpeechQueueAnnouncement = NSAttributedString.Key(rawValue: "UIAccessibilitySpeechAttributeQueueAnnouncement")
}

// --- Added for the type specimen (backup: UIKit.swift.before-typespec). ---

// uikit/uifont: `class UIFont` (iOS 2), Sendable; not main-actor isolated.
// uikit/uifont/init(name:size:): `init?(name fontName: String, size fontSize: CGFloat)` (iOS 2)
// uikit/uifont/textstyle: `struct TextStyle`: Hashable, RawRepresentable, Sendable
//
// Added for the share cards (18 Dec 2026), from the uikit/uifont/...json pages
// fetched that day:
// - toll-free bridged with CTFont (`uiFont as CTFont`), modelled as a subclass;
// - init(descriptor:size:): `init(descriptor: UIFontDescriptor, size pointSize: CGFloat)` (iOS 7)
// - systemfont(ofsize:weight:): `class func systemFont(ofSize fontSize: CGFloat, weight: UIFont.Weight) -> UIFont` (iOS 8.2)
// - systemfont(ofsize:weight:width:): `class func systemFont(ofSize fontSize: CGFloat,
//   weight: UIFont.Weight, width: UIFont.Width) -> UIFont` (iOS 16)
// - pointsize: `var pointSize: CGFloat { get }` (iOS 2); fontdescriptor:
//   `var fontDescriptor: UIFontDescriptor { get }` (iOS 7)
// - weight: `struct Weight` (Comparable, Hashable, RawRepresentable, Sendable);
//   width: `struct Width` (the same), width/expanded: `static let expanded: UIFont.Width` (iOS 16).
//   Their raw values here are placeholders.
open class UIFont: CTFont, @unchecked Sendable {
    public init?(name fontName: String, size fontSize: CGFloat) { super.init() }
    public init(descriptor: UIFontDescriptor, size pointSize: CGFloat) { super.init() }
    open class func systemFont(ofSize fontSize: CGFloat, weight: UIFont.Weight) -> UIFont { UIFont(descriptor: UIFontDescriptor(), size: fontSize) }
    open class func systemFont(ofSize fontSize: CGFloat, weight: UIFont.Weight, width: UIFont.Width) -> UIFont { UIFont(descriptor: UIFontDescriptor(), size: fontSize) }
    open var pointSize: CGFloat { 0 }
    open var fontDescriptor: UIFontDescriptor { UIFontDescriptor() }
    public struct Weight: Hashable, Comparable, RawRepresentable, Sendable {
        public let rawValue: CGFloat
        public init(_ rawValue: CGFloat) { self.rawValue = rawValue }
        public init(rawValue: CGFloat) { self.rawValue = rawValue }
        public static func < (a: Weight, b: Weight) -> Bool { a.rawValue < b.rawValue }
        public static let ultraLight = Weight(-0.8), thin = Weight(-0.6), light = Weight(-0.4), regular = Weight(0)
        public static let medium = Weight(0.23), semibold = Weight(0.3), bold = Weight(0.4), heavy = Weight(0.56), black = Weight(0.62)
    }
    public struct Width: Hashable, Comparable, RawRepresentable, Sendable {
        public let rawValue: CGFloat
        public init(_ rawValue: CGFloat) { self.rawValue = rawValue }
        public init(rawValue: CGFloat) { self.rawValue = rawValue }
        public static func < (a: Width, b: Width) -> Bool { a.rawValue < b.rawValue }
        public static let compressed = Width(-0.3), condensed = Width(-0.2), standard = Width(0), expanded = Width(0.2)
    }
    public struct TextStyle: Hashable, RawRepresentable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let body = TextStyle(rawValue: "UICTFontTextStyleBody")
        public static let headline = TextStyle(rawValue: "UICTFontTextStyleHeadline")
        public static let footnote = TextStyle(rawValue: "UICTFontTextStyleFootnote")
    }
}

// uikit/uifontmetrics: `class UIFontMetrics` (iOS 11), Sendable.
// uikit/uifontmetrics/init(fortextstyle:): `init(forTextStyle textStyle: UIFont.TextStyle)`
// uikit/uifontmetrics/scaledfont(for:maximumpointsize:):
//   `func scaledFont(for font: UIFont, maximumPointSize: CGFloat) -> UIFont`
open class UIFontMetrics: NSObject, @unchecked Sendable {
    public init(forTextStyle textStyle: UIFont.TextStyle) { super.init() }
    open func scaledFont(for font: UIFont) -> UIFont { font }
    open func scaledFont(for font: UIFont, maximumPointSize: CGFloat) -> UIFont { font }
}

// foundation/nsattributedstring/key/font: `static let font: NSAttributedString.Key` (iOS 6, UIKit's NSFontAttributeName)
// key/kern: `static let kern: NSAttributedString.Key` (iOS 6); key/baselineoffset:
// `static let baselineOffset: NSAttributedString.Key` (iOS 7); key/tracking:
// `static let tracking: NSAttributedString.Key` (iOS 14); added for the share cards.
extension NSAttributedString.Key {
    public static let font = NSAttributedString.Key(rawValue: "NSFont")
    public static let kern = NSAttributedString.Key(rawValue: "NSKern")
    public static let tracking = NSAttributedString.Key(rawValue: "NSTracking")
    public static let baselineOffset = NSAttributedString.Key(rawValue: "NSBaselineOffset")
}

// uikit/uifontdescriptor: `class UIFontDescriptor` (iOS 7; NSCoding, NSCopying; not Sendable).
// withdesign(_:): `func withDesign(_ design: UIFontDescriptor.SystemDesign) -> UIFontDescriptor?` (iOS 13)
// withsymbolictraits(_:): `func withSymbolicTraits(_ symbolicTraits: UIFontDescriptor.SymbolicTraits)
//   -> UIFontDescriptor?` (iOS 7)
// systemdesign: `struct SystemDesign` (Hashable, RawRepresentable, Sendable);
// symbolictraits-swift.struct: `struct SymbolicTraits` (an OptionSet of UInt32);
// symbolictraits-swift.struct/traititalic: `static var traitItalic: UIFontDescriptor.SymbolicTraits { get }`
// Added for the share cards (18 Dec 2026); raw values are placeholders.
open class UIFontDescriptor: NSObject {
    public override init() { super.init() }
    open func withDesign(_ design: UIFontDescriptor.SystemDesign) -> UIFontDescriptor? { self }
    open func withSymbolicTraits(_ symbolicTraits: UIFontDescriptor.SymbolicTraits) -> UIFontDescriptor? { self }
    public struct SystemDesign: Hashable, RawRepresentable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let `default` = SystemDesign(rawValue: "NSCTFontUIFontDesignDefault")
        public static let serif = SystemDesign(rawValue: "NSCTFontUIFontDesignSerif")
        public static let rounded = SystemDesign(rawValue: "NSCTFontUIFontDesignRounded")
        public static let monospaced = SystemDesign(rawValue: "NSCTFontUIFontDesignMonospaced")
    }
    public struct SymbolicTraits: OptionSet, Sendable {
        public let rawValue: UInt32
        public init(rawValue: UInt32) { self.rawValue = rawValue }
        public static var traitItalic: SymbolicTraits { SymbolicTraits(rawValue: 1 << 0) }
        public static var traitBold: SymbolicTraits { SymbolicTraits(rawValue: 1 << 1) }
    }
}

// uikit/uicontrol: `@MainActor class UIControl`; uikit/uicontrol/state-swift.struct:
// `struct State`: OptionSet, Sendable; `static var normal`, `static var selected`.
@MainActor open class UIControl: NSObject, @unchecked Sendable {
    public struct State: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static var normal: UIControl.State { State(rawValue: 0) }
        public static var selected: UIControl.State { State(rawValue: 1 << 2) }
        // uikit/uicontrol/state-swift.struct/highlighted: `static var highlighted: UIControl.State { get }`
        // (added in the type specimen's fixes; backup UIKit.swift.before-typespec-fixes)
        public static var highlighted: UIControl.State { State(rawValue: 1 << 0) }
    }
}

// uikit/uisegmentedcontrol: `@MainActor class UISegmentedControl`, conforms to UIAppearance
// (`@MainActor protocol UIAppearance`; uikit/uiappearance/appearance(): `static func appearance() -> Self`).
// uikit/uisegmentedcontrol/settitletextattributes(_:for:):
//   `func setTitleTextAttributes(_ attributes: [NSAttributedString.Key : Any]?, for state: UIControl.State)`
@MainActor open class UISegmentedControl: UIControl, @unchecked Sendable {
    open class func appearance() -> Self { fatalError() }
    open func setTitleTextAttributes(_ attributes: [NSAttributedString.Key: Any]?, for state: UIControl.State) {}
}

// uikit/uiaccessibility/isboldtextenabled: `@MainActor static var isBoldTextEnabled: Bool { get }` (iOS 8)
extension UIAccessibility {
    @MainActor public static var isBoldTextEnabled: Bool { false }
}

// --- Added for phase 2's accessibility shots (backup: UIKit.swift.before-ax). ---
// uikit/uiaccessibility/isdarkersystemcolorsenabled: `static var isDarkerSystemColorsEnabled: Bool { get }` (iOS 8)
// uikit/uiaccessibility/isreducemotionenabled: `static var isReduceMotionEnabled: Bool { get }` (iOS 8)
// uikit/uiaccessibility/isreducetransparencyenabled: `static var isReduceTransparencyEnabled: Bool { get }` (iOS 8)
// Stubbed @MainActor, the stricter reading, as isBoldTextEnabled is.
extension UIAccessibility {
    @MainActor public static var isDarkerSystemColorsEnabled: Bool { false }
    @MainActor public static var isReduceMotionEnabled: Bool { false }
    @MainActor public static var isReduceTransparencyEnabled: Bool { false }
}

// --- Added for the harbour, H3 (backup: UIKit.swift.before-h3). ---
// uikit/uiresponder: `@MainActor class UIResponder` : NSObject (iOS 2).
@MainActor open class UIResponder: NSObject {}

// uikit/uiview (iOS 2): `@MainActor class UIView` : UIResponder; saved at scratchpad/h3/docs3/uikit_uiview*.json.
// uiview/init(frame:): `init(frame: CGRect)`; uiview/layerclass: `class var layerClass: AnyClass { get }`;
// uiview/layer: `var layer: CALayer { get }`. `UIView()` is Objective-C's inherited `-init`,
// written here as a convenience init so subclasses inherit it as they do in the SDK.
@MainActor open class UIView: UIResponder {
    public init(frame: CGRect) { super.init() }
    public required init?(coder: NSCoder) { super.init() }
    public override convenience init() { self.init(frame: .zero) }
    open class var layerClass: AnyClass { CALayer.self }
    open var layer: CALayer { CALayer() }
}
