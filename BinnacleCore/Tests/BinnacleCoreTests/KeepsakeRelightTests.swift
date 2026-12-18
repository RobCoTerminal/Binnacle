import XCTest
@testable import BinnacleCore

/// The generated keepsakes' light, packed for `keepsake` (Keepsake.metal).
final class KeepsakeRelightTests: XCTestCase {
    /// `PinLight.studio` as the app rounds it: 130°, 44° (atan2 and asin of `Pose.still`'s light,
    /// to 2°), so 320° clockwise from up; every other value to 0.02.
    private let studio = KeepsakeRelight.Light(
        direction: Vector3(cos(44 * .pi / 180) * cos(130 * .pi / 180), cos(44 * .pi / 180) * sin(130 * .pi / 180), sin(44 * .pi / 180)),
        keyColor: RGB(1, 0.96, 0.88), keyIntensity: 0.86, softness: 0.36, shadowStrength: 0.62, brassLight: RGB(0.96, 0.92, 0.9))
    private var dayFromTheRight: KeepsakeRelight.Light {
        var l = studio
        l.direction = Vector3(0.793, 0.506, 0.340).normalized
        l.keyColor = RGB(0.98, 0.94, 0.88); l.keyIntensity = 1; l.softness = 0.1; l.shadowStrength = 0.46; l.brassLight = RGB(0.84, 0.84, 0.86)
        return l
    }
    private let fit = [0.10567, 0.05231, 0.00978, 0.30243, 0.22116, 0.12361]   // First Watch's, from KeepsakeCatalog.swift

    private func room(_ direction: Vector3) -> KeepsakeRelight.Light {
        var l = dayFromTheRight
        l.direction = direction.normalized
        return l
    }
    /// Degrees clockwise from up, 0..<360.
    private func azimuth(_ v: Vector3) -> Double {
        let a = atan2(v.x, v.y) * 180 / .pi
        return a < 0 ? a + 360 : a
    }
    private func lights(_ v: [Float]) -> (room: Vector3, studio: Vector3) {
        (Vector3(Double(v[0]), Double(v[1]), Double(v[2])), Vector3(Double(v[3]), Double(v[4]), Double(v[5])))
    }

    func testTwentyThreeValues() {
        XCTAssertEqual(KeepsakeRelight.pack(room: studio, studio: studio, giltFit: fit, wax: false, walls: 0).count, 23)
    }

    /// The studio light lands on the painted azimuth, 346°, at its own height, 44°.
    func testStudioTurnsOntoThePaintedAzimuthAtItsOwnHeight() {
        let s = lights(KeepsakeRelight.pack(room: studio, studio: studio, giltFit: fit, wax: false, walls: 0)).studio
        XCTAssertEqual(azimuth(studio.direction), 320, accuracy: 1e-9)
        XCTAssertEqual(azimuth(s), KeepsakeRelight.paintedAzimuth, accuracy: 1e-4)
        XCTAssertEqual(asin(s.z) * 180 / .pi, 44, accuracy: 1e-4)
        XCTAssertEqual(s.length, 1, accuracy: 1e-6)
    }

    /// Under the studio light every term is neutral, so the shader gives the master back.
    func testStudioPacksToExactNeutrals() {
        let v = KeepsakeRelight.pack(room: studio, studio: studio, giltFit: fit, wax: false, walls: 0)
        XCTAssertEqual(Array(v[0..<3]), Array(v[3..<6]))   // Lr == Ls, bit for bit
        XCTAssertEqual(v[6], v[7])
        XCTAssertEqual(Array(v[8...14]), [1, 1, 1, 1, 1, 1, 1])
    }

    /// The turn keeps the angle between any light and the studio's.
    func testTheTurnKeepsAngles() {
        let (r, s) = lights(KeepsakeRelight.pack(room: dayFromTheRight, studio: studio, giltFit: fit, wax: false, walls: 0))
        XCTAssertEqual(r.length, 1, accuracy: 1e-6)
        XCTAssertEqual(r.dot(s), dayFromTheRight.direction.dot(studio.direction.normalized), accuracy: 1e-6)
    }

    /// Every light keeps its height and moves a steady 26° clockwise; an overhead light stays overhead.
    func testTheTurnKeepsEveryLightsHeight() {
        let directions = [Vector3(0.793, 0.506, 0.340), Vector3(-0.683, -0.027, 0.730), Vector3(0.441, 0.459, 0.771),
                          Vector3(0.2, -0.3, 0.93), Vector3(-0.1, -0.9, 0.2)]
        for d in directions {
            let r = lights(KeepsakeRelight.pack(room: room(d), studio: studio, giltFit: fit, wax: false, walls: 0)).room
            XCTAssertEqual(r.z, d.normalized.z, accuracy: 1e-6, "\(d)")
            var turn = azimuth(r) - azimuth(d.normalized)
            if turn < 0 { turn += 360 }
            XCTAssertEqual(turn, 26, accuracy: 1e-4, "\(d)")
        }
        let overhead = lights(KeepsakeRelight.pack(room: room(Vector3(0, 0, 1)), studio: studio, giltFit: fit, wax: false, walls: 0)).room
        XCTAssertEqual(overhead.x, 0, accuracy: 1e-9)
        XCTAssertEqual(overhead.y, 0, accuracy: 1e-9)
        XCTAssertEqual(overhead.z, 1, accuracy: 1e-9)
    }

    /// A brighter room than the studio never lights a piece brighter than approved.
    func testTheTintIsNeverAboveOne() {
        var bright = dayFromTheRight
        bright.brassLight = RGB(1.15, 1.1, 1.05)
        let v = KeepsakeRelight.pack(room: bright, studio: studio, giltFit: fit, wax: false, walls: 0)
        XCTAssertEqual(Array(v[12...14]), [1, 1, 1])
        let day = KeepsakeRelight.pack(room: dayFromTheRight, studio: studio, giltFit: fit, wax: false, walls: 0)
        XCTAssertEqual(day[12], Float(0.9 / 0.96), accuracy: 1e-6)   // the tint held to 0.9
        XCTAssertEqual(day[13], Float(0.9 / 0.92), accuracy: 1e-6)
        XCTAssertEqual(day[14], 1)                                   // 0.9 / 0.9
    }

    func testDaylightIsBrighterAndWaxAndWallsPassThrough() {
        let v = KeepsakeRelight.pack(room: dayFromTheRight, studio: studio, giltFit: fit, wax: true, walls: 0.55)
        XCTAssertGreaterThan(v[8], 1)                      // a stronger key than the studio's
        XCTAssertEqual(v[15], 0.55)
        XCTAssertEqual(Array(v[16..<22]), fit.map(Float.init))
        XCTAssertEqual(v[22], 1)
        XCTAssertEqual(KeepsakeRelight.pack(room: dayFromTheRight, studio: studio, giltFit: fit, wax: false, walls: 0)[22], 0)
    }
}
