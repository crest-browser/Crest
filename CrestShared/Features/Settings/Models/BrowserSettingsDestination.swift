import Foundation

typealias BrowserSettingsDestination = SettingsDestination

extension SettingsDestination: Identifiable {
    // MARK: - Variables

    var id: String { name }

    // MARK: - Actions - Availability

    @MainActor
    func isProvided(in state: CoreState) -> Bool {
        state.settingsCatalog?.offered.contains(self) == true
    }

    @MainActor
    static func visible(matching searchText: String, locale: Locale, in state: CoreState) -> [SettingsDestination] {
        groups(matching: searchText, locale: locale, in: state).flatMap { $0 }
    }

    /// Match localized words only for the pages the core groups under each row.
    @MainActor
    static func groups(matching searchText: String, locale: Locale, in state: CoreState) -> [[SettingsDestination]] {
        guard let catalog = state.settingsCatalog else { return [] }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return [catalog.leading, catalog.trailing].map { rows in
            rows.filter { row in
                query.isEmpty || row.searchIn.contains { $0.matchesSearchQuery(query, locale: locale) }
            }.map(\.destination)
        }
    }
}

extension SettingsCatalogAnswer {
    /// The route for the current platform and engine roster.
    func path(to destination: SettingsDestination) -> SettingsPath? {
        paths.first { $0.requested == destination }
    }

    func available(_ tab: SettingsSpaceTab) -> SettingsSpaceTab {
        spaceTabs.contains(tab) ? tab : spaceHome
    }
}
