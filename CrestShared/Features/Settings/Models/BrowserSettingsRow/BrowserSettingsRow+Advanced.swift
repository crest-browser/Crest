import Foundation

/// The rows of the Advanced settings page that list themselves. Setup's
/// actions are the ones each shell offers, so search finds them by their
/// section.
extension BrowserSettingsRow {
    static let featureFlags = BrowserSettingsRow(
        name: "featureFlags", title: BrowserSettingsDestination.featureFlags.title)

    // MARK: - Import and export

    static let exportBrowserData = BrowserSettingsRow(name: "exportBrowserData", title: "Export Browser Data…")
    static let importBrowserData = BrowserSettingsRow(name: "importBrowserData", title: "Import Browser Data…")
    static let exportBookmarks = BrowserSettingsRow(name: "exportBookmarks", title: "Export Bookmarks as HTML…")
}
