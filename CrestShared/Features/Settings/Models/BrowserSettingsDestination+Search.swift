import Foundation

extension BrowserSettingsDestination {
    /// The destination's own title and subtitle in `locale`, for filtering
    /// only. Presentation remains deferred through ``LocalizedStringResource``.
    private func pageSearchIndex(locale: Locale) -> String {
        [title, navigationTitle, subtitle]
            .map { resource in
                var localizedResource = resource
                localizedResource.locale = locale
                return String(localized: localizedResource)
            }
            .joined(separator: " ")
    }

    /// Whether the query finds the page: its title or subtitle, or a section
    /// the device offers on it.
    @MainActor
    func matchesSearchQuery(_ query: String, locale: Locale, in state: CoreState) -> Bool {
        pageSearchIndex(locale: locale).range(
            of: query,
            options: [.caseInsensitive, .diacriticInsensitive],
            locale: locale
        ) != nil || !targets(matching: query, locale: locale, in: state).isEmpty
    }

    /// Where the query finds the page, in drawing order: each section the
    /// device offers and the page draws whose words or rows the query finds,
    /// which a search lists under the page.
    @MainActor
    func targets(matching query: String, locale: Locale, in state: CoreState) -> [BrowserSettingsTarget] {
        sections.filter { $0.isProvided(in: state) }.compactMap { $0.target(matching: query, locale: locale) }
    }

    /// Where the query finds the page as `browser` shows it: those of
    /// `targets(matching:locale:in:)` the page draws for the Space it edits,
    /// which is the window's own on a touch shell's Spaces page.
    @MainActor
    func targets(matching query: String, locale: Locale, in browser: BrowserStore) -> [BrowserSettingsTarget] {
        let targets = targets(matching: query, locale: locale, in: browser.core.state)
        guard let space = browser.spaceModel(browser.selectedSpaceID) else { return targets }
        return targets.filter { $0.section.isShown(for: space, in: browser) }
    }
}

extension BrowserSettingsDestination {
    /// Every settings page as the command palette offers it: by its name,
    /// with its title and the words a person might type to find it, which are
    /// those of the sections this platform draws on it while `state`'s engines
    /// provide them, as Settings search finds them.
    @MainActor
    static func palettePages(in state: CoreState) -> [PaletteSettingsPage] {
        all.map { destination in
            PaletteSettingsPage(
                name: destination.name, title: String(localized: destination.title),
                terms: ([String(localized: destination.subtitle)]
                    + destination.sections
                    .filter { $0.isProvided(in: state) }
                    .map { $0.searchIndex(locale: .current) })
                    .joined(separator: " "))
        }
    }
}
