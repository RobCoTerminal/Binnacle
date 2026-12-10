import XCTest

/// Smoke tests that launch every screen in demo mode and keep a screenshot of each.
/// Wired into the project as a UI Testing Bundle once it has been opened in Xcode.
final class BinnacleUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testEveryScreenLaunchesInDemoMode() {
        let screens: [String?] = [nil, "arrival", "logbook", "award", "settings", "onboarding"]
        for screen in screens {
            let app = XCUIApplication()
            app.launchArguments = ["-demo"] + (screen.map { ["-screen", $0] } ?? [])
            app.launch()
            XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10), "\(screen ?? "compass") did not come up")

            // Let the needle settle and any sheet finish presenting.
            _ = app.otherElements.firstMatch.waitForExistence(timeout: 3)
            Thread.sleep(forTimeInterval: 3)

            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = screen ?? "compass"
            shot.lifetime = .keepAlways
            add(shot)
            app.terminate()
        }
    }

    /// Apple's built-in audit: contrast, Dynamic Type clipping, hit areas, missing labels.
    @MainActor
    func testAccessibilityAudit() throws {
        for screen in [nil, "logbook", "settings", "onboarding"] as [String?] {
            let app = XCUIApplication()
            app.launchArguments = ["-demo"] + (screen.map { ["-screen", $0] } ?? [])
            app.launch()
            Thread.sleep(forTimeInterval: 3)
            try app.performAccessibilityAudit()
            app.terminate()
        }
    }

    @MainActor
    func testLaunchTime() {
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            let app = XCUIApplication()
            app.launchArguments = ["-demo"]
            app.launch()
        }
    }
}
