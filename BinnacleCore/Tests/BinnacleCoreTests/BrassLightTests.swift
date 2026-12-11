import XCTest
@testable import BinnacleCore

/// The pose packed for the brass shaders (`Brass.metal`, docs/metal-spec.md §3.1).
final class BrassLightTests: XCTestCase {
    private let still = Instrument.Pose.still(card: -20, pointer: 28)

    /// A phone held up to read at noon UTC on the 2026 equinox over Leith, a little turned.
    private var held: Instrument.Pose {
        var instrument = Instrument()
        let s = sin(38 * Double.pi / 180), c = cos(38 * Double.pi / 180)
        let noon = Lighting.sky(at: Date(timeIntervalSince1970: 1_790_078_400), coordinate: Coordinate(latitude: 55.9759, longitude: -3.1703))
        let input = Instrument.Input(heading: 240, gravity: Vector3(0.2, -s, -c), bearing: 52, lighting: noon)
        var p = instrument.step(input, dt: 1.0 / 60)
        for _ in 0..<30 { p = instrument.step(input, dt: 1.0 / 60) }
        return p
    }

    func testTwentyFourValues() {
        XCTAssertEqual(still.brassLight(patina: 0.35, serial: 417, pixel: 0.0022).count, 24)
        XCTAssertEqual(held.brassLight(patina: 0.35, serial: 417, pixel: 0.0022).count, 24)
    }

    func testLightEyeAndUpAreUnitLength() {
        for pose in [still, held] {
            let v = pose.brassLight(patina: 0.35, serial: 417, pixel: 0.0022)
            for i in [0, 3, 6] {
                XCTAssertEqual(Vector3(v[i], v[i + 1], v[i + 2]).length, 1, accuracy: 1e-9, "vector at \(i)")
            }
            XCTAssertEqual(v[0], pose.light.x)
            XCTAssertEqual(v[4], pose.eye.y)
            XCTAssertEqual(v[8], pose.up.z)
        }
    }

    func testStudioLightLyingFlatIsExposedAtOne() {
        let v = still.brassLight(patina: 0.35, serial: 417, pixel: 0.0022)
        XCTAssertEqual(v[17], 1, accuracy: 0.01, "the card isn't held to its floor here, so brass and card see the same light")
    }

    func testKeyIsColourTimesStrength() {
        let v = held.brassLight(patina: 0.35, serial: 417, pixel: 0.0022)
        XCTAssertEqual(v[9], held.keyColor.r * held.keyIntensity, accuracy: 1e-12)
        XCTAssertEqual(v[11], held.keyColor.b * held.keyIntensity, accuracy: 1e-12)
        XCTAssertEqual(v[14], held.ambient.b, accuracy: 1e-12)
    }

    func testCardColourIsLinear() {
        var pose = still
        pose.cardLight = .white
        let v = pose.brassLight(patina: 0.35, serial: 417, pixel: 0.0022)
        // Ivory #ECE3CE decoded from sRGB: 236/255 is 0.8388 in linear light.
        XCTAssertEqual(v[18], 0.8388, accuracy: 0.0005)
        XCTAssertLessThan(v[20], v[19])
        XCTAssertLessThan(v[19], v[18])
        pose.cardLight = RGB(1.15, 1.15, 1.15)
        XCTAssertLessThanOrEqual(pose.brassLight(patina: 0.35, serial: 417, pixel: 0.0022)[18], 1, "held to white before decoding")
    }

    func testEachSerialWeathersItsOwnWay() {
        let a = still.brassLight(patina: 0.35, serial: 417, pixel: 0.0022)[22]
        let b = still.brassLight(patina: 0.35, serial: 418, pixel: 0.0022)[22]
        for seed in [a, b, still.brassLight(patina: 0.35, serial: 9_999_999, pixel: 0.0022)[22], still.brassLight(patina: 0.35, serial: -3, pixel: 0.0022)[22]] {
            XCTAssertTrue((0..<64).contains(seed), "seed \(seed)")
        }
        XCTAssertNotEqual(a, b)
        XCTAssertEqual(a, still.brassLight(patina: 0.9, serial: 417, pixel: 0.001)[22], "fixed per compass")
    }

    func testPatinaAndPixelPassThrough() {
        let v = still.brassLight(patina: 0.62, serial: 417, pixel: 0.00213)
        XCTAssertEqual(v[21], 0.62)
        XCTAssertEqual(v[23], 0.00213)
        XCTAssertEqual(v[15], still.lamp)
        XCTAssertEqual(v[16], still.softness)
    }
}
