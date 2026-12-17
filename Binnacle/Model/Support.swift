import Foundation
import OSLog
import Security
import UIKit
import BinnacleCore

enum DefaultsKey {
    static let distanceStyle = "distanceStyle"
    static let haptics = "haptics"
    static let hasOnboarded = "hasOnboarded"
    static let placesSource = "placesSource"
    /// The board's switches. The needle is kept as it was left; the passage
    /// reads as on foot again from the next night (`PassagePolicy`).
    static let needle = "needle"
    static let passage = "passage"
    static let passageChosenAt = "passageChosenAt"
    /// The `Terms.version` the passenger order was accepted under (0: never), and when.
    static let passengerTerms = "passengerTerms"
    static let passengerTermsAcceptedAt = "passengerTermsAcceptedAt"
    /// The keepsake sheet's last format, Story or Post.
    static let keepsakeFormat = "keepsakeFormat"

    // The harbour (`HarbourVault`). Read only once someone has joined, apart
    // from `harbourJoined` and `harbourLeavePending`, one read each at launch.
    /// The `HarbourRules.consentVersion` joined under; 0 (registered) until someone joins.
    static let harbourJoined = "harbour.joined"
    static let harbourJoinedAt = "harbour.joinedAt"
    /// A leave that couldn't reach the server is waiting in the Keychain.
    static let harbourLeavePending = "harbour.leavePending"
    /// Your state (`HarbourSelf`, with Seen by), saved settled: nothing in it outlasts 06:00.
    static let harbourSelf = "harbour.self"
    static let harbourCallsign = "harbour.callsign"
    /// Your name for new crew, offered once at each bring-aboard.
    static let harbourOfferedName = "harbour.offeredName"
    /// `WriteBudget`, for the token in hand.
    static let harbourBudget = "harbour.budget"
    /// Until when the server may still hold a state from this phone: a go-dark
    /// owed while offline is sent on the next activation, until then.
    static let harbourServerHolds = "harbour.serverHolds"
    static let harbourClosedUntil = "harbour.closedUntil"
    /// The server's clock less the phone's, from a refused signed time.
    static let harbourServerOffset = "harbour.serverOffset"
}

enum PlacesSource: String, CaseIterable, Identifiable {
    case appleMaps
    case googlePlaces

    var id: String { rawValue }
    var label: String { self == .appleMaps ? "Apple Maps" : "Google Places" }
}

enum Preferences {
    static func register() {
        UserDefaults.standard.register(defaults: [
            DefaultsKey.distanceStyle: DistanceStyle.nautical.rawValue,
            DefaultsKey.haptics: true,
            DefaultsKey.placesSource: PlacesSource.appleMaps.rawValue,
            DefaultsKey.needle: NeedleMode.pub.rawValue,
            DefaultsKey.passage: PassageMode.foot.rawValue,
            DefaultsKey.passengerTerms: 0,
            DefaultsKey.harbourJoined: 0,
            DefaultsKey.harbourLeavePending: false,
        ])
    }

    static var hapticsEnabled: Bool { UserDefaults.standard.bool(forKey: DefaultsKey.haptics) }

    /// The units chosen in Settings, for words the model says (a survey's radius).
    static var distanceStyle: DistanceStyle {
        DistanceStyle(rawValue: UserDefaults.standard.string(forKey: DefaultsKey.distanceStyle) ?? "") ?? .nautical
    }

    static var placesSource: PlacesSource {
        PlacesSource(rawValue: UserDefaults.standard.string(forKey: DefaultsKey.placesSource) ?? "") ?? .appleMaps
    }

    static var needle: NeedleMode {
        get { NeedleMode(rawValue: UserDefaults.standard.string(forKey: DefaultsKey.needle) ?? "") ?? .pub }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: DefaultsKey.needle) }
    }

    /// The passage as it was last chosen. Read it through `PassagePolicy.passage`,
    /// which puts it back on foot from the next night.
    static var storedPassage: PassageMode {
        PassageMode(rawValue: UserDefaults.standard.string(forKey: DefaultsKey.passage) ?? "") ?? .foot
    }

    static var passageChosenAt: Date? {
        UserDefaults.standard.object(forKey: DefaultsKey.passageChosenAt) as? Date
    }

    static func setPassage(_ passage: PassageMode, at date: Date) {
        UserDefaults.standard.set(passage.rawValue, forKey: DefaultsKey.passage)
        UserDefaults.standard.set(date, forKey: DefaultsKey.passageChosenAt)
    }

    /// The terms version the passenger order was last accepted under; 0 if never.
    static var passengerTermsVersion: Int { UserDefaults.standard.integer(forKey: DefaultsKey.passengerTerms) }

    static var passengerTermsAcceptedAt: Date? {
        UserDefaults.standard.object(forKey: DefaultsKey.passengerTermsAcceptedAt) as? Date
    }

    static func acceptPassengerTerms(at date: Date) {
        UserDefaults.standard.set(Terms.version, forKey: DefaultsKey.passengerTerms)
        UserDefaults.standard.set(date, forKey: DefaultsKey.passengerTermsAcceptedAt)
    }
}

/// `-demo` runs on fixed data; `-screen logbook|settings|award|promotion|keepsake|specimens|arrival|onboarding|switches|passenger|terms`
/// opens a screen; `-sky day|dusk` lights the compass by a fixed sky (the demo's own is a full moon);
/// `-needle pub|north` and `-passage foot|road` set the board's switches for the launch (with
/// `-demo` only, never saved; `road` counts as accepted); `-routes off` gives the demo straight-line
/// estimates instead of its stand-in routes; `-survey sounding|again` (with `-demo`) holds the demo's
/// survey at 3 of 7, before the first bearing or with a pub on the plate; `-format story|post` (with
/// `-screen keepsake`) opens the keepsake sheet on that format; `-export-cards` (with `-demo`) writes
/// the demo's share cards as PNGs to `Library/Caches/Cards/`; `-tour` (with `-demo`) knocks the
/// glass, changes pub, opens the board and throws the needle on a timetable, for the CI video;
/// `-type now|a|b|c|suffix` (with `-demo`) sets the app's words in the system's type it had before
/// Suffix Serif (`now`), one of the type study's pairings, or Suffix Serif, the default (`TypePairing`);
/// `-harbour demo|riding` (with `-demo`) runs the demo harbour (`HarbourDemo`): joined and dark, or at
/// anchor at The Ship's Lantern with the riding light up; never saved, and it sends nothing;
/// `-accuracy reduced` (with `-demo`) shows the compass as with Precise Location off;
/// `-screen icon` (with `-demo`, and `-icon whole|card|close`) shows the compass alone for the icon;
/// `-screen widgets` (with `-demo`, and `-widgets home|lock|tinted`) shows the Almanac widget's faces.
/// Used for previews, CI screenshots and App Review.
enum LaunchOptions {
    static let arguments = ProcessInfo.processInfo.arguments
    static let isDemo = arguments.contains("-demo")
    static let tour = arguments.contains("-tour")

    static var screen: String? { value(after: "-screen") }
    static var sky: String? { value(after: "-sky") }
    static var needle: NeedleMode? { value(after: "-needle").flatMap(NeedleMode.init(rawValue:)) }
    static var passage: PassageMode? { value(after: "-passage").flatMap(PassageMode.init(rawValue:)) }
    static var routesOff: Bool { value(after: "-routes") == "off" }
    static var survey: String? { value(after: "-survey") }
    /// With `-screen icon`: how much of the compass the icon's square holds (`IconStudio`).
    static var icon: String? { value(after: "-icon") }
    /// With `-screen widgets`: which page of the Almanac's faces (`WidgetGallery`).
    static var widgets: String? { value(after: "-widgets") }
    static var format: KeepsakeFormat? { value(after: "-format").flatMap(KeepsakeFormat.init(rawValue:)) }
    static let exportCards = arguments.contains("-export-cards")
    /// With `-demo` only, never saved.
    static var typePairing: TypePairing? { isDemo ? value(after: "-type").flatMap(TypePairing.init(rawValue:)) : nil }
    /// With `-demo` only: the status line as with Precise Location off.
    static var reducedAccuracy: Bool { isDemo && value(after: "-accuracy") == "reduced" }
    /// With `-demo` only, never saved.
    static let harbour: HarbourLaunch? = isDemo ? value(after: "-harbour").flatMap(HarbourLaunch.init(rawValue:)) : nil

    private static func value(after flag: String) -> String? {
        guard let i = arguments.firstIndex(of: flag), i + 1 < arguments.count else { return nil }
        return arguments[i + 1]
    }

    /// With `-demo`: logs which accessibility settings this launch sees, so a CI run can tell
    /// whether the simulator took the ones it set (`.github/workflows/build.yml`,
    /// "Accessibility settings screenshots"). Changes nothing on screen.
    @MainActor static func logAccessibility() {
        let seen = "bold text \(UIAccessibility.isBoldTextEnabled), increase contrast \(UIAccessibility.isDarkerSystemColorsEnabled), "
            + "reduce motion \(UIAccessibility.isReduceMotionEnabled), reduce transparency \(UIAccessibility.isReduceTransparencyEnabled)"
        Logger(subsystem: Bundle.main.bundleIdentifier ?? "Binnacle", category: "demo").notice("accessibility: \(seen, privacy: .public)")
    }
}

/// `-harbour`'s values.
enum HarbourLaunch: String {
    /// Joined and dark: counts on the demo pubs, four crew, callsigns new each night.
    case demo
    /// As `demo`, at anchor at The Ship's Lantern, seen by crew and harbour,
    /// with the riding light up and tonight's callsign "Grey Fulmar".
    case riding
}

/// The log lives in Application Support as a small JSON file.
struct LogbookStore {
    let file: LogbookFile

    static var standard: LogbookStore {
        let base = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        let url = base.appendingPathComponent("Logbook", isDirectory: true).appendingPathComponent("logbook.json")
        return LogbookStore(file: LogbookFile(url: url))
    }

    func load() -> Logbook {
        do {
            if let logbook = try file.load() { return logbook }
        } catch {
            // Keep a damaged log aside rather than writing over it.
            let aside = file.url.deletingPathExtension().appendingPathExtension("damaged-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: file.url, to: aside)
        }
        let fresh = Logbook()
        save(fresh)
        return fresh
    }

    /// Writes the whole log. Returns false if the write failed; the caller keeps the log in memory and tries again later.
    @discardableResult
    func save(_ logbook: Logbook) -> Bool {
        do {
            try file.save(logbook)
            return true
        } catch {
            Self.log.error("Couldn't save the log: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    private static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Binnacle", category: "logbook")
}

enum Keychain {
    static let placesKey = "google-places-api-key"

    private static var service: String { Bundle.main.bundleIdentifier ?? "Binnacle" }

    static func string(for account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func set(_ value: String?, for account: String) {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(base as CFDictionary)
        guard let value, !value.isEmpty else { return }
        var item = base
        item[kSecValueData as String] = Data(value.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(item as CFDictionary, nil)
    }

    // The harbour's items: this device only, so a backup never restores
    // them to another phone, and readable after the first unlock.

    static func data(for account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    /// Stores `data` on this device only, or deletes the item for nil.
    static func setData(_ data: Data?, for account: String) {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(base as CFDictionary)
        guard let data else { return }
        var item = base
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
    }
}

@MainActor
final class Haptics {
    private let detent: UIImpactFeedbackGenerator
    private let settle: UIImpactFeedbackGenerator
    private let selector: UISelectionFeedbackGenerator
    private let notifier: UINotificationFeedbackGenerator

    init() {
        detent = UIImpactFeedbackGenerator(style: .rigid)
        settle = UIImpactFeedbackGenerator(style: .soft)
        selector = UISelectionFeedbackGenerator()
        notifier = UINotificationFeedbackGenerator()
    }

    /// A cardinal point passes the lubber line.
    func detentTick() {
        guard Preferences.hapticsEnabled else { return }
        detent.impactOccurred(intensity: 0.4)
    }

    /// The pointer comes under the lubber line.
    func onCourse() {
        guard Preferences.hapticsEnabled else { return }
        settle.impactOccurred(intensity: 1)
    }

    /// A tap on the glass: soft, like a knuckle on a barometer.
    func knock() {
        guard Preferences.hapticsEnabled else { return }
        settle.impactOccurred(intensity: 0.55)
    }

    func selection() {
        guard Preferences.hapticsEnabled else { return }
        selector.selectionChanged()
    }

    func success() {
        guard Preferences.hapticsEnabled else { return }
        notifier.notificationOccurred(.success)
    }

    func seal() {
        guard Preferences.hapticsEnabled else { return }
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
    }

    /// A finger is on a switch: wake the generator, so the snap lands with the shoe.
    func prepareSnap() {
        guard Preferences.hapticsEnabled else { return }
        detent.prepare()
    }

    /// A switch's over-centre spring gives way.
    func snap() {
        guard Preferences.hapticsEnabled else { return }
        detent.impactOccurred(intensity: 0.8)
    }

    /// The board reaches its stop, as hard as `BoardThrow.landing(speed:)` says.
    func boardLanding(_ intensity: Double) {
        guard Preferences.hapticsEnabled else { return }
        settle.impactOccurred(intensity: CGFloat(intensity))
    }
}

/// Spoken notes for VoiceOver. UIKit's announcement, which is unchanged
/// since iOS 12 and needs no availability check, as is its queueing
/// attribute (iOS 11).
@MainActor
enum Announcer {
    static func say(_ text: String) {
        UIAccessibility.post(notification: .announcement, argument: text)
    }

    /// For a note that follows a move of VoiceOver's focus (a card closing
    /// hands it back to a switch). Posted a moment later, once the newly
    /// focused element has started to be read, and queued behind that rather
    /// than cutting it off or being cut off by it.
    static func sayAfterFocusMoves(_ text: String) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            let queued = NSAttributedString(string: text, attributes: [.accessibilitySpeechQueueAnnouncement: true])
            UIAccessibility.post(notification: .announcement, argument: queued)
        }
    }
}
