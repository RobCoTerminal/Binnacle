import XCTest

/// A screen the UI tests open in demo mode: its launch arguments after `-demo` (as
/// `scripts/screenshots.sh` gives them), what proves it opened, and how long to wait.
///
/// The app has no accessibility identifiers but the dial's (`compass.dial`), so each proof
/// is something VoiceOver reads on that screen and nowhere else, taken from the code. A
/// screen has a few, and any one is enough, so one guess about an element's type can't
/// fail it. The waits are Claude's defaults, which the owner can change.
struct Screen: Sendable {
    /// The attachments' name: `<name>.<size>`.
    let name: String
    /// After `-demo`.
    let arguments: [String]
    /// Any one of them proves the screen open.
    let proofs: [Proof]
    /// How long to look for a proof after the launch. A found proof ends the wait at once,
    /// so a long one costs time only when the screen never opens.
    var timeout: TimeInterval = 20
    /// After the proof, for a sheet, a spring or a reveal to finish before the screenshot.
    var settle: TimeInterval = 1.5
}

/// Something only the screen asked for shows, found by what VoiceOver reads.
enum Proof: Sendable, CustomStringConvertible {
    case button(String)
    case toggle(String)
    case text(String)
    /// UIKit names a navigation bar by its title.
    case navigationBar(String)
    /// Any element whose label is exactly this.
    case label(String)
    case labelPrefix(String)
    case labelContains(String)
    /// For caps labels. `textCase(.uppercase)` does reach the label XCTest reads (run
    /// 50236439048's audit inventories: "SEALED ORDERS OPENED" from "Sealed orders opened"),
    /// but either case matches.
    case labelIgnoringCase(String)

    @MainActor func element(in app: XCUIApplication) -> XCUIElement {
        switch self {
        case .button(let label): Self.first(app.buttons, "label == %@", label)
        case .toggle(let label): Self.first(app.switches, "label == %@", label)
        case .text(let label): Self.first(app.staticTexts, "label == %@", label)
        case .navigationBar(let title): app.navigationBars.matching(identifier: title).firstMatch
        case .label(let label): Self.first(app.descendants(matching: .any), "label == %@", label)
        case .labelPrefix(let prefix): Self.first(app.descendants(matching: .any), "label BEGINSWITH %@", prefix)
        case .labelContains(let part): Self.first(app.descendants(matching: .any), "label CONTAINS %@", part)
        case .labelIgnoringCase(let label): Self.first(app.descendants(matching: .any), "label ==[c] %@", label)
        }
    }

    @MainActor private static func first(_ query: XCUIElementQuery, _ format: String, _ value: String) -> XCUIElement {
        query.matching(NSPredicate(format: format, value)).firstMatch
    }

    var description: String {
        switch self {
        case .button(let s): "button \"\(s)\""
        case .toggle(let s): "switch \"\(s)\""
        case .text(let s): "text \"\(s)\""
        case .navigationBar(let s): "navigation bar \"\(s)\""
        case .label(let s): "label \"\(s)\""
        case .labelPrefix(let s): "label starting \"\(s)\""
        case .labelContains(let s): "label containing \"\(s)\""
        case .labelIgnoringCase(let s): "label \"\(s)\", any case"
        }
    }
}

// MARK: - The screens

/// Every screen the app opens in demo mode, with the arguments CI's screenshots use. Left
/// out, Claude's defaults: `art-probe` and `icon` (CI's probes), `cards` (it writes files,
/// it isn't a screen) and `widgets` (the gallery is hidden from VoiceOver, so there is
/// nothing to prove or audit; screenshots.sh still shoots it).
extension Screen {
    static let compass = Screen(name: "compass", arguments: [],
                                proofs: [.button("Settings"), .labelPrefix("Logbook. Rank: ")],
                                settle: 3)
    /// The plate's engraving and the wool by daylight, for the contrast audit.
    static let compassByDay = Screen(name: "compass-by-day", arguments: ["-sky", "day"],
                                     proofs: [.button("Settings")], settle: 3)
    /// The demo's fix 18 m from the first pub; it needs a fix and a pick, so a longer wait.
    static let arrival = Screen(name: "arrival", arguments: ["-screen", "arrival"],
                                proofs: [.button("Log arrival"), .labelContains("is in tonight's log")],
                                timeout: 30, settle: 2)
    static let switches = Screen(name: "switches", arguments: ["-screen", "switches"],
                                 proofs: [.label("Close switches")], settle: 2)
    static let passenger = Screen(name: "passenger", arguments: ["-screen", "passenger"],
                                  proofs: [.button("I'm the passenger"), .button("Stay on foot")], settle: 3)
    static let logbook = Screen(name: "logbook", arguments: ["-screen", "logbook"],
                                proofs: [.button("Share service record"), .navigationBar("Logbook")])
    /// The reveal takes about 1.35 s and a 0.8 s spring after it (AwardView).
    static let award = Screen(name: "award", arguments: ["-screen", "award"],
                              proofs: [.labelPrefix("Pin awarded."), .labelPrefix("Sealed orders opened."),
                                       .button("Next pin"), .button("Stow in the logbook")],
                              settle: 3)
    /// The visible "Promoted" is hidden from VoiceOver; the paper's label starts with it.
    static let promotion = Screen(name: "promotion", arguments: ["-screen", "promotion"],
                                  proofs: [.labelPrefix("Promoted.")], settle: 2)
    /// The last pin's sheet: Name the pub shows for pins only.
    static let keepsake = Screen(name: "keepsake", arguments: ["-screen", "keepsake"],
                                 proofs: [.toggle("Name the pub")], settle: 2.5)
    static let rendezvous = Screen(name: "rendezvous", arguments: ["-screen", "rendezvous"],
                                   proofs: [.text("Names the pub and its street. Nothing about you."), .navigationBar("Rendezvous")],
                                   settle: 2.5)
    /// The demo's tray of every pin, for CI only, its captions a fixed 11 pt.
    static let specimens = Screen(name: "specimens", arguments: ["-screen", "specimens"],
                                  proofs: [.labelIgnoringCase("Pins, struck")], settle: 2)
    static let settings = Screen(name: "settings", arguments: ["-screen", "settings"],
                                 proofs: [.toggle("Haptics"), .navigationBar("Settings")])
    static let terms = Screen(name: "terms", arguments: ["-screen", "terms"],
                              proofs: [.navigationBar("Terms and disclaimers"), .labelPrefix("Terms version ")])
    static let onboarding = Screen(name: "onboarding", arguments: ["-screen", "onboarding"],
                                   proofs: [.button("Come aboard")], settle: 2)
    /// The lantern's label in the demo starts "Demo. Harbour. ".
    static let harbourCompass = Screen(name: "harbour-compass", arguments: ["-harbour", "demo"],
                                       proofs: [.labelPrefix("Demo. Harbour. ")], settle: 3)
    static let harbourArrival = Screen(name: "harbour-arrival", arguments: ["-screen", "arrival", "-harbour", "demo"],
                                       proofs: [.button("Drop anchor"), .button("Weigh anchor")],
                                       timeout: 30, settle: 2)
    static let harbour = Screen(name: "harbour", arguments: ["-screen", "harbour", "-harbour", "demo"],
                                proofs: [.navigationBar("Harbour"), .text("Harbour")])
    /// The sheet scrolls to You 350 ms after it opens.
    static let harbourYou = Screen(name: "harbour-you", arguments: ["-screen", "harbour-you", "-harbour", "riding"],
                                   proofs: [.label("You")], settle: 2)
    /// The demo goes straight to comparing the three words.
    static let bringAboard = Screen(name: "bring-aboard", arguments: ["-screen", "bring-aboard", "-harbour", "demo"],
                                    proofs: [.text("Check that both phones show the same three words."), .navigationBar("Bring aboard")],
                                    settle: 2)
    /// The stand view shows once the demo phone has lain still for 3 s.
    static let ridingLight = Screen(name: "riding-light", arguments: ["-screen", "riding-light", "-harbour", "riding"],
                                    proofs: [.labelContains("lowers itself at")], settle: 1)
    /// As before joining: no `-harbour`.
    static let harbourJoin = Screen(name: "harbour-join", arguments: ["-screen", "harbour-join"],
                                    proofs: [.button("Join the harbour"), .button("Not now")], settle: 2)
    static let harbourSettings = Screen(name: "harbour-settings", arguments: ["-screen", "settings", "-harbour", "demo"],
                                        proofs: [.button("New callsign"), .labelPrefix("Your name for new crew")])
}
