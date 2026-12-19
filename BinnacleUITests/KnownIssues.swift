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
    /// The audit types it answers (one, or a few).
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
        /// One of these identifiers on an element with no label and nothing in it.
        case unlabelled(Set<String>)
        /// One of these identifiers, for an issue that says the text sizes are partly
        /// supported (it grows, then fits its room).
        case partlyScaled(Set<String>)
        /// Small caps (`CapsLabel`, or the paper's fixed-face caps), for an issue that says the
        /// text sizes are partly supported (it grows, then stops): a label with a letter in it,
        /// all in capitals or with one of the identifiers the app sets on caps
        /// (`KnownIssues.capsIdentifiers`). XCTest reports a caps word drawn from a string
        /// sometimes as drawn and sometimes in its own case, even within one audit (run
        /// 50407458982: "Pub" a second after "PUB").
        case capsPartlyScaled
        /// One of these labels on a button in a sheet's navigation bar (its frame ends within
        /// the top 150 pt).
        case barButton(Set<String>)
        /// A control shown disabled.
        case disabled
        /// Inside the container with this identifier (`ScreenLayout`), for an issue that says
        /// the text sizes are partly supported.
        case insidePartlyScaled(String)
        /// Inside the container with this identifier, whatever the issue says.
        case inside(String)
        /// The container with this identifier is up, and the element isn't in it.
        case outside(String)
        /// Under the container with this identifier, and not in it.
        case under(String)
        /// Within a navigation bar's width, under it or above its foot, and not part of the bar.
        case underBar
        /// Less than a point of its frame is on the screen, across or down: none of it, or a sliver.
        case offScreen
        /// The screen's edge cuts its frame, less than half of it is on the screen across or down
        /// where the edge cuts it (`SeenIssue.mostlyOffScreen`),
        /// and that part measures under this contrast: plain ground (`Contrast`).
        case cutToGround(below: Double)
        /// The part of its frame on the screen measures at least this contrast (`Contrast`).
        case measured(atLeast: Double)

        @MainActor func matches(_ seen: SeenIssue, _ element: any XCUIElementSnapshot) -> Bool {
            let description = seen.issue.compactDescription
            let partly = description.localizedCaseInsensitiveContains("partially")
            switch self {
            case .label(let labels): return labels.contains(element.label)
            case .labelPrefix(let prefix): return element.label.hasPrefix(prefix)
            case .identifier(let id): return element.identifier == id
            case .unlabelled(let ids):
                return ids.contains(element.identifier) && element.label.isEmpty && element.children.isEmpty
            case .partlyScaled(let ids): return partly && ids.contains(element.identifier)
            case .capsPartlyScaled:
                return partly && element.label.contains(where: \.isLetter)
                    && (element.label == element.label.uppercased()
                        || KnownIssues.capsIdentifiers.contains(element.identifier))
            case .barButton(let labels): return labels.contains(element.label) && element.frame.maxY <= 150
            case .disabled: return !element.isEnabled
            case .insidePartlyScaled(let id): return partly && seen.layout.element(element, isInside: id)
            case .inside(let id): return seen.layout.element(element, isInside: id)
            case .outside(let id): return seen.layout.element(element, isOutside: id)
            case .under(let id): return seen.layout.element(element, isUnder: id)
            case .underBar: return seen.layout.elementIsUnderABar(element)
            // Only where the screen was read: with no snapshot, nothing is off it.
            case .offScreen: return !seen.layout.screen.isEmpty && seen.visible == nil
            case .cutToGround(let below):
                guard seen.mostlyOffScreen, let reading = seen.contrast() else { return false }
                return reading.ratio < below
            case .measured(let least): return (seen.contrast()?.ratio ?? 0) >= least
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
    /// Of those, the screens where the board is shut, and where it's open.
    static let shutBoard: Set<String> = compassScreens.subtracting(openBoard)
    static let openBoard: Set<String> = ["switches", "passenger"]

    /// The identifiers the app sets on words in caps: `CapsLabel.identifier` on a caps word
    /// drawn from a string, the lip's words and the status line (Theme.swift, CapsLabel).
    static let capsIdentifiers: Set<String> = ["caps", "board.lipWords", "compass.statusLine"]

    /// The containers `ScreenLayout` looks for: the app's elements with these identifiers.
    static let containers: Set<String> = ["harbour.joinCard", "passenger.order", "compass.board", "plate.harbour", "plate.row"]

    /// Claude's defaults, each with its reason. The first that matches lets the issue
    /// through; the entries that measure the element's own pixels are last, as they cost a
    /// query.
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
                   why: "Small caps grow with the text to AX1 and stop there, so a line of secondary caps can't crowd out what it labels (Theme.swift, CapsLabel); the promotion paper's caps, its kind and serial in the paper's fixed face, grow to AX2, where the whole paper stops (PromotionPaper.swift). XCTest gives a caps word drawn from a string in either case, so the app marks those (CapsLabel.identifier): in run 50407458982 the switches' captions and stations came as Needle, Passage, Pub and North and failed."),
        KnownIssue(audit: .dynamicType, elementType: .staticText, match: .label(Set(ranks)), screens: compassScreens,
                   why: "The rank inside the header's logbook button grows no further than AX1 and shrinks to fit; the Large Content Viewer shows it whole. CompassScreen.swift, the header's buttons."),
        KnownIssue(audit: .dynamicType, elementType: .button, match: .barButton(["Done", "Cancel", "Save"]), screens: nil,
                   why: "A sheet's Done, Cancel or Save in its navigation bar: the system's toolbar button, which stops growing as the bar's title does, with the Large Content Viewer. SettingsView.swift, HarbourSheet.swift, HarbourSettings.swift, BringAboardView.swift, KeepsakeSheet.swift."),

        // Dynamic Type: words that grow, then fit their room. Matched by the app's identifiers.
        KnownIssue(audit: .dynamicType, elementType: nil, match: .partlyScaled(["plate.title"]), screens: compassScreens,
                   why: "The plate's title grows with the text within its lines, shrinking to fit only when it must, as the plate's room is fixed: 28.7 pt tall at the default size, 31.7 at AX3 and 39.7 at AX5 in run 50274972688's trees. CompassScreen.swift, titleLayers."),
        KnownIssue(audit: .dynamicType, elementType: nil, match: .insidePartlyScaled("plate.row"), screens: compassScreens,
                   why: "The plate's small row grows with the text within its lines, shrinking to fit only when it must. It's one element to VoiceOver (plateRow()), but XCTest most likely audits its words one by one without its identifier, as it did the logbook's combined stats in run 50274972688, so it's matched as a container. CompassScreen.swift, pubDetails and northDetails."),
        KnownIssue(audit: .dynamicType, elementType: nil, match: .inside("plate.harbour"), screens: compassScreens,
                   why: "The plate's harbour row: its caps grow with the text (10.7 pt tall at the default size, 27.3 at AX5 in run 50274972688's trees) and shrink as one to fit the row, and VoiceOver reads the row's own label. CompassScreen.swift, the harbour row."),
        KnownIssue(audit: .dynamicType, elementType: nil, match: .insidePartlyScaled("harbour.joinCard"), screens: ["harbour-join"],
                   why: "The join card's words grow with the text (the lede 52 pt tall at the default size, 212 at AX3 and 336 at AX5 in run 50274972688's trees); where they don't fit, the facts or the whole card scroll. HarbourJoinCard.swift, ViewThatFits."),
        KnownIssue(audit: .dynamicType, elementType: nil, match: .insidePartlyScaled("passenger.order"), screens: ["passenger"],
                   why: "The passenger order's words grow with the text; where they don't fit, the order scrolls (accessibility-xl/passenger). SwitchBoard.swift, the order card's ViewThatFits."),

        // Contrast on what the system draws, or what is dimmed or covered on purpose (and text
        // sizes behind a modal card, audited on the screen without it).
        KnownIssue(audit: .contrast, elementType: .button, match: .barButton(["Done", "Cancel", "Save"]), screens: nil,
                   why: "The same bar buttons on the system's glass: light words on a dark bar measured about 10.5:1 against the glass (11.7:1 against its darkest pixels) in run 50236439048's element screenshots, so the audit's sample is taken to be the glass's. The system draws them."),
        KnownIssue(audit: .contrast, elementType: nil, match: .disabled, screens: nil,
                   why: "A control shown disabled is dimmed on purpose; contrast rules leave inactive controls out (WCAG 2.2, 1.4.3)."),
        KnownIssue(audit: [.contrast, .dynamicType], elementType: nil, match: .outside("harbour.joinCard"), screens: ["harbour-join"],
                   why: "Under the join card or the shade behind it: the card is modal, so VoiceOver stays in it, and the screen behind is dimmed on purpose. Its text sizes are audited on compass, without the card. HarbourJoinCard.swift, HarbourJoinShade."),
        KnownIssue(audit: [.contrast, .dynamicType], elementType: nil, match: .outside("passenger.order"), screens: ["passenger"],
                   why: "Under the passenger order or the shade behind it: the order is modal, so VoiceOver stays in it, and the screen behind is dimmed on purpose. Its text sizes are audited on switches, without the order. SwitchBoard.swift, PassengerOrderShade."),
        KnownIssue(audit: [.contrast, .dynamicType], elementType: nil, match: .under("compass.board"), screens: ["switches"],
                   why: "Under the open board: what it covers of the plate and the status line is hidden from VoiceOver while it's open. Its text sizes are audited on compass, where the board is shut. The board's own words, those XCTest finds inside a switch included, aren't under it (ScreenLayout.swift). CompassScreen.swift."),
        KnownIssue(audit: .contrast, elementType: nil, match: .underBar, screens: nil,
                   why: "Scrolled under a sheet's navigation bar, which covers it, or past it beyond the sheet's top edge: harbour you opens the sheet scrolled to You, and the crew count above went under the bar in run 50366107284 (1.4:1, the bar's glass) and the crowd's footer past it in run 50407458982 (1.4:1, the room above the sheet), where they measure 5.7:1 on harbour, scrolled to the top. The system draws the bar. Claude's default."),
        // Contrast on words laid out at opacity 0 and hidden from VoiceOver, still elements
        // to XCTest (run 50274972688's trees list them).
        KnownIssue(audit: .contrast, elementType: nil, match: .identifier("board.answer"), screens: shutBoard,
                   why: "The board's answer line, laid out in the shut lip at opacity 0 (it sets the open band's height) and hidden from VoiceOver, which reads the band's own label. SwitchBoard.swift, band."),
        KnownIssue(audit: .contrast, elementType: nil, match: .identifier("board.lipWords"), screens: openBoard,
                   why: "The lip's words, laid out in the open band at opacity 0 and hidden from VoiceOver, which reads the band's own label. SwitchBoard.swift, band."),
        KnownIssue(audit: .contrast, elementType: .staticText, match: .label(Set(ranks + ["LOGBOOK"])), screens: ["riding-light"],
                   why: "In the riding light's stand view the header's buttons are put away: at opacity 0, hidden from VoiceOver and untouchable. CompassScreen.swift, header."),

        // Nodes with nothing to say, hidden from VoiceOver or empty.
        KnownIssue(audit: [.hitRegion, .sufficientElementDescription], elementType: nil, match: .unlabelled(["plate.mark"]), screens: compassScreens,
                   why: "The plate's mark before its small row (the passage's boots or ship, or the pint): hidden from VoiceOver, which reads the passage from the compass, and no control. CompassScreen.swift, PlateGlyph."),
        KnownIssue(audit: .sufficientElementDescription, elementType: nil, match: .unlabelled(["compass.arrivalRoom", "compass.statusLine"]), screens: compassScreens,
                   why: "The arrival room with no arrival in it, and the status line with nothing to say: empty nodes that hold their room, with nothing to describe. CompassScreen.swift, arrivalArea and statusLine."),

        // Contrast judged on the pixels themselves.
        KnownIssue(audit: .contrast, elementType: nil, match: .offScreen, screens: nil,
                   why: "None of it, or less than a point of it across or down, is on the screen, as with content scrolled out of sight, so there's nothing to measure. Content more on the screen than that is measured on its visible part (Contrast.swift)."),
        KnownIssue(audit: .contrast, elementType: nil, match: .cutToGround(below: 1.1), screens: nil,
                   why: "The screen's edge cuts it, less than half of it is on the screen across or down where the edge cuts it, and that part is plain ground, under 1.1:1 (padding, its words out of sight, or words not drawn), so there's nothing of its words to judge; the line gives how much is on the screen. Strips of plain ground cut from run 50274972688's element screenshots read 1.01 to 1.10 (a list row's rounded corner 1.095). Words at opacity 0 read about 1.05 too, so one mostly on the screen still fails. Claude's default. Contrast.swift."),
        KnownIssue(audit: .contrast, elementType: nil, match: .measured(atLeast: 4.5), screens: nil,
                   why: "What's drawn in the part of its frame on the screen measures 4.5:1 or more in its own screenshot (WCAG 2.2's bar for small text, 1.4.3, AA), where the audit, which doesn't say how it samples, judged it short; the measurement is on this line. Claude's default bar: 7:1 (AAA) is the stricter one. Contrast.swift."),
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

    /// Whether any entry answers one of `audits`. None answers clipped text, so the
    /// accessibility sizes' passes, which audit only that, read only the screen's frame first.
    static func answer(_ audits: XCUIAccessibilityAuditType) -> Bool {
        all.contains { !$0.audit.intersection(audits).isEmpty }
    }

    /// The entry that lets the issue through on `screen`, or nil. An issue with no element, or
    /// whose element is gone, matches nothing.
    @MainActor static func match(_ seen: SeenIssue, on screen: String) -> KnownIssue? {
        guard let element = seen.element else { return nil }
        let type = seen.issue.auditType
        return all.first { known in
            known.audit.contains(type)
                && (known.screens?.contains(screen) ?? true)
                && (known.elementType == nil || known.elementType == element.elementType)
                && known.match.matches(seen, element)
        }
    }
}
