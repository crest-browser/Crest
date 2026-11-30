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
    // MARK: - Types

    /// Whether another setting leaves the row drawn.
    typealias Presence = @MainActor @Sendable () -> Bool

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

    /// What another setting decides about the row being drawn, or nil for a
    /// row that always is.
    private let presence: Presence?

    var id: String { name }

    // MARK: - Initializers

    /// Instances are made only in the `BrowserSettingsRow+<Page>.swift`
    /// files, one static instance per row.
    init(
        name: String, title: LocalizedStringResource, choices: [LocalizedStringResource] = [],
        in disclosure: BrowserSettingsDisclosure? = nil, isShown presence: Presence? = nil
    ) {
        self.name = name
        self.title = title
        self.choices = choices
        self.disclosure = disclosure
        self.presence = presence
    }

    // MARK: - Actions - Drawing

    /// Whether the row is drawn now. A search finds only a drawn row, so it
    /// never opens a page at one another setting has hidden.
    @MainActor
    var isShown: Bool {
        presence?() ?? true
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

    /// Whether the row is drawn and its title or a choice contains `query`.
    @MainActor
    func matchesSearchQuery(_ query: String, locale: Locale) -> Bool {
        guard isShown else { return false }
        return searchIndex(locale: locale).range(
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
