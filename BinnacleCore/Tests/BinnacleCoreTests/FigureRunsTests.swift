import XCTest
@testable import BinnacleCore

final class FigureRunsTests: XCTestCase {
    private func runs(_ text: String) -> [String] {
        FigureRuns.split(text).map { $0.isFigure ? "[\($0.text)]" : $0.text }
    }

    func testHeadingsAndDistancesAreOneRun() {
        XCTAssertEqual(runs("030°"), ["[030°]"])
        XCTAssertEqual(runs("030° true"), ["[030°]", " true"])
        XCTAssertEqual(runs("1.2"), ["[1.2]"])
        XCTAssertEqual(runs("0.4"), ["[0.4]"])
    }

    func testCountsInWords() {
        XCTAssertEqual(runs("Bearing 1 of 5"), ["Bearing ", "[1]", " of ", "[5]"])
        XCTAssertEqual(runs("Bearing 88 of 88"), ["Bearing ", "[88]", " of ", "[88]"])
    }

    func testTimesKeepTheirColon() {
        XCTAssertEqual(runs("Open till 11:30\u{202F}PM"), ["Open till ", "[11:30]", "\u{202F}PM"])
        XCTAssertEqual(runs("23:30"), ["[23:30]"])
    }

    func testPunctuationBesideAFigureStaysWithTheWords() {
        XCTAssertEqual(runs("Bears 030°, 0.4 mi."), ["Bears ", "[030°]", ", ", "[0.4]", " mi."])
        XCTAssertEqual(runs("of 5."), ["of ", "[5]", "."])
        XCTAssertEqual(runs("No. 0417"), ["No. ", "[0417]"])
        XCTAssertEqual(runs("°5"), ["°", "[5]"])
    }

    func testNoFiguresOrOnlyFigures() {
        XCTAssertEqual(runs("Binnacle"), ["Binnacle"])
        XCTAssertEqual(runs(""), [])
        XCTAssertEqual(runs("2026"), ["[2026]"])
    }

    func testOnlyAsciiDigitsAreFigures() {
        // Other scripts' digits stay in the words' face, which carries them.
        XCTAssertEqual(runs("٣ min"), ["٣ min"])
    }

    func testRunsJoinBackToTheText() {
        for text in ["5 min on foot · Open till 1:36 AM", "BINNACLE · NO. 0417", "12,5 km", "1.", ".5", "a:1:b"] {
            XCTAssertEqual(FigureRuns.split(text).map(\.text).joined(), text)
        }
    }
}
