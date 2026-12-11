import XCTest
@testable import BinnacleCore

private func utc(_ text: String) -> Date {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime]
    return f.date(from: text)!
}

private func angle(_ a: Vector3, _ b: Vector3) -> Double {
    acos(max(-1, min(1, a.normalized.dot(b.normalized)))) * 180 / .pi
}

private func assertClose(_ a: Vector3, _ b: Vector3, _ accuracy: Double = 1e-9, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertEqual(a.x, b.x, accuracy: accuracy, file: file, line: line)
    XCTAssertEqual(a.y, b.y, accuracy: accuracy, file: file, line: line)
    XCTAssertEqual(a.z, b.z, accuracy: accuracy, file: file, line: line)
}

final class AttitudeTests: XCTestCase {
    func testFlatFacingNorth() {
        let a = DeviceAttitude.flat(heading: 0)
        assertClose(a.up, Vector3(0, 0, 1))
        assertClose(a.north, Vector3(0, 1, 0))
        assertClose(a.east, Vector3(1, 0, 0))
        XCTAssertEqual(a.tilt, 0, accuracy: 1e-9)
    }

    func testFlatFacingEastPutsNorthOnTheLeft() {
        let a = DeviceAttitude.flat(heading: 90)
        assertClose(a.north, Vector3(-1, 0, 0))
        assertClose(a.east, Vector3(0, 1, 0))
    }

    func testTiltedTowardYou() {
        // Top edge raised 40°, as you'd hold it to read.
        let s = sin(40 * Double.pi / 180), c = cos(40 * Double.pi / 180)
        let a = DeviceAttitude(gravity: Vector3(0, -s, -c), heading: 0)
        assertClose(a.up, Vector3(0, s, c))
        assertClose(a.north, Vector3(0, c, -s))
        assertClose(a.east, Vector3(1, 0, 0))
        XCTAssertEqual(a.tilt, 40, accuracy: 1e-9)
    }

    func testUprightFacesOutOfTheBack() {
        let a = DeviceAttitude(gravity: Vector3(0, -1, 0), heading: 0)
        assertClose(a.up, Vector3(0, 1, 0))
        assertClose(a.north, Vector3(0, 0, -1))
    }

    func testFramesAreOrthonormalAndRoundTrip() {
        let a = DeviceAttitude(gravity: Vector3(0.3, -0.5, -0.8), heading: 217)
        XCTAssertEqual(a.up.length, 1, accuracy: 1e-9)
        XCTAssertEqual(a.north.length, 1, accuracy: 1e-9)
        XCTAssertEqual(a.east.length, 1, accuracy: 1e-9)
        XCTAssertEqual(a.up.dot(a.north), 0, accuracy: 1e-9)
        XCTAssertEqual(a.up.dot(a.east), 0, accuracy: 1e-9)
        XCTAssertEqual(a.north.dot(a.east), 0, accuracy: 1e-9)
        // Right-handed: east × north = up.
        assertClose(a.east.cross(a.north), a.up)
        let w = Vector3(0.2, -0.7, 0.4)
        assertClose(a.toWorld(a.toDevice(w)), w)
    }

    func testNoGravityMeansFlat() {
        let a = DeviceAttitude(gravity: .zero, heading: 0)
        assertClose(a.up, Vector3(0, 0, 1))
    }
}

final class SkyTests: XCTestCase {
    let greenwich = Coordinate(latitude: 51.4769, longitude: -0.0005)
    let edinburgh = Coordinate(latitude: 55.9533, longitude: -3.1883)

    func testMidsummerNoonAtGreenwich() {
        let sun = Sky.sun(at: utc("2024-06-21T12:00:00Z"), coordinate: greenwich)
        XCTAssertEqual(sun.altitude, 61.96, accuracy: 0.6)
        XCTAssertEqual(sun.azimuth, 180, accuracy: 3)
    }

    func testMidwinterNoonInEdinburgh() {
        // Local solar noon is about 12:11 UTC: the sun is 90 − 55.95 − 23.44 ≈ 10.6° up, due south.
        let sun = Sky.sun(at: utc("2026-12-21T12:11:00Z"), coordinate: edinburgh)
        XCTAssertEqual(sun.altitude, 10.6, accuracy: 0.5)
        XCTAssertEqual(sun.azimuth, 180, accuracy: 2)
    }

    func testMidwinterMidnightInEdinburgh() {
        let sun = Sky.sun(at: utc("2026-12-21T00:11:00Z"), coordinate: edinburgh)
        XCTAssertEqual(sun.altitude, -57.5, accuracy: 1)
    }

    func testMorningSunInTheEastEveningSunInTheWest() {
        let morning = Sky.sun(at: utc("2026-06-21T05:00:00Z"), coordinate: edinburgh)
        XCTAssertGreaterThan(morning.altitude, 0)
        XCTAssertTrue((50...100).contains(morning.azimuth), "got \(morning.azimuth)")
        let evening = Sky.sun(at: utc("2026-06-21T19:00:00Z"), coordinate: edinburgh)
        XCTAssertGreaterThan(evening.altitude, 0)
        XCTAssertTrue((265...315).contains(evening.azimuth), "got \(evening.azimuth)")
    }

    func testMoonPhases() {
        // January 2024: new moon on the 11th at 11:57 UTC, first quarter on the 18th
        // at 03:53, full on the 25th at 17:54.
        XCTAssertLessThan(Sky.moonIllumination(at: utc("2024-01-11T11:57:00Z")), 0.02)
        XCTAssertEqual(Sky.moonIllumination(at: utc("2024-01-18T03:53:00Z")), 0.5, accuracy: 0.06)
        XCTAssertGreaterThan(Sky.moonIllumination(at: utc("2024-01-25T17:54:00Z")), 0.98)
    }

    func testFullMoonStandsOppositeTheSun() {
        let date = utc("2024-01-25T17:54:00Z")
        let sun = Sky.sun(at: date, coordinate: edinburgh).direction
        let moon = Sky.moon(at: date, coordinate: edinburgh).direction
        XCTAssertGreaterThan(angle(sun, moon), 170)
    }

    func testDirectionIsAUnitVectorPointingTheRightWay() {
        let east = Sky.Position(azimuth: 90, altitude: 0).direction
        assertClose(east, Vector3(1, 0, 0))
        let overhead = Sky.Position(azimuth: 33, altitude: 90).direction
        assertClose(overhead, Vector3(0, 0, 1))
    }
}

final class LightingTests: XCTestCase {
    let edinburgh = Coordinate(latitude: 55.9533, longitude: -3.1883)

    func testSummerNoonIsTheSun() {
        let date = utc("2026-06-21T12:10:00Z")
        let light = Lighting.sky(at: date, coordinate: edinburgh)
        XCTAssertEqual(light.phase, .day)
        XCTAssertEqual(light.lamp, 0, accuracy: 1e-9)
        XCTAssertGreaterThan(light.keyIntensity, 0.9)
        XCTAssertLessThan(angle(light.key, Sky.sun(at: date, coordinate: edinburgh).direction), 3)
        XCTAssertLessThan(light.softness, 0.15)
    }

    func testFullMoonMidnightIsTheMoonAndTheLamp() {
        let date = utc("2024-01-25T23:00:00Z")
        let light = Lighting.sky(at: date, coordinate: edinburgh)
        XCTAssertEqual(light.phase, .night)
        XCTAssertEqual(light.lamp, 1, accuracy: 1e-9)
        XCTAssertLessThan(angle(light.key, Sky.moon(at: date, coordinate: edinburgh).direction), 12)
        XCTAssertGreaterThan(light.keyIntensity, 0.3)
    }

    func testNewMoonMidnightIsTheFaintSky() {
        let light = Lighting.sky(at: utc("2024-01-11T00:00:00Z"), coordinate: edinburgh)
        XCTAssertGreaterThan(light.key.z, 0.9)
        XCTAssertLessThan(light.keyIntensity, 0.15)
    }

    func testTheLampComesOnThroughDusk() {
        var date = utc("2026-12-11T14:00:00Z")
        var lastLamp = -1.0
        var sawTwilight = false
        for _ in 0..<240 {
            let light = Lighting.sky(at: date, coordinate: edinburgh)
            XCTAssertGreaterThanOrEqual(light.lamp, lastLamp - 1e-9, "the lamp never dims as the sun sinks")
            lastLamp = light.lamp
            if light.phase == .twilight { sawTwilight = true }
            if (-4.5 ... -1.5).contains(light.sunAltitude) {
                XCTAssertTrue((0.2...0.95).contains(light.lamp), "part-lit in mid-dusk, got \(light.lamp)")
            }
            date.addTimeInterval(60)
        }
        XCTAssertTrue(sawTwilight)
        XCTAssertEqual(lastLamp, 1, accuracy: 1e-9)
    }

    func testLightNeverJumpsMinuteToMinute() {
        // A whole midwinter day and a whole midsummer day, minute by minute.
        for start in ["2026-12-21T00:00:00Z", "2026-06-21T00:00:00Z", "2024-01-25T00:00:00Z"] {
            var date = utc(start)
            var previous = Lighting.sky(at: date, coordinate: edinburgh)
            for _ in 0..<(24 * 60) {
                date.addTimeInterval(60)
                let light = Lighting.sky(at: date, coordinate: edinburgh)
                // When a low moon hands over to a rising sun the light swings across
                // the sky over half an hour; that's a few degrees a minute, never a jump.
                XCTAssertLessThan(angle(previous.key, light.key), 6, "at \(date)")
                XCTAssertLessThan(abs(previous.keyIntensity - light.keyIntensity), 0.05, "at \(date)")
                XCTAssertLessThan(abs(previous.lamp - light.lamp), 0.05, "at \(date)")
                previous = light
            }
        }
    }

    func testStudioLightComesFromTheUpperLeft() {
        let pose = Instrument.Pose.still(card: 0, pointer: nil)
        XCTAssertLessThan(pose.light.x, 0)
        XCTAssertGreaterThan(pose.light.y, 0)
        XCTAssertGreaterThan(pose.light.z, 0)
    }
}

final class InstrumentTests: XCTestCase {
    let rate = 1.0 / 120
    let noon = Lighting.studio

    func run(_ instrument: inout Instrument, seconds: Double, _ input: (Double) -> Instrument.Input, each: (Double, Instrument.Pose) -> Void = { _, _ in }) -> Instrument.Pose {
        var t = 0.0
        var pose = instrument.step(input(0), dt: 0)
        while t < seconds {
            t += rate
            pose = instrument.step(input(t), dt: rate)
            each(t, pose)
        }
        return pose
    }

    func flat(_ heading: Double, bearing: Double? = nil, calm: Bool = false) -> Instrument.Input {
        Instrument.Input(heading: heading, gravity: Vector3(0, 0, -1), bearing: bearing, lighting: noon, calm: calm)
    }

    // MARK: The card

    func testCardSettlesToNorthWithOneSmallOvershoot() {
        var instrument = Instrument(startingSwing: 30)
        var lowest = 0.0
        let pose = run(&instrument, seconds: 6, { _ in self.flat(0) }) { _, p in lowest = min(lowest, p.card) }
        XCTAssertEqual(pose.card, 0, accuracy: 0.3)
        XCTAssertTrue((1.5...7).contains(-lowest), "overshoot \(lowest)")
        XCTAssertTrue(instrument.isAtRest)
    }

    func testCalmCardDoesNotOvershoot() {
        var instrument = Instrument(startingSwing: 30)
        var lowest = 0.0
        _ = run(&instrument, seconds: 6, { _ in self.flat(0, calm: true) }) { _, p in lowest = min(lowest, p.card) }
        XCTAssertGreaterThan(lowest, -0.2)
    }

    func testCardCounterRotatesWithTheHeading() {
        var instrument = Instrument()
        let pose = run(&instrument, seconds: 5, { _ in self.flat(90) })
        XCTAssertEqual(pose.card, -90, accuracy: 0.5)
    }

    func testCardTakesTheShortWayRoundThroughNorth() {
        var instrument = Instrument()
        var previous: Double?
        _ = run(&instrument, seconds: 4, { t in self.flat(350 + min(t, 2) * 10) }) { _, p in
            if let previous { XCTAssertLessThan(abs(p.card - previous), 3) }
            previous = p.card
        }
        XCTAssertEqual(previous ?? 0, -370, accuracy: 0.5)
    }

    func testAQuickTurnDragsTheCardAndItSwingsBack() {
        var instrument = Instrument()
        var dragged = 0.0
        let pose = run(&instrument, seconds: 6, { t in self.flat(min(t / 0.5, 1) * 90) }) { t, p in
            let world = p.card + min(t / 0.5, 1) * 90 // the card's north mark from true north
            dragged = max(dragged, world)
        }
        XCTAssertGreaterThan(dragged, 2, "the liquid carries the card round a little")
        XCTAssertEqual(pose.card + 90, 0, accuracy: 0.5)
    }

    func testGyroTurnRateDragsTheSameWay() {
        // Turning clockwise seen from above is a negative rotation about up.
        var instrument = Instrument()
        var dragged = 0.0
        _ = run(&instrument, seconds: 1, { t in
            Instrument.Input(heading: min(t / 0.5, 1) * 90, gravity: Vector3(0, 0, -1),
                             rotationRate: Vector3(0, 0, t < 0.5 ? -Double.pi : 0), lighting: self.noon)
        }) { t, p in dragged = max(dragged, p.card + min(t / 0.5, 1) * 90) }
        XCTAssertGreaterThan(dragged, 2)
    }

    // MARK: The pointer

    func testPointerSitsAtTheBearingAndSwingsToANewOne() {
        var instrument = Instrument()
        var pose = run(&instrument, seconds: 1, { _ in self.flat(0, bearing: 30) })
        XCTAssertEqual(pose.pointer! - pose.card, 30, accuracy: 0.01, "first appearance doesn't swing")
        var highest = 0.0
        pose = run(&instrument, seconds: 3, { _ in self.flat(0, bearing: 120) }) { _, p in highest = max(highest, p.pointer! - p.card) }
        XCTAssertEqual(pose.pointer! - pose.card, 120, accuracy: 0.2)
        XCTAssertLessThan(highest, 125)
    }

    func testPointerTakesTheShortWayAndHidesWithoutAPub() {
        var instrument = Instrument()
        _ = run(&instrument, seconds: 1, { _ in self.flat(0, bearing: 350) })
        let pose = run(&instrument, seconds: 3, { _ in self.flat(0, bearing: 10) })
        XCTAssertEqual(pose.pointer! - pose.card, 370, accuracy: 0.2)
        XCTAssertNil(instrument.step(flat(0), dt: rate).pointer)
    }

    // MARK: The bubble

    func gravity(towardYou degrees: Double, right: Double = 0) -> Vector3 {
        let a = degrees * Double.pi / 180, b = right * Double.pi / 180
        return Vector3(sin(b), -sin(a) * cos(b), -cos(a) * cos(b))
    }

    func testBubbleGrowsWithAge() {
        XCTAssertEqual(Instrument.bubbleRadius(patina: 0), 0)
        XCTAssertEqual(Instrument.bubbleRadius(patina: 0.1), 0)
        let young = Instrument.bubbleRadius(patina: 0.36), old = Instrument.bubbleRadius(patina: 1)
        XCTAssertGreaterThan(young, 0.015)
        XCTAssertGreaterThan(old, young)
        XCTAssertLessThanOrEqual(old, 0.04)
        XCTAssertEqual(Instrument.Tuning.standard.bubbleRadius, 0, "new brass has no bubble")
    }

    func aged() -> Instrument {
        var instrument = Instrument()
        instrument.tuning.bubbleRadius = Instrument.bubbleRadius(patina: 0.6)
        return instrument
    }

    func testBubbleIsALevel() {
        let dome = Instrument.Tuning.standard.domeRatio
        for (tilt, expected) in [(0.0, 0.0), (5.0, dome * sin(5 * Double.pi / 180))] {
            var instrument = aged()
            let pose = run(&instrument, seconds: 3, { _ in
                Instrument.Input(heading: 0, gravity: self.gravity(towardYou: tilt), lighting: self.noon)
            })
            XCTAssertEqual(pose.bubble.y, expected, accuracy: 0.01, "at \(tilt)°")
            XCTAssertEqual(pose.bubble.x, 0, accuracy: 0.01)
        }
    }

    func testBubbleRidesAgainstTheRimWhenYouHoldItToRead() {
        var instrument = aged()
        let pose = run(&instrument, seconds: 3, { _ in
            Instrument.Input(heading: 0, gravity: self.gravity(towardYou: 40), lighting: self.noon)
        }) { _, p in XCTAssertLessThanOrEqual(p.bubble.length, 0.95 - p.bubbleRadius + 1e-9) }
        XCTAssertGreaterThan(pose.bubble.y, 0.85)
        XCTAssertGreaterThan(pose.bubbleRadius, 0)
    }

    // MARK: Light on the glass and brass

    func pose(light key: Vector3, heading: Double = 0, gravity: Vector3 = Vector3(0, 0, -1)) -> Instrument.Pose {
        var instrument = Instrument()
        var lighting = Lighting.studio
        lighting.key = key.normalized
        return run(&instrument, seconds: 0.1, { _ in
            Instrument.Input(heading: heading, gravity: gravity, lighting: lighting)
        })
    }

    func testOverheadLightGlintsInTheMiddleAndCastsNoShadow() {
        let p = pose(light: Vector3(0, 0, 1))
        XCTAssertLessThan(p.glint.length, 0.01)
        XCTAssertLessThan(p.shadow(height: 1).length, 0.01)
        XCTAssertLessThan(p.sheenContrast, 0.05)
    }

    func testGlintAndShadowFollowTheSun() {
        // Lying flat facing north, the sun in the south: the glint sits toward
        // the bottom of the glass and shadows fall toward the top.
        let south = Sky.Position(azimuth: 180, altitude: 45).direction
        let p = pose(light: south)
        XCTAssertLessThan(p.glint.y, -0.3)
        XCTAssertEqual(p.glint.x, 0, accuracy: 1e-6)
        XCTAssertGreaterThan(p.shadow(height: 1).y, 0)
        XCTAssertGreaterThan(p.glintStrength, 0.3)

        // Turn to face east and the same sun is now off to your right.
        let turned = pose(light: south, heading: 90)
        XCTAssertGreaterThan(turned.glint.x, 0.3)
        XCTAssertLessThan(turned.shadow(height: 1).x, 0)
    }

    func testTiltingSlidesTheGlint() {
        let east = Sky.Position(azimuth: 90, altitude: 50).direction
        let flat = pose(light: east)
        let tipped = pose(light: east, gravity: Vector3(sin(0.3), 0, -cos(0.3)))
        XCTAssertGreaterThan(abs(flat.glint.x - tipped.glint.x), 0.1)
    }

    func testLightBelowTheGlassMakesNoGlint() {
        let p = pose(light: Vector3(0, 0.2, -1))
        XCTAssertEqual(p.glintStrength, 0, accuracy: 1e-9)
        XCTAssertEqual(p.rimCatch, 0, accuracy: 1e-9)
    }

    func testALowLightCatchesTheRimOnItsOwnSide() {
        // The sun 8° up in the east, the phone flat facing north: it misses the
        // face of the dome and lights the rim at three o'clock.
        let p = pose(light: Sky.Position(azimuth: 90, altitude: 8).direction)
        XCTAssertLessThan(p.glintStrength, 0.05)
        XCTAssertGreaterThan(p.rimCatch, 0.5)
        XCTAssertEqual(p.rimAngle, 0, accuracy: 0.5)
        XCTAssertLessThan(pose(light: Vector3(0, 0, 1)).rimCatch, 0.01)
    }

    func testSheenLinesUpWithTheLight() {
        XCTAssertEqual(pose(light: Vector3(1, 0, 0.6)).sheenAngle, 0, accuracy: 0.5)
        XCTAssertEqual(pose(light: Vector3(0, 1, 0.6)).sheenAngle, -90, accuracy: 0.5)
        XCTAssertGreaterThan(pose(light: Vector3(1, 0, 0.2)).sheenContrast, 0.8)
    }

    func testShadowsLengthenAsTheLightLowersButStayBounded() {
        let high = pose(light: Sky.Position(azimuth: 180, altitude: 70).direction).shadow(height: 1).length
        let low = pose(light: Sky.Position(azimuth: 180, altitude: 15).direction).shadow(height: 1).length
        XCTAssertGreaterThan(low, high)
        XCTAssertLessThanOrEqual(low, 2.5 + 1e-9)
    }

    func testTheCardIsAlwaysLegible() {
        let edinburgh = Coordinate(latitude: 55.9533, longitude: -3.1883)
        var date = utc("2024-01-11T00:00:00Z") // a new moon: the darkest night there is
        for _ in 0..<48 {
            for g in [Vector3(0, 0, -1), Vector3(0, -0.64, -0.77), Vector3(0, -1, 0), Vector3(0.5, 0, 0.86)] {
                var instrument = Instrument()
                let p = instrument.step(Instrument.Input(heading: 123, gravity: g, lighting: .sky(at: date, coordinate: edinburgh)), dt: 0)
                XCTAssertGreaterThanOrEqual(min(p.cardLight.r, p.cardLight.g, p.cardLight.b), 0.62)
                XCTAssertGreaterThanOrEqual(min(p.brassLight.r, p.brassLight.g, p.brassLight.b), 0.5)
                XCTAssertTrue((0...1).contains(p.shadowStrength))
            }
            date.addTimeInterval(1800)
        }
    }

    // MARK: Depth and touch

    func testEyeAndUpFollowTheGrip() {
        var instrument = Instrument()
        _ = run(&instrument, seconds: 2, { _ in self.flat(0) })
        let tipped = instrument.step(Instrument.Input(heading: 0, gravity: gravity(towardYou: 12), lighting: noon), dt: rate)
        XCTAssertGreaterThan(tipped.up.y, 0.15, "world up leans toward the top of the screen")
        XCTAssertGreaterThan(tipped.eye.y, 0.05, "your eye is now over the top half")
        XCTAssertEqual(tipped.eye.length, 1, accuracy: 1e-9)
    }

    func testTippingTheGlassShowsParallaxThatFades() {
        var instrument = Instrument()
        _ = run(&instrument, seconds: 2, { _ in self.flat(0) })
        let tipped = Instrument.Input(heading: 0, gravity: gravity(towardYou: 12), lighting: noon)
        let first = instrument.step(tipped, dt: rate)
        XCTAssertGreaterThan(first.cardShift.y, 0.005, "you look in over the raised top, so the card seems to slide toward it")
        XCTAssertGreaterThan(first.floorShift.y, first.cardShift.y, "the floor is deeper, so it slides further")
        var later = first
        for _ in 0..<(120 * 12) { later = instrument.step(tipped, dt: rate) }
        XCTAssertLessThan(later.cardShift.length, 0.001)
    }

    func testNoGripIsRememberedBeforeTheFirstGravityReading() {
        var instrument = Instrument()
        _ = instrument.step(Instrument.Input(heading: 0, gravity: nil, lighting: noon), dt: rate)
        let held = instrument.step(Instrument.Input(heading: 0, gravity: gravity(towardYou: 38), lighting: noon), dt: rate)
        XCTAssertEqual(held.cardShift.length, 0, accuracy: 1e-12, "the first real tilt is the grip, so nothing slides")
        XCTAssertEqual(held.floorShift.length, 0, accuracy: 1e-12)
    }

    func testCalmHasNoParallaxOrRocking() {
        var instrument = aged()
        _ = run(&instrument, seconds: 1, { _ in self.flat(0, calm: true) })
        let p = instrument.step(Instrument.Input(heading: 0, gravity: gravity(towardYou: 20), lighting: noon, calm: true), dt: rate)
        XCTAssertEqual(p.cardShift, .zero)
        XCTAssertEqual(p.cardTilt, .zero)
        XCTAssertGreaterThan(p.bubbleRadius, 0, "Reduce Motion keeps the compass's own bubble")
    }

    func testTappingTheGlassRocksTheCardAndItSettles() {
        var instrument = Instrument()
        _ = run(&instrument, seconds: 3, { _ in self.flat(0) })
        XCTAssertTrue(instrument.isAtRest)
        instrument.knock(at: Vector2(0, 0.8))
        XCTAssertFalse(instrument.isAtRest)
        var dipped = 0.0
        _ = run(&instrument, seconds: 6, { _ in self.flat(0) }) { _, p in dipped = min(dipped, p.cardTilt.x) }
        XCTAssertLessThan(dipped, -0.5, "pressed near the top, the top edge dips away")
        XCTAssertTrue(instrument.isAtRest)
    }

    func testRockingTheBowlRocksTheCardWithinItsStops() {
        var instrument = Instrument()
        var most = 0.0
        _ = run(&instrument, seconds: 2, { t in
            Instrument.Input(heading: 0, gravity: self.gravity(towardYou: 30 * sin(t * 6)), lighting: self.noon)
        }) { _, p in most = max(most, p.cardTilt.length) }
        XCTAssertGreaterThan(most, 0.5)
        XCTAssertLessThanOrEqual(most, Instrument.Tuning.standard.maxTilt + 1e-9)
    }

    // MARK: Housekeeping

    func testLongPausesAreShortened() {
        var instrument = Instrument(startingSwing: 40)
        let p = instrument.step(flat(0), dt: 5)
        XCTAssertTrue(p.card.isFinite)
        XCTAssertLessThan(abs(p.card), 40)
        XCTAssertTrue(instrument.step(flat(0), dt: .nan).card.isFinite)
    }

    func testVisibleDifference() {
        let a = Instrument.Pose.still(card: 10, pointer: 30)
        var b = a
        XCTAssertFalse(a.isVisiblyDifferent(from: b))
        b.card += 0.005
        XCTAssertFalse(a.isVisiblyDifferent(from: b))
        b.card += 0.05
        XCTAssertTrue(a.isVisiblyDifferent(from: b))
        XCTAssertTrue(a.isVisiblyDifferent(from: Instrument.Pose.still(card: 10, pointer: nil)))
    }

    func testStillPose() {
        let p = Instrument.Pose.still(card: -18, pointer: 52)
        XCTAssertEqual(p.card, -18)
        XCTAssertEqual(p.pointer, 34)
        XCTAssertEqual(p.bubbleRadius, 0)
        assertClose(p.light, Lighting.studio.key)
        assertClose(p.eye, Vector3(0, 0, 1))
        assertClose(p.up, Vector3(0, 0, 1))
        XCTAssertEqual(p.lightAngle, -atan2(Lighting.studio.key.y, Lighting.studio.key.x) * 180 / .pi, accuracy: 1e-9)
        XCTAssertTrue((-180 ... -90).contains(p.lightAngle), "upper left is between 9 and 12 o'clock, got \(p.lightAngle)")
    }
}
