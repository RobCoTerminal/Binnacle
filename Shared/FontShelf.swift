import CoreText
import Foundation
import OSLog

/// The licensed fonts a build carries: whatever OpenType files CI decrypted
/// into `Binnacle/Fonts/` (`fonts/README.md`). The synchronized folder copies
/// them into the app's bundle; a build without them (a fork, a local build)
/// has none, and nothing here fails. Shared by the app and its widgets: the
/// widget extension reads them from the app's bundle, which Apple lets an
/// extension do ("Managing the fonts for your app": a widget extension "has
/// read-access to the resources in that containing bundle"), so they're
/// bundled once.
enum FontShelf {
    static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Binnacle", category: "type")

    /// The app's bundle, from the app or from the extension inside it at
    /// `Binnacle.app/PlugIns/BinnacleWidgets.appex`.
    static var appBundleURL: URL {
        let own = Bundle.main.bundleURL
        return own.pathExtension == "appex" ? own.deletingLastPathComponent().deletingLastPathComponent() : own
    }

    /// Registers every `.otf` in the app's bundle for this process only, until
    /// it quits, so `UIFont(name:size:)` and `Font.custom` find them by
    /// PostScript name. Nothing is installed on the phone. Logs what it
    /// registers.
    static func registerBundled() {
        guard let bundle = Bundle(url: appBundleURL) else {
            log.warning("No app bundle at \(appBundleURL.path, privacy: .public)")
            return
        }
        let found: [URL] = (bundle.urls(forResourcesWithExtension: "otf", subdirectory: nil) ?? [])
            + (bundle.urls(forResourcesWithExtension: "otf", subdirectory: "Fonts") ?? [])
        var registered = 0
        for url in found {
            if CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil) {
                registered += 1
            } else {
                log.warning("Couldn't register \(url.lastPathComponent, privacy: .public)")
            }
        }
        log.info("Registered \(registered) of \(found.count) bundled fonts")
    }
}

