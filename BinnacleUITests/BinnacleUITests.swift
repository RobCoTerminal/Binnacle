import XCTest

/// Plan phase 4's UI tests at the default text size: every screen in demo mode opens,
/// something on it proves it did, a screenshot is kept, and Apple's accessibility audit runs
/// on it (`ScreenCheck.swift`). And the launch is timed. CI runs this class with the
/// simulator at Large, and `LargeTextTests` at the accessibility sizes.
///
/// One test per screen, so each screen passes or fails on its own and a hang costs one. The
/// screens, the audits run on each and the issues let through (`KnownIssues.swift`) are
/// Claude's defaults, which the owner can change.
///
/// Swift 6: the tests are main-actor, since the UI testing API is; the class isn't, and
/// overrides nothing, so no override's isolation can differ from `XCTestCase`'s.
final class BinnacleUITests: XCTestCase {

    // MARK: - Every screen, every audit iOS has

    @MainActor func testCompass() { check(.compass, audits: .everyIOSAudit) }
    @MainActor func testArrival() { check(.arrival, audits: .everyIOSAudit) }
    @MainActor func testSwitches() { check(.switches, audits: .everyIOSAudit) }
    @MainActor func testPassengerOrder() { check(.passenger, audits: .everyIOSAudit) }
    @MainActor func testLogbook() { check(.logbook, audits: .everyIOSAudit) }
    @MainActor func testAward() { check(.award, audits: .everyIOSAudit) }
    @MainActor func testPromotion() { check(.promotion, audits: .everyIOSAudit) }
    @MainActor func testKeepsake() { check(.keepsake, audits: .everyIOSAudit) }
    @MainActor func testRendezvous() { check(.rendezvous, audits: .everyIOSAudit) }
    @MainActor func testSettings() { check(.settings, audits: .everyIOSAudit) }
    @MainActor func testTerms() { check(.terms, audits: .everyIOSAudit) }
    @MainActor func testOnboarding() { check(.onboarding, audits: .everyIOSAudit) }
    @MainActor func testHarbourCompass() { check(.harbourCompass, audits: .everyIOSAudit) }
    @MainActor func testHarbourArrival() { check(.harbourArrival, audits: .everyIOSAudit) }
    @MainActor func testHarbourSheet() { check(.harbour, audits: .everyIOSAudit) }
    @MainActor func testHarbourYou() { check(.harbourYou, audits: .everyIOSAudit) }
    @MainActor func testBringAboard() { check(.bringAboard, audits: .everyIOSAudit) }
    @MainActor func testRidingLight() { check(.ridingLight, audits: .everyIOSAudit) }
    @MainActor func testHarbourJoin() { check(.harbourJoin, audits: .everyIOSAudit) }
    @MainActor func testHarbourSettings() { check(.harbourSettings, audits: .everyIOSAudit) }

    // MARK: - Fewer audits, by Claude's default

    /// By daylight, for contrast only: the plate's engraving and the wool are lit by the sky.
    @MainActor func testCompassByDay() { check(.compassByDay, audits: .contrast) }

    /// A screenshot and no audit: the tray is CI's, not a screen people see, and its
    /// captions are a fixed 11 pt.
    @MainActor func testSpecimens() { check(.specimens, audits: []) }

    // MARK: - The launch

    /// The launch, timed by `XCTApplicationLaunchMetric` until the app is responsive after its
    /// first frame: three measured launches after one that isn't counted (Apple:
    /// "iterationCount+1 times, ignoring the first iteration"). Three is Claude's default,
    /// to keep CI short. A Debug build on a simulator, so a number to compare between runs,
    /// not a phone's.
    @MainActor func testLaunchTime() {
        let options = XCTMeasureOptions.default
        options.iterationCount = 3
        measure(metrics: [XCTApplicationLaunchMetric(waitUntilResponsive: true)], options: options) {
            let app = XCUIApplication()
            app.launchArguments = ["-demo"]
            app.launch()
        }
    }
}
