import XCTest

/// An audit issue that is the design's, not a fault: let through only when its audit type,
/// its screen and its element all match. Every entry is Claude's default, with its reason
/// and the code it points to; the owner can change or drop any of them. Nothing else is let
/// through: an issue that matches no entry fails the test.
///
/// None of them is a clipped-text issue, so the plan's question, text cut off at large
/// sizes, stays a plain pass or fail. Each run's `<screen>.<size>.audit` attachments list
/// every issue raised, so an entry can be added, narrowed or dropped from what a run shows.
struct KnownIssue: Sendable {
    let audit: XCUIAccessibilityAuditType
    /// nil: any element type.
    let elementType: XCUIElement.ElementType?
    let match: Match
    /// nil: any screen.
    let screens: Set<String>?
    let why: String

    enum Match: Sendable {
        case label(Set<String>)
        case labelPrefix(String)
        case identifier(String)
        /// Small caps (`CapsLabel`): a label with a letter in it, all in capitals, for an issue
        /// that says the text sizes are partly supported (it grows, then stops).
        case capsPartlyScaled
        /// One of these labels on a button in a sheet's navigation bar (its frame ends within
        /// the top 150 pt).
        case barButton(Set<String>)
        /// A control shown disabled.
        case disabled

        @MainActor func matches(_ element: any XCUIElementSnapshot, description: String) -> Bool {
            switch self {
            case .label(let labels): labels.contains(element.label)
            case .labelPrefix(let prefix): element.label.hasPrefix(prefix)
            case .identifier(let id): element.identifier == id
            case .capsPartlyScaled:
                element.label.contains(where: \.isLetter)
                    && element.label == element.label.uppercased()
                    && description.localizedCaseInsensitiveContains("partially")
            case .barButton(let labels): labels.contains(element.label) && element.frame.maxY <= 150
            case .disabled: !element.isEnabled
            }
        }
    }
}

enum KnownIssues {
    /// The screens where the compass screen's header, dial and board are on show, under the
    /// board, the passenger order or the join card where those are up.
    static let compassScreens: Set<String> = [
        "compass", "compass-by-day", "arrival", "switches", "passenger",
        "harbour-compass", "harbour-arrival", "riding-light", "harbour-join",
    ]

    /// Claude's defaults, each with its reason.
    static let all: [KnownIssue] = [
        // Dynamic Type: words or marks that stop growing by design, where the Large Content
        // Viewer or the room they have takes over. Matched by label on the named screens.
        KnownIssue(audit: .dynamicType, elementType: .button, match: .label(["Settings"]), screens: compassScreens,
                   why: "The header's gear: a 17 pt symbol in a 44 pt glass circle that doesn't grow; a long press shows it large (Large Content Viewer). CompassScreen.swift, the header's buttons."),
        KnownIssue(audit: .dynamicType, elementType: .button, match: .labelPrefix("Logbook. Rank: "), screens: compassScreens,
                   why: "The header's logbook button: the rank grows no further than AX1 and shrinks to fit; the Large Content Viewer shows it whole. CompassScreen.swift, the header's buttons."),
        KnownIssue(audit: .dynamicType, elementType: .button, match: .labelPrefix("Demo. Harbour. "), screens: compassScreens,
                   why: "The lantern: a 28 pt mark in a 44 pt glass circle that doesn't grow, with the Large Content Viewer. CompassScreen.swift, LanternButton."),
        KnownIssue(audit: .dynamicType, elementType: nil, match: .label(["Switches", "Close switches"]), screens: compassScreens,
                   why: "The board's lip: caps labels stop growing at AX1 and the lip stays 44 pt (docs/plan.md, Open to the owner, the lip's height). CompassScreen.swift, lipHeight."),
        KnownIssue(audit: .dynamicType, elementType: nil, match: .label(["Log arrival", "Drop anchor", "Weigh anchor"]), screens: ["arrival", "harbour-arrival"],
                   why: "The arrival buttons' words stop growing at AX3, where they fill their room above the board. CompassScreen.swift, arrivalArea."),
        KnownIssue(audit: .dynamicType, elementType: nil, match: .label(["Choosing the ship accepts the Terms and disclaimers."]), screens: ["passenger"],
                   why: "The passenger order's consent note stops at AX2, so pinned above the buttons it leaves the words room. SwitchBoard.swift, the order's note."),
        KnownIssue(audit: .dynamicType, elementType: nil, match: .label(["Joining accepts the Harbour terms. Leave at any time in Settings, and everything is deleted."]), screens: ["harbour-join"],
                   why: "The join card's consent line stops at AX2, as the passenger order's does. HarbourJoinCard.swift."),
        KnownIssue(audit: .dynamicType, elementType: .staticText, match: .label(["Binnacle"]), screens: ["onboarding"],
                   why: "Onboarding's name is set at a fixed 46 pt. Theme.swift, TypeRole.menuHeading."),
        title("Logbook", on: ["logbook"]),
        title("Settings", on: ["settings", "harbour-settings"]),
        title("Terms and disclaimers", on: ["terms"]),
        title("Share", on: ["keepsake"]),
        title("Rendezvous", on: ["rendezvous"]),
        title("Harbour", on: ["harbour", "harbour-you"]),
        title("Bring aboard", on: ["bring-aboard"]),
        KnownIssue(audit: .dynamicType, elementType: .button, match: .label(["Done"]), screens: ["keepsake", "rendezvous"],
                   why: "The share sheets' Done, in the title's face, stops growing at xxLarge with the title beside it. KeepsakeSheet.swift, SheetDoneButton."),
        KnownIssue(audit: .dynamicType, elementType: .staticText, match: .capsPartlyScaled, screens: nil,
                   why: "Small caps grow with the text to AX1 and stop there, so a line of secondary caps can't crowd out what it labels. Theme.swift, CapsLabel."),
        KnownIssue(audit: .dynamicType, elementType: .staticText, match: .label(Set(ranks)), screens: compassScreens,
                   why: "The rank inside the header's logbook button grows no further than AX1 and shrinks to fit; the Large Content Viewer shows it whole. CompassScreen.swift, the header's buttons."),
        KnownIssue(audit: .dynamicType, elementType: .button, match: .barButton(["Done", "Cancel", "Save"]), screens: nil,
                   why: "A sheet's Done, Cancel or Save in its navigation bar: the system's toolbar button, which stops growing as the bar's title does, with the Large Content Viewer. SettingsView.swift, HarbourSheet.swift, HarbourSettings.swift, BringAboardView.swift, KeepsakeSheet.swift."),
        KnownIssue(audit: .contrast, elementType: .button, match: .barButton(["Done", "Cancel", "Save"]), screens: nil,
                   why: "The same bar buttons on the system's glass: light words on a dark bar measured about 10.5:1 against the glass (11.7:1 against its darkest pixels) in run 50236439048's element screenshots, so the audit's sample is taken to be the glass's. The system draws them."),
        KnownIssue(audit: .contrast, elementType: nil, match: .disabled, screens: nil,
                   why: "A control shown disabled is dimmed on purpose; contrast rules leave inactive controls out (WCAG 2.2, 1.4.3)."),

        // The dial: one element (`compass.dial`, the only accessibility identifier the app
        // has, added for these two) whose label speaks the heading and the pub. Both are
        // judgment calls and easy to drop.
        KnownIssue(audit: .elementDetection, elementType: nil, match: .identifier("compass.dial"), screens: compassScreens,
                   why: "The card's figures and the bezel's engraving are drawn in Metal as part of the instrument; the dial's label speaks what they show. CompassScreen.swift, CompassDial."),
        KnownIssue(audit: .contrast, elementType: nil, match: .identifier("compass.dial"), screens: compassScreens,
                   why: "The dial is a lit, specular Metal surface that follows the sky and the tilt; its legibility is judged from the screenshots against design/preview-compass.png. CompassScreen.swift, CompassDial."),
    ]

    /// The ranks the header can show (BinnacleCore's `RankLadder`; the demo's is Petty Officer).
    static let ranks = [
        "Landsman", "Ordinary Seaman", "Able Seaman", "Leading Hand", "Petty Officer", "Chief Petty Officer",
        "Boatswain", "Lieutenant", "Commander", "Captain", "Commodore", "Admiral",
    ]

    /// A menu's title in the pairing's face stops growing at xxLarge, as the system's title does.
    static func title(_ title: String, on screens: Set<String>) -> KnownIssue {
        KnownIssue(audit: .dynamicType, elementType: nil, match: .label([title]), screens: screens,
                   why: "A menu's title stops growing at xxLarge, as the system's title does. Theme.swift, TypesetTitle.")
    }

    /// The entry that lets `issue` through on `screen`, or nil. An issue with no element, or
    /// whose element is gone, matches nothing.
    @MainActor static func match(_ issue: XCUIAccessibilityAuditIssue, element: (any XCUIElementSnapshot)?, on screen: String) -> KnownIssue? {
        guard let element else { return nil }
        let description = issue.compactDescription
        return all.first { known in
            known.audit == issue.auditType
                && (known.screens?.contains(screen) ?? true)
                && (known.elementType == nil || known.elementType == element.elementType)
                && known.match.matches(element, description: description)
        }
    }
}
