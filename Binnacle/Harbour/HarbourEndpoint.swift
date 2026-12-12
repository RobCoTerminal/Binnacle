import Foundation
import BinnacleCore

/// Where the harbour's server is: the one place its address lives.
///
/// The owner hasn't bought the domain yet, so this is a placeholder host.
/// While it is, the app sends nothing at all, and says plainly that the
/// harbour isn't open yet (`HarbourText.notOpenYet`). When the domain exists
/// and the server is deployed (`server/README.md`), `base` is the one line
/// that changes; universal links for `/aboard` come with it (H5).
enum HarbourEndpoint {
    /// The placeholder, kept beside `base` so the check below can't drift from it.
    static let placeholderHost = "harbour.example.com"

    /// `https://harbour.<domain>`: the API is under `/v1/`.
    static let base = URL(string: "https://harbour.example.com")!

    /// Whether there's a harbour to ask: false while `base` is the placeholder.
    static var isOpen: Bool { base.host != placeholderHost }

    /// A path under the base, such as `HarbourAPI.Path.look`.
    static func url(_ path: String) -> URL {
        URL(string: path, relativeTo: base)?.absoluteURL ?? base
    }

    /// What a bring-aboard code or link carries: the `/aboard` page, with the
    /// invite after `#`, which never reaches a server. A friend without
    /// Binnacle who points the Camera at the code lands on the page and its
    /// App Store link; Binnacle's scanner reads the fragment.
    static func aboardLink(_ invite: HarbourInvite) -> URL {
        var parts = URLComponents(url: url(HarbourAPI.Path.aboard), resolvingAgainstBaseURL: false)
        parts?.fragment = invite.fragment
        return parts?.url ?? url(HarbourAPI.Path.aboard)
    }

    /// Reads a scanned code: this harbour's `/aboard` link, or the bare
    /// `v1.<key>.<slot>` form. A link to any other host or path is refused,
    /// so a code can't send the phone's answer anywhere but here.
    static func invite(scanned text: String) -> HarbourInvite? {
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("v1.") { return HarbourInvite(fragment: s) }
        guard let link = URLComponents(string: s), link.scheme == "https",
              link.host?.lowercased() == base.host?.lowercased(), link.path == HarbourAPI.Path.aboard,
              let fragment = link.fragment else { return nil }
        return HarbourInvite(fragment: fragment)
    }
}
