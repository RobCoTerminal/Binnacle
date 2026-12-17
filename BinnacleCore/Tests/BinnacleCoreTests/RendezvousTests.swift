import XCTest
@testable import BinnacleCore

final class RendezvousTests: XCTestCase {
    private func pub(_ source: Pub.Source, id: String = "google:ChIJabc-123_x", address: String? = "12 The Shore, Leith") -> Pub {
        Pub(id: id, name: "The Ship's Lantern", coordinate: Coordinate(latitude: 55.976543, longitude: -3.171234),
            address: address, rating: 4.5, ratingCount: 210, isOpen: true, closesAt: Date(timeIntervalSince1970: 1_800_000_000),
            source: source)
    }

    func testCarriesThePubAndNothingAboutYou() {
        let r = Rendezvous(pub: pub(.googlePlaces), serial: 417)
        XCTAssertEqual(r.all, ["Rendezvous", "The Ship's Lantern", "12 The Shore", "Leith", "Google Maps", "Binnacle · No. 0417"])
        // No rating, no hours, no coordinate on the card or in its words.
        let words = (r.all + [r.shareText]).joined(separator: " ")
        XCTAssertFalse(words.contains("4.5"))
        XCTAssertFalse(words.contains("55.97"))
    }

    func testGoogleLinkIsGooglesWithThePlaceID() throws {
        let r = Rendezvous(pub: pub(.googlePlaces), serial: 1)
        let url = try XCTUnwrap(r.mapsURL)
        let c = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertEqual(c.host, "www.google.com")
        XCTAssertEqual(c.path, "/maps/search/")
        let items = Dictionary(uniqueKeysWithValues: (c.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(items["api"], "1")
        XCTAssertEqual(items["query"], "The Ship's Lantern, 12 The Shore, Leith")
        XCTAssertEqual(items["query_place_id"], "ChIJabc-123_x")
        // Google's coordinate never goes into a link.
        XCTAssertFalse(url.absoluteString.contains("55.97"))
    }

    func testAppleLinkIsApplesWithTheCoordinate() throws {
        let r = Rendezvous(pub: pub(.appleMaps, id: "55.97654,-3.17123"), serial: 1)
        XCTAssertNil(r.attribution)
        let c = try XCTUnwrap(r.mapsURL.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) })
        XCTAssertEqual(c.host, "maps.apple.com")
        let items = Dictionary(uniqueKeysWithValues: (c.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(items["q"], "The Ship's Lantern")
        XCTAssertEqual(items["ll"], "55.976543,-3.171234")
    }

    func testShareText() {
        let r = Rendezvous(pub: pub(.googlePlaces), serial: 1)
        let lines = r.shareText.split(separator: "\n").map(String.init)
        XCTAssertEqual(lines.first, "Rendezvous at The Ship's Lantern, 12 The Shore, Leith.")
        XCTAssertEqual(lines.count, 2)
        XCTAssertTrue(lines[1].hasPrefix("https://www.google.com/maps/search/?"))
    }

    func testAddressParts() {
        XCTAssertTrue(Rendezvous.addressParts(nil) == (nil, nil))
        XCTAssertTrue(Rendezvous.addressParts("") == (nil, nil))
        XCTAssertTrue(Rendezvous.addressParts("Shore Road") == ("Shore Road", nil))
        XCTAssertTrue(Rendezvous.addressParts("12 The Shore, Edinburgh EH6 6QW") == ("12 The Shore", "Edinburgh"))
        XCTAssertTrue(Rendezvous.addressParts("12 The Shore, Leith, Edinburgh, UK") == ("12 The Shore", "Leith"))
        XCTAssertTrue(Rendezvous.addressParts("Kirkwall KW15 1GU, Orkney") == ("Kirkwall KW15 1GU", "Orkney"))
        XCTAssertTrue(Rendezvous.addressParts("Main St, 10115 Berlin") == ("Main St", "Berlin"))
        XCTAssertTrue(Rendezvous.addressParts("Main St, 10115") == ("Main St", nil))
        XCTAssertTrue(Rendezvous.addressParts(" , Stromness") == ("Stromness", nil))
    }

    func testNoAddress() {
        let r = Rendezvous(pub: pub(.googlePlaces, address: nil), serial: 1)
        XCTAssertNil(r.street)
        XCTAssertNil(r.town)
        XCTAssertEqual(r.shareText.split(separator: "\n").first, "Rendezvous at The Ship's Lantern.")
    }
}
