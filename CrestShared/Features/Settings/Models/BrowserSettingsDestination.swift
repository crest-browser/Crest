import Foundation

typealias BrowserSettingsDestination = SettingsDestination

extension SettingsDestination: Identifiable {
    // MARK: - Static Variables

    /// The pages the Apple shells draw folded into their parent's page
    /// rather than on their own: More Customization, inside Appearance.
    private static let foldedIntoParent: Set<SettingsDestination> = [.moreCustomization]

    // MARK: - Variables

    var id: String { name }

    /// Whether the shells draw this page folded into its parent's.
    var foldsIntoParent: Bool {
        Self.foldedIntoParent.contains(self)
    }

    /// The page that draws this destination: its parent's, where it folds
    /// into it, or its own.
    var drawingPage: SettingsDestination {
        foldsIntoParent ? (parent ?? self) : self
    }

    // MARK: - Actions - Availability

    @MainActor
    func isProvided(in state: CoreState) -> Bool {
        state.settingsCatalog?.offered.contains(self) == true
    }

    /// The native search field matches the core's localized catalog metadata,
    /// and lists a page too where one of `sections` the search found lives
    /// on it.
    @MainActor
    static func visible(
        matching searchText: String, locale: Locale, in state: CoreState, sections: [SettingsSearchEntry] = []
    ) -> [SettingsDestination] {
        guard let catalog = state.settingsCatalog else { return [] }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return catalog.leading + catalog.trailing }
        let matches =
            catalog.offered.filter { $0.matchesSearchQuery(query, locale: locale) }
            + sections.filter { $0.target.spaceTab == nil }.map(\.target.destination)
        return (catalog.leading + catalog.trailing).filter { destination in
            matches.contains(destination) || matches.contains { $0.parent == destination }
        }
    }
}
