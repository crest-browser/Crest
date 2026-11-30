import SwiftUI

/// One section of a settings page: the words and rows that find it from the
/// Settings search field.
///
/// A page draws a section only through a ``BrowserSettingsSectionSlot`` naming
/// one of these, and lists the same sections on its destination, so a section
/// that is on screen is always in the page's search index. A section that
/// lists its ``BrowserSettingsRow``s is found by each row's title too. The
/// instances live in one `BrowserSettingsSection+<Page>.swift` file per page.
///
/// `name` is the section's identity, which the slot's scroll anchor
/// derives from.
struct BrowserSettingsSection: Hashable, Identifiable, Sendable {
    // MARK: - Types

    /// Whether the page draws the section in a given state, for a section
    /// that shows only some of the time, such as while an agent is connected.
    typealias Presence = @MainActor @Sendable (CoreState) -> Bool

    /// Whether a Space's page draws the section for `space`, for a section
    /// that shows only for some Spaces, such as those in a group.
    typealias SpacePresence = @MainActor @Sendable (BrowserStore, SpaceModel) -> Bool

    // MARK: - Variables

    let name: String

    /// The section's heading, or what it is about where it shows none.
    let title: LocalizedStringResource

    /// Localized vocabulary that finds the section beyond its title and its
    /// rows' titles: the words a person might use for its settings.
    let searchTerms: LocalizedStringResource

    /// The rows the section draws through `settingsRow(_:)`, each found by
    /// its title. Sections that don't list rows are found by their terms.
    let rows: [BrowserSettingsRow]

    /// The engine capability the section's subject depends on.
    let requiredCapability: EngineCapability?

    /// Whether the page draws the section in a state, where it doesn't always.
    private let isShown: Presence?

    /// Whether a Space's page draws the section for a given Space.
    private let isShownForSpace: SpacePresence?

    var id: String { name }

    // MARK: - Initializers

    /// Instances are made only in the `BrowserSettingsSection+<Page>.swift`
    /// files, one static instance per section.
    init(
        name: String, title: LocalizedStringResource, searchTerms: LocalizedStringResource,
        rows: [BrowserSettingsRow] = [], requiredCapability: EngineCapability? = nil,
        isShown: Presence? = nil, isShownForSpace: SpacePresence? = nil
    ) {
        self.name = name
        self.title = title
        self.searchTerms = searchTerms
        self.rows = rows
        self.requiredCapability = requiredCapability
        self.isShown = isShown
        self.isShownForSpace = isShownForSpace
    }

    // MARK: - Actions - Availability

    /// Whether the device offers the section's subject and the page draws it
    /// in `state`. A page lists only the sections its platform draws, so the
    /// platform is already settled.
    @MainActor
    func isProvided(in state: CoreState) -> Bool {
        (requiredCapability.map(state.offers) ?? true) && (isShown?(state) ?? true)
    }

    /// Whether `space`'s page draws the section, where the device offers it.
    /// A search lists a Space's sections under that Space only when this holds.
    @MainActor
    func isShown(for space: SpaceModel, in browser: BrowserStore) -> Bool {
        isShownForSpace?(browser, space) ?? true
    }

    // MARK: - Actions - Search

    /// Every word that finds the section in `locale`, its folded rows' too,
    /// for an index that opens only the page, such as the command palette's.
    func searchIndex(locale: Locale) -> String {
        ([ownIndex(locale: locale)] + rows.map { $0.searchIndex(locale: locale) }).joined(separator: " ")
    }

    /// Where a search for `query` opens the section: on the page when its
    /// title, terms or a row on the page match, inside a folded part of the
    /// page when only a row there does, or nil when nothing matches.
    @MainActor
    func target(matching query: String, locale: Locale) -> BrowserSettingsTarget? {
        if Self.index(ownIndex(locale: locale), matches: query, locale: locale)
            || rows.contains(where: { $0.disclosure == nil && $0.matchesSearchQuery(query, locale: locale) })
        {
            return BrowserSettingsTarget(self)
        }
        return rows.first { $0.disclosure != nil && $0.matchesSearchQuery(query, locale: locale) }
            .map { BrowserSettingsTarget(self, in: $0.disclosure) }
    }

    @MainActor
    func matchesSearchQuery(_ query: String, locale: Locale) -> Bool {
        target(matching: query, locale: locale) != nil
    }

    /// Whether the section lists `row`, which its slot checks every row it
    /// draws against.
    func lists(_ row: BrowserSettingsRow) -> Bool {
        rows.contains(row)
    }

    /// The section's title and terms in `locale`.
    private func ownIndex(locale: Locale) -> String {
        [title, searchTerms]
            .map { resource in
                var localizedResource = resource
                localizedResource.locale = locale
                return String(localized: localizedResource)
            }
            .joined(separator: " ")
    }

    private static func index(_ index: String, matches query: String, locale: Locale) -> Bool {
        index.range(of: query, options: [.caseInsensitive, .diacriticInsensitive], locale: locale) != nil
    }

    // MARK: - Actions - Identity

    static func == (lhs: BrowserSettingsSection, rhs: BrowserSettingsSection) -> Bool {
        lhs.name == rhs.name
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(name)
    }
}
