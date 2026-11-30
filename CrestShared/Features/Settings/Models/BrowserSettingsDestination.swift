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

    /// The native search field matches the core's localized catalog metadata.
    @MainActor
    static func visible(matching searchText: String, locale: Locale, in state: CoreState) -> [SettingsDestination] {
        guard let catalog = state.settingsCatalog else { return [] }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return catalog.leading + catalog.trailing }
        let matches = catalog.offered.filter { $0.matchesSearchQuery(query, locale: locale) }
        return (catalog.leading + catalog.trailing).filter { destination in
            matches.contains(destination) || matches.contains { $0.parent == destination }
        }
    }
}
