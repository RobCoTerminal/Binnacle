import XCTest

/// Plan phase 4's UI tests at the default text size: every screen in demo mode opens,
/// something on it proves it did, a screenshot is kept, and Apple's accessibility audit runs
/// on it (`ScreenCheck.swift`). CI runs this class with the simulator at Large, then
/// `CompassScreenTests` as a pass of its own, `AppLaunchTests` before both, and
/// `LargeTextTests` at the accessibility sizes.
///
/// One test per screen, so each screen passes or fails on its own and a hang costs one. The
/// screens, the audits run on each and the issues let through (`KnownIssues.swift`) are
/// Claude's defaults, which the owner can change.
///
/// Swift 6: the tests are main-actor, since the UI testing API is; the class isn't, and
/// overrides nothing, so no override's isolation can differ from `XCTestCase`'s.
final class BinnacleUITests: XCTestCase {

    // MARK: - Every screen without the compass, every audit iOS has

    @MainActor func testLogbook() { check(.logbook, audits: .everyIOSAudit) }
    @MainActor func testAward() { check(.award, audits: .everyIOSAudit) }
    @MainActor func testPromotion() { check(.promotion, audits: .everyIOSAudit) }
    @MainActor func testKeepsake() { check(.keepsake, audits: .everyIOSAudit) }
    @MainActor func testRendezvous() { check(.rendezvous, audits: .everyIOSAudit) }
    @MainActor func testSettings() { check(.settings, audits: .everyIOSAudit) }
    @MainActor func testTerms() { check(.terms, audits: .everyIOSAudit) }
    @MainActor func testOnboarding() { check(.onboarding, audits: .everyIOSAudit) }
    @MainActor func testHarbourSheet() { check(.harbour, audits: .everyIOSAudit) }
    @MainActor func testHarbourYou() { check(.harbourYou, audits: .everyIOSAudit) }
    @MainActor func testBringAboard() { check(.bringAboard, audits: .everyIOSAudit) }
    @MainActor func testHarbourSettings() { check(.harbourSettings, audits: .everyIOSAudit) }

    // MARK: - No audit

    /// A screenshot and no audit: the tray is CI's, not a screen people see, and its
    /// captions are a fixed 11 pt.
    @MainActor func testSpecimens() { check(.specimens, audits: []) }
}

/// The screens with the compass on show, at the default size, as a pass of their own after
/// `BinnacleUITests`: in run 50236439048 six of them ran out of their two minutes, the
/// restarts took the pass's time, and nine screens never ran. They have three minutes each
/// here (`executionTimeAllowance`; the pass's own is two). Claude's defaults.
final class CompassScreenTests: XCTestCase {
    override func setUp() {
        super.setUp()
        executionTimeAllowance = 180
    }

    @MainActor func testCompass() { check(.compass, audits: .everyIOSAudit) }
    @MainActor func testArrival() { check(.arrival, audits: .everyIOSAudit) }
    @MainActor func testSwitches() { check(.switches, audits: .everyIOSAudit) }
    @MainActor func testPassengerOrder() { check(.passenger, audits: .everyIOSAudit) }
    @MainActor func testHarbourCompass() { check(.harbourCompass, audits: .everyIOSAudit) }
    @MainActor func testHarbourArrival() { check(.harbourArrival, audits: .everyIOSAudit) }
    @MainActor func testRidingLight() { check(.ridingLight, audits: .everyIOSAudit) }
    @MainActor func testHarbourJoin() { check(.harbourJoin, audits: .everyIOSAudit) }

    /// By daylight, for contrast only: the plate's engraving and the wool are lit by the sky.
    @MainActor func testCompassByDay() { check(.compassByDay, audits: .contrast) }
}

/// The launch, as a pass of its own before the screens. `XCTApplicationLaunchMetric` recorded
/// nothing on CI's simulator in two runs (50236439048 and 50274972688: no "measured" line, no
/// value in the metrics) while the clock beside it did, so the clock is the measure.
final class AppLaunchTests: XCTestCase {
    /// The launch, timed by the clock around `launch()`: three measured launches after one
    /// that isn't counted (Apple: "iterationCount+1 times, ignoring the first iteration"),
    /// three being Claude's default, to keep CI short. Each takes in ending the last launch,
    /// the app's start, XCTest's automation session (about 2 s) and its wait for the app to go
    /// idle (about 3.5 s): 7.65 s on average in run 50274972688. `-still` holds the demo's
    /// phone steady, so the app can go idle. A Debug build on a simulator, so a number to
    /// compare between runs, not a phone's.
    @MainActor func testLaunchTime() {
        let options = XCTMeasureOptions.default
        options.iterationCount = 3
        measure(metrics: [XCTClockMetric()], options: options) {
            let app = XCUIApplication()
            app.launchArguments = ["-demo", "-still"]
            app.launch()
        }
    }
}
