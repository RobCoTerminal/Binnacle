import BinnacleCore
import Foundation

/// The Almanac's sample sky: Leith, where the demo's pubs are. For the
/// placeholder (shown redacted, so only its shape counts) and for the app's
/// preview page of the widgets (`-screen widgets`), at fixed moments.
enum AlmanacSample {
    static let leith = Coordinate(latitude: 55.9755, longitude: -3.1700)
    static let unst = Coordinate(latitude: 60.76, longitude: -0.85)

    static func page(at date: Date, position: Coordinate? = leith, fixDate: Date? = nil,
                     positionAllowed: Bool = true, calendar: Calendar = .autoupdatingCurrent) -> AlmanacPage {
        AlmanacPage(at: date, position: position, fixDate: fixDate ?? date,
                    positionAllowed: positionAllowed, calendar: calendar)
    }
}
