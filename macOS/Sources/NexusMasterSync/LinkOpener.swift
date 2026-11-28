import Foundation

/// Decides whether a link sent by the phone (`openUrl`) is safe to open in the Mac's browser.
enum LinkOpener {
    static let maxBytes = 2048

    /// The link as a web address, or nil when it is not a plain http/https link with a host.
    static func validURL(_ text: String?) -> URL? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty,
              text.utf8.count <= maxBytes,
              let components = URLComponents(string: text),
              let scheme = components.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = components.host, !host.isEmpty
        else { return nil }
        return components.url
    }
}
