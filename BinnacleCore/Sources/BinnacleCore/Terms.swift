import Foundation

/// Binnacle's terms and disclaimers. This is a draft: the final text comes
/// from the owner and a lawyer. While `isDraft` is true the app says so on
/// the page, and phase 7's release check (not written yet) refuses to ship.
public enum Terms {
    /// Raise when the final text changes what someone agreed to. The
    /// passenger order is shown again at the next throw of the ship.
    public static let version = 1
    public static let isDraft = true
    public static let dated = "December 2026"

    public struct Section: Hashable, Sendable {
        public var heading: String
        public var text: String
    }

    public static let sections: [Section] = [
        Section(heading: "What Binnacle is",
                text: "Binnacle points to pubs and keeps a log of the places you've been. It isn't a navigation aid for vehicles, boats or anything else, and it doesn't tell you where it's safe or lawful to go."),
        Section(heading: "Drinking and driving",
                text: "We don't allow or condone drinking and driving, or any other dangerous or illegal activity. Never drive, ride, cycle or take charge of a boat or machinery after drinking. If you've been drinking, go on foot, or as a passenger with a driver who hasn't."),
        Section(heading: "By road, as a passenger",
                text: "The ship is for getting a lift: friends with a sober driver, a licensed taxi, a bus. It chooses pubs by road travel time and never gives directions. Don't use Binnacle while you're driving, and don't ask a driver to use it."),
        Section(heading: "On foot",
                text: "The needle shows a straight-line bearing, which can cross water, railways, private land and busy roads. Follow streets and paths, obey traffic signals, and stop to read the compass. Watch the road, not the phone."),
        Section(heading: "Drink sensibly, and within the law",
                text: "You must be of legal drinking age where you are. Binnacle counts places, never drinks, and nothing in it rewards drinking."),
        Section(heading: "Pubs, hours, routes and times",
                text: "These come from Apple Maps, or from Google Places if you choose it. They can be wrong or out of date. Check before you set off. Binnacle has no tie to any pub."),
        Section(heading: "Your position",
                text: "Your position is used on the phone to take bearings and confirm arrivals. It's sent to Apple to find pubs and work out times, or to Google instead if you choose Google Places. Whichever you choose, logging an arrival sends the pub's position to Apple to look up its country and town. Your log stays on this phone."),
        Section(heading: "No warranty",
                text: "Binnacle is provided as it is, without warranty. As far as the law allows, its makers aren't liable for loss or harm that comes from using it. Nothing here takes away rights you have under the law where you live."),
    ]

    /// The last line of the page.
    public static var versionLine: String {
        "Terms version \(version)\(isDraft ? " (draft)" : ""), \(dated)."
    }

    /// Under the title while the text is a draft.
    public static let draftNote = "The final text will come from Binnacle's owner and a lawyer."
}

/// Every word the board, the passenger order and Settings say about the
/// passage, kept here so a test can hold the line: the ship is for
/// passengers, and nothing ever tells anyone to drive.
public enum PassageText {
    // The lip and the stations.
    public static func station(_ needle: NeedleMode) -> String { needle == .pub ? "Pub" : "North" }
    public static func station(_ passage: PassageMode) -> String { passage == .foot ? "On foot" : "Passenger" }
    public static let needleCaption = "Needle"
    public static let passageCaption = "Passage"

    /// "on foot" / "by road", after the minutes.
    public static func by(_ passage: PassageMode) -> String { passage == .foot ? "on foot" : "by road" }

    /// The answer line: what the compass is set to now. The minutes never
    /// break from their number, or from "about", when the line wraps.
    public static func answer(pub name: String, figures: RouteFigures, passage: PassageMode) -> String {
        "\(name)\(dot)\(plateMinutes(figures)) \(by(passage))"
    }
    public static func answerNorth(heading: Int, isTrue: Bool, point: String) -> String {
        "Heading \(degrees(heading, isTrue: isTrue))\(dot)\(point)"
    }
    public static func answerAlongside(_ name: String) -> String { "Alongside \(name)" }
    public static func answerWaiting(_ passage: PassageMode?) -> String {
        guard let passage else { return "Taking a bearing…" }
        return "Taking a bearing \(by(passage))…"
    }
    public static let answerNoPubs = "No pubs in range"
    public static let answerLocationOff = "Location is off"

    /// "023° true" / "023° magnetic". Caps labels upper-case it.
    public static func degrees(_ heading: Int, isTrue: Bool) -> String {
        String(format: "%03d", ((heading % 360) + 360) % 360) + "° " + (isTrue ? "true" : "magnetic")
    }

    // The standing line, under the switches.
    public static let passengerLine = "You're the passenger. Whoever drives doesn't drink."
    public static let footRoutesLine = "Walking times, by the streets."
    public static let footEstimatesLine = "No route to hand, so walking times are estimates."
    public static let northLine = "A plain compass. Arrivals still log as ever."
    /// Every standing line the board can show, so it can keep room for the
    /// longest and not jump when the passage is thrown.
    public static let standingLines = [passengerLine, footRoutesLine, footEstimatesLine]

    // The one-time passenger order.
    public static let orderCaption = "By road, as a passenger"
    public static let orderHeadline = passengerLine
    public static let disclaimer = "Binnacle doesn't allow or condone drinking and driving, or anything dangerous or illegal."
    public static let orderBody = "For a lift with a sober driver, a taxi or a bus. Pubs are chosen by time on the road; the needle still shows the straight-line bearing. " + disclaimer
    public static let orderNote = "Choosing the ship accepts the Terms and disclaimers."
    /// VoiceOver's hint on the note, whose label is the whole sentence.
    public static let orderNoteHint = "Opens the terms and disclaimers."
    public static let orderAccept = "I'm the passenger"
    public static let orderDecline = "Stay on foot"

    // The plate in north mode.
    public static let plateHeading = "Heading"
    public static let plateNoPub = "No pub chosen"
    public static let plateNoCompass = "No compass fitted"
    public static let plateNorthIsUp = "North is up."
    public static func plateBears(_ name: String, bearing: Int) -> String {
        "\(name) bears " + String(format: "%03d", ((bearing % 360) + 360) % 360) + "°"
    }

    // Notices on the status line.
    public static let newNight = "New night: back on foot."

    // Settings.
    public static let settingsHeader = "Passage"
    public static let settingsRow = "Terms and disclaimers"
    public static let settingsFooter = "The ship is for passengers: whoever drives doesn't drink. " + disclaimer
    /// Added to the footer once the order has been accepted; `date` is already formatted.
    public static func accepted(on date: String) -> String { "You accepted the passenger order on \(date)." }

    /// The plate's minutes: "5 min", or "about 5 min" for an estimate, held
    /// together by no-break spaces so a wrapping line never strands "min".
    public static func plateMinutes(_ figures: RouteFigures) -> String {
        (figures.isEstimate ? "about" + noBreak : "") + "\(figures.minutes)" + noBreak + "min"
    }

    /// A space a line never breaks at.
    public static let noBreak = "\u{00A0}"

    /// The " · " between the parts of a line that may wrap: a no-break space
    /// before the dot, so a wrapped line never starts with one (bold type, a
    /// long pub name). Single-line rows and strings split on " · " keep the
    /// plain one.
    public static let dot = noBreak + "· "

    // VoiceOver.
    /// "5 minutes on foot", "about 5 minutes on foot", "2 minutes by road".
    public static func spokenTime(_ figures: RouteFigures, passage: PassageMode) -> String {
        let n = figures.minutes
        return (figures.isEstimate ? "about " : "") + "\(n) minute\(n == 1 ? "" : "s") \(by(passage))"
    }
    /// After the needle comes back to the pub, or the passage goes back on foot.
    public static func announcePub(_ name: String, figures: RouteFigures, passage: PassageMode) -> String {
        "Pointing to \(name), \(spokenTime(figures, passage: passage))."
    }
    /// After the ship takes effect.
    public static func announceRoad(_ name: String, figures: RouteFigures) -> String {
        let n = figures.minutes
        return "By road, as a passenger. \(name), " + (figures.isEstimate ? "about " : "") + "\(n) minute\(n == 1 ? "" : "s")."
    }
    /// A passage that took effect with no pub to point at.
    public static func announcePassage(_ passage: PassageMode) -> String { switchValue(passage) + "." }
    /// After the needle is thrown to north. `point` is a name from `CompassPoint`.
    public static func announceNorth(heading: Int, isTrue: Bool, point: String) -> String {
        (isTrue ? "True north" : "Magnetic north") + ". Heading \(wrapped(heading)) degrees, \(point.lowercased())."
    }
    public static let announceNoCompass = "North is up. No compass fitted."
    /// Once per arrival, while the board covers the Log arrival button.
    public static func announceArrival(_ name: String) -> String { "At \(name). Close the switches to log your arrival." }
    /// The compass's spoken summary in north mode.
    public static func spokenNorth(heading: Int, isTrue: Bool, point: String, pub: String?, bearing: Int?) -> String {
        var text = "Compass. Heading \(wrapped(heading)) degrees \(isTrue ? "true" : "magnetic"), \(point.lowercased())."
        if let pub, let bearing { text += " \(pub) bears \(wrapped(bearing)) degrees." }
        return text
    }

    private static func wrapped(_ degrees: Int) -> Int { ((degrees % 360) + 360) % 360 }

    public static func lipValue(needle: NeedleMode, passage: PassageMode) -> String {
        let n = needle == .pub ? "Needle to the pub" : "Needle to true north"
        let p = passage == .foot ? "on foot" : "by road as a passenger"
        return "\(n), \(p)."
    }
    public static func switchValue(_ needle: NeedleMode) -> String { needle == .pub ? "Points to the pub" : "Points to true north" }
    public static func switchValue(_ passage: PassageMode) -> String { passage == .foot ? "On foot" : "By road, as a passenger" }
    /// What a double tap on a switch does, from where it is now.
    public static func switchHint(_ needle: NeedleMode) -> String {
        needle == .pub ? "Double-tap to point to true north." : "Double-tap to point to the pub."
    }
    public static func switchHint(_ passage: PassageMode) -> String {
        passage == .foot ? "Double-tap to go by road, as a passenger." : "Double-tap to go on foot."
    }

    /// Every fixed line, for the test that keeps them clean.
    public static var all: [String] {
        var lines: [String] = NeedleMode.allCases.map { station($0) }
        lines += PassageMode.allCases.map { station($0) }
        lines += PassageMode.allCases.flatMap { [by($0), answerWaiting($0), switchValue($0)] }
        lines += NeedleMode.allCases.map { switchValue($0) }
        lines += NeedleMode.allCases.map { switchHint($0) } + PassageMode.allCases.map { switchHint($0) }
        lines += [needleCaption, passageCaption, answerNoPubs, answerLocationOff, answerWaiting(nil),
                  passengerLine, footRoutesLine, footEstimatesLine, northLine]
        lines += [orderCaption, orderHeadline, orderBody, orderNote, orderNoteHint, orderAccept, orderDecline]
        lines += [plateHeading, plateNoPub, plateNoCompass, plateNorthIsUp]
        lines += [newNight, settingsHeader, settingsRow, settingsFooter]
        lines += NeedleMode.allCases.flatMap { n in PassageMode.allCases.map { lipValue(needle: n, passage: $0) } }
        lines += Terms.sections.flatMap { [$0.heading, $0.text] }
        lines += [Terms.draftNote, accepted(on: "11 December 2026"), announceNoCompass]
        lines += spokenSamples
        return lines
    }

    /// The lines made from a pub's name and figures, filled in with samples.
    private static var spokenSamples: [String] {
        let name = "The Ship's Lantern"
        var lines: [String] = []
        for basis in [RouteFigures.Basis.route, .estimate] {
            let f = RouteFigures(metres: 377, seconds: 283, basis: basis)
            lines += [plateMinutes(f), announceRoad(name, figures: f)]
            for p in PassageMode.allCases {
                lines += [answer(pub: name, figures: f, passage: p), spokenTime(f, passage: p), announcePub(name, figures: f, passage: p)]
            }
        }
        lines += PassageMode.allCases.map { announcePassage($0) }
        lines += [answerNorth(heading: 23, isTrue: true, point: "North-north-east"), answerAlongside(name)]
        lines += [announceNorth(heading: 23, isTrue: false, point: "North-north-east"), announceArrival(name)]
        lines += [spokenNorth(heading: 23, isTrue: true, point: "North-north-east", pub: name, bearing: 30)]
        lines += [plateBears(name, bearing: 30)]
        return lines
    }
}
