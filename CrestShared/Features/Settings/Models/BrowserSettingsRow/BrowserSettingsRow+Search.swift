import Foundation

/// The rows of the Search settings page that list themselves.
extension BrowserSettingsRow {
    // MARK: - Search

    static let defaultSearchProvider = BrowserSettingsRow(name: "defaultSearchProvider", title: "Default search")
    static let privateSearchProvider = BrowserSettingsRow(name: "privateSearchProvider", title: "Private windows")
    static let searchSuggestions = BrowserSettingsRow(name: "searchSuggestions", title: "Search suggestions")
    static let tabToSearchProviders = BrowserSettingsRow(
        name: "tabToSearchProviders", title: "Tab to search providers")
    static let spaceToSearchProviders = BrowserSettingsRow(
        name: "spaceToSearchProviders", title: "Space to search providers",
        choices: SearchProviderSpaceTrigger.all.map(\.title))

    // MARK: - Results

    static let paletteLayout = BrowserSettingsRow(
        name: "paletteLayout", title: "Layout", choices: PaletteLayout.all.map(\.title))
    static let paletteTopHit = BrowserSettingsRow(name: "paletteTopHit", title: "Top Hit")
    static let palettePrefersOpenTabs = BrowserSettingsRow(name: "palettePrefersOpenTabs", title: "Prefer open tabs")
    static let paletteShowsReasons = BrowserSettingsRow(name: "paletteShowsReasons", title: "Show match reasons")
    static let paletteResetOrder = BrowserSettingsRow(name: "paletteResetOrder", title: "Reset Order")

    // MARK: - Typing

    static let paletteSitesBeforeSearch = BrowserSettingsRow(
        name: "paletteSitesBeforeSearch", title: "Sites before search")
    static let paletteCompletesInline = BrowserSettingsRow(
        name: "paletteCompletesInline", title: "Complete addresses inline")
    static let paletteLearnsChoices = BrowserSettingsRow(name: "paletteLearnsChoices", title: "Learn from my choices")
    static let paletteClearLearned = BrowserSettingsRow(
        name: "paletteClearLearned", title: "Clear Learned Choices…")

    // MARK: - Search providers

    static let addSearchProvider = BrowserSettingsRow(name: "addSearchProvider", title: "Add Provider…")
    static let restoreSearchProviders = BrowserSettingsRow(name: "restoreSearchProviders", title: "Restore Defaults…")
}
