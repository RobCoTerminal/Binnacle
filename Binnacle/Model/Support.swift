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
        ])
    }

    static var hapticsEnabled: Bool { UserDefaults.standard.bool(forKey: DefaultsKey.haptics) }

    static var placesSource: PlacesSource {
        PlacesSource(rawValue: UserDefaults.standard.string(forKey: DefaultsKey.placesSource) ?? "") ?? .appleMaps
    }
}

/// `-demo` runs on fixed data; `-screen logbook|settings|award|arrival|onboarding` opens a screen;
/// `-sky day|dusk` lights the compass by a fixed sky (the demo's own is a full moon);
/// `-tour` (with `-demo`) knocks the glass and changes pub on a timetable, for the CI video.
/// Used for previews, CI screenshots and App Review.
enum LaunchOptions {
    static let arguments = ProcessInfo.processInfo.arguments
    static let isDemo = arguments.contains("-demo")
    static let tour = arguments.contains("-tour")

    static var screen: String? { value(after: "-screen") }
    static var sky: String? { value(after: "-sky") }

    private static func value(after flag: String) -> String? {
        guard let i = arguments.firstIndex(of: flag), i + 1 < arguments.count else { return nil }
        return arguments[i + 1]
    }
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
}
