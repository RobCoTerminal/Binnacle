import XCTest
@testable import BinnacleCore

/// The harbour's three-position switch follows the board's two-way law over
/// each of its two gaps.
final class ThreeWayThrowTests: XCTestCase {
    func testEachGapHoldsThenSnapsAsTheTwoWaySwitchDoes() {
        var drag = ThreeWayThrow.Drag(from: 0)
        let a = drag.move(fingerTravel: 0.15)        // 0.3 of the first gap
        XCTAssertEqual(a.position, 0.5 * 0.165, accuracy: 1e-9, "the two-way law, on half the travel")
        XCTAssertEqual(a.detents, 0)
        let b = drag.move(fingerTravel: 0.25)        // half the gap: it gives way
        XCTAssertEqual(b.detents, 1)
        XCTAssertEqual(b.position, 0.5, accuracy: 1e-9)
        XCTAssertEqual(drag.station, 1)
        let c = drag.move(fingerTravel: 0.65)        // 0.3 into the second gap
        XCTAssertEqual(c.detents, 0)
        XCTAssertEqual(c.position, 0.5 + 0.5 * 0.165, accuracy: 1e-9)
        let d = drag.move(fingerTravel: 0.76)
        XCTAssertEqual(d.detents, 1)
        XCTAssertEqual(d.position, 1, accuracy: 1e-9)
        XCTAssertEqual(drag.station, 2)
        // Pushed against the last stop it barely moves.
        XCTAssertEqual(drag.move(fingerTravel: 2).position, 1 + 0.02 * 0.55 * 0.5, accuracy: 1e-9)
    }

    func testAFastDragPassesBothDetentsAtOnce() {
        var drag = ThreeWayThrow.Drag(from: 0)
        let m = drag.move(fingerTravel: 1)
        XCTAssertEqual(m.detents, 2, "a haptic for each")
        XCTAssertEqual(drag.station, 2)
        XCTAssertEqual(m.position, 1, accuracy: 1e-9)
        var down = ThreeWayThrow.Drag(from: 2)
        XCTAssertEqual(down.move(fingerTravel: -1).detents, 2)
        XCTAssertEqual(down.station, 0)
    }

    func testAFingerOnADetentCannotChatter() {
        var drag = ThreeWayThrow.Drag(from: 0)
        XCTAssertEqual(drag.move(fingerTravel: 0.26).detents, 1)
        XCTAssertEqual(drag.move(fingerTravel: 0.22).detents, 0, "back under the detent, not under the return point")
        XCTAssertEqual(drag.move(fingerTravel: 0.22).position, 0.5, accuracy: 1e-9, "held at its stop")
        XCTAssertEqual(drag.station, 1)
        XCTAssertEqual(drag.move(fingerTravel: 0.17).detents, 1, "dragged well back, it snaps home")
        XCTAssertEqual(drag.station, 0)
        XCTAssertEqual(drag.move(fingerTravel: 0.30).detents, 0, "and is as hard to pass again")
        XCTAssertEqual(drag.move(fingerTravel: 0.34).detents, 1)
    }

    func testReleaseBeforeADetentStaysWhereItWas() {
        var drag = ThreeWayThrow.Drag(from: 1)
        _ = drag.move(fingerTravel: -0.24)
        XCTAssertEqual(drag.station, 1)
        _ = drag.move(fingerTravel: 0.24)
        XCTAssertEqual(drag.station, 1)
        XCTAssertEqual(ThreeWayThrow.Drag(from: 7).station, 2, "a station out of range is held to the end")
    }

    func testTapThrows() {
        XCTAssertTrue(ThreeWayThrow.tapSteps(from: 1, to: 1, calm: false).isEmpty)
        for (from, to) in [(0, 1), (1, 2), (2, 1), (1, 0), (0, 2), (2, 0)] {
            for calm in [false, true] {
                let steps = ThreeWayThrow.tapSteps(from: from, to: to, calm: calm)
                XCTAssertEqual(steps.filter(\.detent).count, abs(to - from), "a haptic at each detent passed")
                XCTAssertEqual(steps.last?.position ?? -1, ThreeWayThrow.stop(to), accuracy: 1e-9)
                XCTAssertTrue(steps[0].detent)
                XCTAssertEqual(steps[0].duration, ThrowSwitch.snapTime, accuracy: 1e-9)
                let toward = to > from ? 1.0 : -1.0
                let positions = [ThreeWayThrow.stop(from)] + steps.map(\.position)
                let reached = positions.firstIndex { abs($0 - ThreeWayThrow.stop(to)) < 1e-9 }!
                XCTAssertTrue(zip(positions[..<reached], positions[1...reached]).allSatisfy { ($1 - $0) * toward > 0 },
                              "it runs one way until it hits the stop")
                let after = positions[reached...]
                if calm {
                    XCTAssertTrue(after.allSatisfy { abs($0 - ThreeWayThrow.stop(to)) < 1e-9 }, "no rebound under Reduce Motion")
                } else {
                    let rebound = after.map { abs($0 - ThreeWayThrow.stop(to)) }.max()!
                    XCTAssertEqual(rebound, ThreeWayThrow.gap * ThrowSwitch.bounce, accuracy: 1e-9, "the two-way switch's rebound")
                }
            }
        }
        let across = ThreeWayThrow.tapSteps(from: 0, to: 2, calm: false)
        XCTAssertEqual(across[1].position, 0.5 + 0.5 * ThrowSwitch.loaded, accuracy: 1e-9, "it loads the second detent")
        XCTAssertEqual(across[1].duration, ThreeWayThrow.runThrough, accuracy: 1e-9)
    }
}
