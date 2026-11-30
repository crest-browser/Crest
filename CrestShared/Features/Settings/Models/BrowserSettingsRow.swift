import Foundation

/// One row of a settings section: the title it draws, which finds it from
/// the Settings search field, and the folded part of the page it lives in.
///
/// A section lists its rows, and a page draws a listed row only through
/// `settingsRow(_:)`, which asserts in Debug that the section around it
/// lists it. So a row on screen is always in its page's search index, under
/// the title it shows. The instances live in one
/// `BrowserSettingsRow+<Page>.swift` file per page.
struct BrowserSettingsRow: Hashable, Identifiable, Sendable {
    // MARK: - Variables

    let name: String

    /// The title the row draws, which a search finds it by.
    let title: LocalizedStringResource

    /// The titles of the choices the row offers, such as a picker's, which
    /// find it too.
    let choices: [LocalizedStringResource]

    /// The folded part of the page the row lives in, or nil for a row on the
    /// page itself.
    let disclosure: BrowserSettingsDisclosure?

    var id: String { name }

    // MARK: - Initializers

    /// Instances are made only in the `BrowserSettingsRow+<Page>.swift`
    /// files, one static instance per row.
    init(
        name: String, title: LocalizedStringResource, choices: [LocalizedStringResource] = [],
        in disclosure: BrowserSettingsDisclosure? = nil
    ) {
        self.name = name
        self.title = title
        self.choices = choices
        self.disclosure = disclosure
    }

    // MARK: - Actions - Search

    /// The row's title and choices in `locale`, for filtering only.
    func searchIndex(locale: Locale) -> String {
        ([title] + choices)
            .map { resource in
                var localizedResource = resource
                localizedResource.locale = locale
                return String(localized: localizedResource)
            }
            .joined(separator: " ")
    }

    func matchesSearchQuery(_ query: String, locale: Locale) -> Bool {
        searchIndex(locale: locale).range(
            of: query, options: [.caseInsensitive, .diacriticInsensitive], locale: locale
        ) != nil
    }

    // MARK: - Actions - Identity

    static func == (lhs: BrowserSettingsRow, rhs: BrowserSettingsRow) -> Bool {
        lhs.name == rhs.name
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(name)
    }
}
