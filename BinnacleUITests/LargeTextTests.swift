import XCTest

/// Text cut off at the accessibility sizes: Apple's clipped-text audit, and a screenshot, on
/// the screens where overflow came back over five rounds of shots (runs 48955551347 to
/// 49659772876): the compass's plate and column, the arrival buttons, the harbour's compass
/// and arrival, the passenger order and the join card; and the harbour's settings. The
/// plan's reason for the UI tests: the audit makes that a pass or a fail.
///
/// CI runs this class twice, after setting the whole simulator's text size, as the
/// screenshots do: at Accessibility Extra Large (AX3, `TEST_RUNNER_BINNACLE_TEXT_SIZE=ax3`)
/// and the largest, Accessibility Extra Extra Extra Large (AX5, `ax5`). Only the clipped-text
/// audit runs here: the others run at the default size (`BinnacleUITests`,
/// `CompassScreenTests`), and none of the issues let through is a clipped-text one. The
/// screens and the two sizes are Claude's defaults, which the owner can change.
final class LargeTextTests: XCTestCase {
    @MainActor func testCompass() { check(.compass, audits: .textClipped) }
    @MainActor func testArrival() { check(.arrival, audits: .textClipped) }
    @MainActor func testPassengerOrder() { check(.passenger, audits: .textClipped) }
    @MainActor func testHarbourCompass() { check(.harbourCompass, audits: .textClipped) }
    @MainActor func testHarbourArrival() { check(.harbourArrival, audits: .textClipped) }
    @MainActor func testHarbourJoin() { check(.harbourJoin, audits: .textClipped) }
    /// The Callsign menu's value clipped at the default size in run 50236439048.
    @MainActor func testHarbourSettings() { check(.harbourSettings, audits: .textClipped) }
}
