import Foundation

/// The app's own links, `binnacle://…` (`CFBundleURLTypes` in
/// `Support/Info.plist`). The widgets open the compass with one; the app
/// closes whatever sheet is up when it arrives.
enum BinnacleLink {
    static let scheme = "binnacle"
    static let compass = URL(string: "binnacle://compass")!

    /// Whether a link that opened the app is one of ours, for the compass.
    static func opensCompass(_ url: URL) -> Bool {
        url.scheme == scheme && (url.host() ?? "compass") == "compass"
    }
}
