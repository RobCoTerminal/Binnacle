// Stand-in for XCTest, with XCUIAutomation inside it, for the Linux type-check of the UI tests
// only (tools/typecheck/check.sh). Since Xcode 16.3 the UI testing API is its own framework,
// XCUIAutomation, and "XCTest re-exports XCUIAutomation so `import XCTest` continues to import
// the APIs of both frameworks" (Xcode 16.3 release notes), so one module named XCTest stands
// for both. It is named XCTest so the tests' `import XCTest` finds it: a module on check.sh's
// -I folder is found before the toolchain's swift-corelibs-xctest, which has no UI testing.
//
// Declarations follow Apple's documentation (developer.apple.com/documentation/xctest and
// /xcuiautomation), with only the members the UI tests use; bodies are placeholders. The
// isolation is the point: XCUIApplication, XCUIElement, XCUIElementQuery, XCUIScreen and
// XCUIScreenshot are @MainActor there and here, as is performAccessibilityAudit(for:_:), and
// XCTestCase, XCTAttachment and XCUIAccessibilityAuditIssue are not. Raw values Apple doesn't
// document are placeholders.
@_exported import Foundation
// For XCUIScreenshot's `image`, a UIImage.
import UIKit

// MARK: XCTest

open class XCTest: NSObject {
    open func setUp() {}
    open func tearDown() {}
    open func setUpWithError() throws {}
    open func tearDownWithError() throws {}
}

public protocol XCTActivity: NSObjectProtocol {
    var name: String { get }
    func add(_ attachment: XCTAttachment)
}

public protocol XCTMetric: NSCopying, NSObjectProtocol {}

// xctest/xctapplicationlaunchmetric: init(), init(waitUntilResponsive: Bool) (iOS 14.0)
open class XCTApplicationLaunchMetric: NSObject, XCTMetric {
    public override init() {}
    public init(waitUntilResponsive: Bool) {}
    public func copy(with zone: NSZone? = nil) -> Any { self }
}

// xctest/xctclockmetric: init()
open class XCTClockMetric: NSObject, XCTMetric {
    public override init() {}
    public func copy(with zone: NSZone? = nil) -> Any { self }
}

// xctest/xctmeasureoptions: `@NSCopying class var default: XCTMeasureOptions { get }`, iterationCount
open class XCTMeasureOptions: NSObject {
    open class var `default`: XCTMeasureOptions { XCTMeasureOptions() }
    open var iterationCount: Int = 5 // placeholder: Apple's documentation gives no default
}

open class XCTestCase: XCTest, XCTActivity {
    open var name: String { "" }
    open var continueAfterFailure: Bool = true
    open var executionTimeAllowance: TimeInterval = 600
    open func add(_ attachment: XCTAttachment) {}
    open func measure(_ block: () -> Void) {}
    // xctest/xctestcase/measure(metrics:block:) and measure(metrics:options:block:)
    open func measure(metrics: [any XCTMetric], block: () -> Void) {}
    open func measure(metrics: [any XCTMetric], options: XCTMeasureOptions, block: () -> Void) {}
}

// xctest/xctattachment: convenience init(string:), convenience init(screenshot:), name, lifetime
public enum XCTAttachmentLifetime: Int, Sendable { case keepAlways = 0, deleteOnSuccess = 1 }
open class XCTAttachment: NSObject {
    public typealias Lifetime = XCTAttachmentLifetime
    open var name: String?
    open var lifetime: Lifetime = .deleteOnSuccess
    public init(_placeholder: Void) {}
    public convenience init(string: String) { self.init(_placeholder: ()) }
    public convenience init(screenshot: XCUIScreenshot) { self.init(_placeholder: ()) }
}

// xctest/xctestexpectation/init(description:)
open class XCTestExpectation: NSObject {
    public init(description expectationDescription: String) {}
}

// xctest/xctwaiter: `class func wait(for expectations: [XCTestExpectation], timeout seconds: TimeInterval) -> XCTWaiter.Result`
public enum XCTWaiterResult: Int, Sendable { case completed = 1, timedOut, incorrectOrder, invertedFulfillment, interrupted }
open class XCTWaiter: NSObject {
    public typealias Result = XCTWaiterResult
    open class func wait(for expectations: [XCTestExpectation], timeout seconds: TimeInterval) -> XCTWaiter.Result { .completed }
}

public func XCTAssertTrue(_ expression: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertFalse(_ expression: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertEqual<T: Equatable>(_ expression1: @autoclosure () throws -> T, _ expression2: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertGreaterThan<T: Comparable>(_ expression1: @autoclosure () throws -> T, _ expression2: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTFail(_ message: String = "", file: StaticString = #filePath, line: UInt = #line) {}

// MARK: XCUIAutomation

@MainActor public protocol XCUIScreenshotProviding: NSObjectProtocol {
    func screenshot() -> XCUIScreenshot
}

// xcuiautomation/xcuiscreenshot: `var pngRepresentation: Data { get }`, `var image: UIImage { get }`
@MainActor open class XCUIScreenshot: NSObject {
    open var pngRepresentation: Data { Data() }
    open var image: UIImage { UIImage() }
}

// xcuiautomation/xcuiscreen: `@MainActor class XCUIScreen`, `class var main: XCUIScreen { get }`
@MainActor open class XCUIScreen: NSObject, XCUIScreenshotProviding {
    open class var main: XCUIScreen { XCUIScreen() }
    open func screenshot() -> XCUIScreenshot { XCUIScreenshot() }
}

// xcuiautomation/xcuielement/elementtype: `enum ElementType`, `init?(rawValue: UInt)`, Sendable.
// Every documented case; the raw values are placeholders.
public enum XCUIElementType: UInt, Sendable {
    case activityIndicator, alert, any, application, browser, button, cell, checkBox, collectionView, colorWell, comboBox, datePicker, decrementArrow, dialog, disclosureTriangle, dockItem, drawer, grid, group, handle, helpTag, icon, image, incrementArrow, key, keyboard, layoutArea, layoutItem, levelIndicator, link, map, matte, menu, menuBar, menuBarItem, menuButton, menuItem, navigationBar, other, outline, outlineRow, pageIndicator, picker, pickerWheel, popUpButton, popover, progressIndicator, radioButton, radioGroup, ratingIndicator, relevanceIndicator, ruler, rulerMarker, scrollBar, scrollView, searchField, secureTextField, segmentedControl, sheet, slider, splitGroup, splitter, staticText, statusBar, statusItem, stepper, `switch`, tab, tabBar, tabGroup, table, tableColumn, tableRow, textField, textView, timeline, toggle, toolbar, toolbarButton, touchBar, valueIndicator, webView, window
}

// xcuiautomation/xcuielementattributes: identifier, label, elementType, frame, isEnabled
@MainActor public protocol XCUIElementAttributes {
    var identifier: String { get }
    var label: String { get }
    var elementType: XCUIElement.ElementType { get }
    var frame: CGRect { get }
    var isEnabled: Bool { get }
}

// xcuiautomation/xcuielementsnapshot: the attributes, children, dictionaryRepresentation (not used)
@MainActor public protocol XCUIElementSnapshot: XCUIElementAttributes {
    var children: [any XCUIElementSnapshot] { get }
}

// xcuiautomation/xcuielementsnapshotproviding: `func snapshot() throws -> any XCUIElementSnapshot`
@MainActor public protocol XCUIElementSnapshotProviding: NSObjectProtocol {
    func snapshot() throws -> any XCUIElementSnapshot
}

// xcuiautomation/xcuielementtypequeryprovider (the members the tests use)
@MainActor public protocol XCUIElementTypeQueryProvider: NSObjectProtocol {
    var buttons: XCUIElementQuery { get }
    var switches: XCUIElementQuery { get }
    var staticTexts: XCUIElementQuery { get }
    var navigationBars: XCUIElementQuery { get }
    var otherElements: XCUIElementQuery { get }
}

// xcuiautomation/xcuielementquery: matching(_:), matching(identifier:), descendants(matching:),
// firstMatch, element, count, subscript(_:)
@MainActor open class XCUIElementQuery: NSObject, XCUIElementTypeQueryProvider {
    open var element: XCUIElement { XCUIElement() }
    open var firstMatch: XCUIElement { XCUIElement() }
    open var count: Int { 0 }
    open subscript(key: String) -> XCUIElement { XCUIElement() }
    open func matching(_ predicate: NSPredicate) -> XCUIElementQuery { self }
    open func matching(identifier: String) -> XCUIElementQuery { self }
    open func descendants(matching type: XCUIElement.ElementType) -> XCUIElementQuery { self }
    open var buttons: XCUIElementQuery { self }
    open var switches: XCUIElementQuery { self }
    open var staticTexts: XCUIElementQuery { self }
    open var navigationBars: XCUIElementQuery { self }
    open var otherElements: XCUIElementQuery { self }
}

// xcuiautomation/xcuielement: exists, waitForExistence(timeout:), descendants(matching:), tap(),
// debugDescription, snapshot()
@MainActor open class XCUIElement: NSObject, XCUIElementAttributes, XCUIElementTypeQueryProvider, XCUIScreenshotProviding, XCUIElementSnapshotProviding {
    public typealias ElementType = XCUIElementType
    open var exists: Bool { false }
    open var identifier: String { "" }
    open var label: String { "" }
    open var elementType: ElementType { .other }
    open var frame: CGRect { .zero }
    open var isEnabled: Bool { false }
    open func snapshot() throws -> any XCUIElementSnapshot { throw CocoaError(.featureUnsupported) }
    open func waitForExistence(timeout: TimeInterval) -> Bool { false }
    open func screenshot() -> XCUIScreenshot { XCUIScreenshot() }
    open func descendants(matching type: ElementType) -> XCUIElementQuery { XCUIElementQuery() }
    open var buttons: XCUIElementQuery { XCUIElementQuery() }
    open var switches: XCUIElementQuery { XCUIElementQuery() }
    open var staticTexts: XCUIElementQuery { XCUIElementQuery() }
    open var navigationBars: XCUIElementQuery { XCUIElementQuery() }
    open var otherElements: XCUIElementQuery { XCUIElementQuery() }
    open func tap() {}
}

// xcuiautomation/xcuiapplication/state-swift.enum
public enum XCUIApplicationState: UInt, Sendable { case unknown = 0, notRunning, runningBackgroundSuspended, runningBackground, runningForeground }

// xcuiautomation/xcuiapplication: init(), launchArguments, launchEnvironment, state, launch(),
// terminate(), wait(for:timeout:)
@MainActor open class XCUIApplication: XCUIElement {
    public typealias State = XCUIApplicationState
    public override init() {}
    public init(bundleIdentifier: String) {}
    open var launchArguments: [String] = []
    open var launchEnvironment: [String: String] = [:]
    open var state: State { .unknown }
    open func launch() {}
    open func activate() {}
    open func terminate() {}
    open func wait(for state: State, timeout: TimeInterval) -> Bool { false }
}

// xcuiautomation/xcuiaccessibilityaudittype: `struct XCUIAccessibilityAuditType`, OptionSet,
// Sendable, init(rawValue: UInt64). action and parentChild are macOS only there.
public struct XCUIAccessibilityAuditType: OptionSet, Sendable {
    public let rawValue: UInt64
    public init(rawValue: UInt64) { self.rawValue = rawValue }
    public static var action: XCUIAccessibilityAuditType { .init(rawValue: 1 << 0) }
    public static var contrast: XCUIAccessibilityAuditType { .init(rawValue: 1 << 1) }
    public static var dynamicType: XCUIAccessibilityAuditType { .init(rawValue: 1 << 2) }
    public static var elementDetection: XCUIAccessibilityAuditType { .init(rawValue: 1 << 3) }
    public static var hitRegion: XCUIAccessibilityAuditType { .init(rawValue: 1 << 4) }
    public static var parentChild: XCUIAccessibilityAuditType { .init(rawValue: 1 << 5) }
    public static var sufficientElementDescription: XCUIAccessibilityAuditType { .init(rawValue: 1 << 6) }
    public static var textClipped: XCUIAccessibilityAuditType { .init(rawValue: 1 << 7) }
    public static var trait: XCUIAccessibilityAuditType { .init(rawValue: 1 << 8) }
    public static var all: XCUIAccessibilityAuditType { .init(rawValue: ~0) }
}

// xcuiautomation/xcuiaccessibilityauditissue: `class XCUIAccessibilityAuditIssue` (NSObject, not
// main-actor): auditType, compactDescription, detailedDescription, element
open class XCUIAccessibilityAuditIssue: NSObject {
    open var auditType: XCUIAccessibilityAuditType { [] }
    open var compactDescription: String { "" }
    open var detailedDescription: String { "" }
    open var element: XCUIElement? { nil }
}

// xcuiautomation/xcuiapplication/performaccessibilityaudit(for:_:):
// `@MainActor @nonobjc @preconcurrency func performAccessibilityAudit(for auditTypes: XCUIAccessibilityAuditType = .all,
//  _ issueHandler: ((XCUIAccessibilityAuditIssue) throws -> Bool)? = nil) throws`
extension XCUIApplication {
    @MainActor @preconcurrency
    public func performAccessibilityAudit(for auditTypes: XCUIAccessibilityAuditType = .all, _ issueHandler: ((XCUIAccessibilityAuditIssue) throws -> Bool)? = nil) throws {}
}
