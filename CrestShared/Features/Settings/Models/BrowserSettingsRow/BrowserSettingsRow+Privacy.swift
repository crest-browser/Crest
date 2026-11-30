import Foundation

/// The rows of the Privacy settings page that list themselves.
extension BrowserSettingsRow {
    // MARK: - Space and its lock

    static let privacySpace = BrowserSettingsRow(name: "privacySpace", title: "Space")

    /// The lock's toggle, named for the biometry this device has.
    static let spaceLock = BrowserSettingsRow(name: "spaceLock", title: BrowserSpaceLockMethod.current.toggleTitle)

    // MARK: - Keep

    /// How long the Space keeps one kind of record.
    static func keeping(_ category: BrowserDataRetentionCategory) -> BrowserSettingsRow {
        BrowserSettingsRow(name: "keep-\(category.name)", title: category.title)
    }

    // MARK: - Site permissions and website data

    static let resetSitePermissions = BrowserSettingsRow(name: "resetSitePermissions", title: "Reset All…")
    static let searchWebsiteData = BrowserSettingsRow(name: "searchWebsiteData", title: "Search Websites")
    static let removeAllWebsiteData = BrowserSettingsRow(name: "removeAllWebsiteData", title: "Remove All…")

    // MARK: - Clear browsing data

    static let clearingTimeRange = BrowserSettingsRow(
        name: "clearingTimeRange", title: "Time range", choices: BrowsingDataRange.all.map(\.title))
    static let clearBrowsingData = BrowserSettingsRow(name: "clearBrowsingData", title: "Clear…")

    /// Whether clearing takes one kind of data.
    static func clearing(_ category: BrowsingDataCategory) -> BrowserSettingsRow {
        BrowserSettingsRow(name: "clear-\(category.name)", title: category.title)
    }

    // MARK: - System permissions

    #if os(macOS)
        /// One thing macOS lets Crest reach.
        static func systemPermission(_ permission: BrowserSystemPermission) -> BrowserSettingsRow {
            BrowserSettingsRow(name: "system-\(permission.name)", title: permission.title)
        }
    #endif
}
