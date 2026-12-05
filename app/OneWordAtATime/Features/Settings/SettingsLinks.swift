// SettingsLinks.swift — the two owner-controlled addresses used by Settings → About.
// Change them here and nowhere else.

import Foundation

enum SettingsLinks {
    static let privacyPolicyURL = URL(string: "https://mortukans.github.io/one-word-at-a-time/privacy.html")!
    static let feedbackEmail = "mortukans@gmail.com"

    /// "One Word at a Time feedback (1.0.0 (12))".
    static func feedbackSubject(version: String) -> String {
        return "One Word at a Time feedback (\(version))"
    }

    /// `mailto:<feedbackEmail>?subject=…` with the subject percent-encoded. Nil only if the
    /// address above is not a valid URL path.
    static func feedbackURL(version: String) -> URL? {
        var components: URLComponents = URLComponents()
        components.scheme = "mailto"
        components.path = feedbackEmail
        components.queryItems = [
            URLQueryItem(name: "subject", value: feedbackSubject(version: version))
        ]
        return components.url
    }
}
