import Foundation

/// Every word the survey says, kept in one place like `PassageText`. The
/// numbers are readouts: soundings made and still to make, the radius the
/// chart is sound for round you, the pubs charted in it.
public enum SurveyText {
    /// The status line and the board's answer line while a survey sounds:
    /// "Taking soundings · 3 of 7". The total is what's known to be needed
    /// now; it grows when a sounding comes back full and its tile is split.
    public static func sounding(done: Int, of total: Int) -> String {
        "Taking soundings · \(done) of \(max(done, total))"
    }

    /// The plate's small row before the first bearing.
    public static func plateSounding(done: Int, of total: Int) -> String {
        "Taking soundings: \(done) of \(max(done, total))."
    }

    /// Settings, under Charts: "Surveyed 21:12 · 5.4 sea miles round you · 5 pubs."
    /// The radius is how far round you every pub is charted, and the count is
    /// the pubs within it. `time` and `radius` come formatted (the user's clock and units).
    /// A no-break space before each dot, so a wrap never starts a line with one.
    public static func readout(time: String, radius: String, pubs: Int) -> String {
        let dot = PassageText.noBreak + "· "
        return "Surveyed \(time)\(dot)\(radius) round you\(dot)\(pubs) pub\(pubs == 1 ? "" : "s")."
    }

    /// Settings while the first chart is being sounded.
    public static let readoutNone = "Not surveyed yet."

    /// Settings, and a notice once, when a survey that was due couldn't be made.
    public static func outOfReach(since time: String) -> String {
        "Charts out of reach. Using the \(time) survey."
    }

    /// Settings, for Google Places only: what the last survey cost in requests.
    public static func requests(_ n: Int) -> String {
        "The last survey asked Google \(n) time\(n == 1 ? "" : "s")."
    }

    public static let surveyAgain = "Survey again"
    public static let surveyAgainHint = "Charts the pubs around you afresh."
    /// The button's value while it waits out `Survey.byHandGap`.
    public static let justSurveyed = "Surveyed a moment ago."
    /// Its value while the charts hold the survey back (a throttle, or the
    /// minute's allowance), until they'll take a request again.
    public static let heldBack = "Charts out of reach for now."
    /// Its value once Google's allowance for the night is spent: nothing more
    /// can be sounded from Google before 06:00.
    public static let nightSpent = "The night's Google allowance is spent."
    /// Its value before there's a position to survey from.
    public static let noFix = "Waiting for a position."

    /// The plate, with nothing charted to offer, once the survey can ask no
    /// more (its allowance or the night's spent): it says nothing of trying
    /// again, since nothing will until a new chart is begun.
    public static let allowanceSpent = "The survey's allowance is spent for now."

    /// A notice once a survey asked for by hand is done; VoiceOver says it too.
    public static func surveyed(pubs: Int, radius: String) -> String {
        "Chart surveyed: \(pubs) pub\(pubs == 1 ? "" : "s") within \(radius)."
    }

    /// The plate's subtitle when the chart has nothing open.
    public static func nothingOpen(within radius: String) -> String {
        "Nothing open within \(radius)."
    }

    /// Every fixed line, with samples, for the test that keeps them clean.
    public static var all: [String] {
        [sounding(done: 3, of: 7), plateSounding(done: 3, of: 7), readout(time: "21:12", radius: "5.4 sea miles", pubs: 5),
         readoutNone, outOfReach(since: "21:12"), requests(6), requests(1), surveyAgain, surveyAgainHint, justSurveyed,
         heldBack, nightSpent, noFix, allowanceSpent,
         surveyed(pubs: 47, radius: "1.2 km"), surveyed(pubs: 1, radius: "300 m"), nothingOpen(within: "10 km")]
    }
}
