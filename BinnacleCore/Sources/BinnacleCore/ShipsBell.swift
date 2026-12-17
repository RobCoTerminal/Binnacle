import Foundation

/// Ship's time, as the bell tells it: a stroke more every half hour of a
/// four-hour watch, eight to end it, the strokes struck in pairs. The two dog
/// watches between 16:00 and 20:00 are two hours each; in the last one the
/// Royal Navy strikes one, two and three bells, then eight at 20:00
/// (Admiralty Manual of Seamanship; the US Navy strikes five, six, seven).
/// Eight bells is named for the watch it ends: midnight is "eight bells in
/// the first watch". At midnight on New Year's Day the bell is struck sixteen
/// times. Reckoned in the phone's own time zone, so a night when the clocks
/// change strikes the hours it really has.
public enum ShipsBell {
    public enum Watch: String, CaseIterable, Sendable {
        case first, middle, morning, forenoon, afternoon, firstDog, lastDog

        public var name: String {
            switch self {
            case .first: "First watch"
            case .middle: "Middle watch"
            case .morning: "Morning watch"
            case .forenoon: "Forenoon watch"
            case .afternoon: "Afternoon watch"
            case .firstDog: "First dog watch"
            case .lastDog: "Last dog watch"
            }
        }

        /// Half hours in the watch: eight, or four in the dogs.
        public var halfHours: Int { self == .firstDog || self == .lastDog ? 4 : 8 }
    }

    public struct Strike: Hashable, Sendable {
        /// Strokes struck: 1 to 8, or 16 at the new year.
        public var bells: Int
        public var watch: Watch
        /// How far through its watch this strike is, 1 to `watch.halfHours`
        /// (the last dog's eight bells is its fourth half hour).
        public var position: Int
        public var isNewYear: Bool

        /// "Five bells", "One bell", "Sixteen bells".
        public var words: String { ShipsBell.words(bells) }
    }

    /// The last strike at or before `date`, in `calendar`'s time zone.
    public static func strike(at date: Date, calendar: Calendar = .autoupdatingCurrent) -> Strike {
        let c = calendar.dateComponents([.month, .day, .hour, .minute], from: date)
        let halfHour = (c.hour ?? 0) * 2 + ((c.minute ?? 0) >= 30 ? 1 : 0) // 0 ..< 48
        if halfHour == 0 {
            let newYear = c.month == 1 && c.day == 1
            return Strike(bells: newYear ? 16 : 8, watch: .first, position: 8, isNewYear: newYear)
        }
        switch halfHour {
        case 1...32:
            let watches: [Watch] = [.middle, .morning, .forenoon, .afternoon]
            let n = (halfHour - 1) % 8 + 1
            return Strike(bells: n, watch: watches[(halfHour - 1) / 8], position: n, isNewYear: false)
        case 33...36:
            return Strike(bells: halfHour - 32, watch: .firstDog, position: halfHour - 32, isNewYear: false)
        case 37...40:
            let n = halfHour - 36
            return Strike(bells: n == 4 ? 8 : n, watch: .lastDog, position: n, isNewYear: false)
        default: // 41 ..< 48, 20:30 to 23:30
            let n = halfHour - 40
            return Strike(bells: n, watch: .first, position: n, isNewYear: false)
        }
    }

    /// The moments the bell is struck after `start`, up to and including
    /// `end`: every local :00 and :30. Every offset in use is a whole number
    /// of quarter hours, so stepping by quarter hours finds them all, an hour
    /// skipped when the clocks go forward and an hour struck twice when they
    /// go back.
    public static func strikeDates(after start: Date, through end: Date, calendar: Calendar = .autoupdatingCurrent) -> [Date] {
        let quarter = 900.0
        var t = Date(timeIntervalSinceReferenceDate: (start.timeIntervalSinceReferenceDate / quarter).rounded(.down) * quarter)
        var found: [Date] = []
        while t <= end {
            if t > start {
                let c = calendar.dateComponents([.minute, .second], from: t)
                if c.second == 0, c.minute == 0 || c.minute == 30 { found.append(t) }
            }
            t = t.addingTimeInterval(quarter)
        }
        return found
    }

    public static func words(_ bells: Int) -> String {
        let names = ["", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight"]
        if bells == 16 { return "Sixteen bells" }
        guard (1...8).contains(bells) else { return "\(bells) bells" }
        return bells == 1 ? "One bell" : "\(names[bells]) bells"
    }

    /// The strokes in their pairs: 5 bells is [2, 2, 1].
    public static func pairs(_ bells: Int) -> [Int] {
        Array(repeating: 2, count: bells / 2) + (bells % 2 == 1 ? [1] : [])
    }
}
