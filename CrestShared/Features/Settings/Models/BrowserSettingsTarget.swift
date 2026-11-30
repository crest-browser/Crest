import Foundation

/// Where a search result or a route opens a settings page: a section, and
/// the folded part of the page it's in when the result was a row there.
struct BrowserSettingsTarget: Hashable, Identifiable, Sendable {
    // MARK: - Variables

    let section: BrowserSettingsSection
    /// The folded part of the page to open first, or nil for the section on
    /// the page itself.
    var disclosure: BrowserSettingsDisclosure?

    /// The `id` the section's slot anchors it by where it's drawn: a section
    /// drawn both on the page and inside a folded part anchors each copy
    /// apart.
    var anchor: String {
        Self.anchor(of: section, in: disclosure)
    }

    var id: String { anchor }

    // MARK: - Initializers

    init(_ section: BrowserSettingsSection, in disclosure: BrowserSettingsDisclosure? = nil) {
        self.section = section
        self.disclosure = disclosure
    }

    // MARK: - Actions - Anchors

    /// The anchor of `section` drawn in `disclosure`, or on the page.
    static func anchor(of section: BrowserSettingsSection, in disclosure: BrowserSettingsDisclosure?) -> String {
        disclosure.map { "\(section.name)@\($0.name)" } ?? section.name
    }
}
