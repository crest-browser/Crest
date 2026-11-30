import Foundation

/// The rows of the Sync settings page that list themselves.
extension BrowserSettingsRow {
    // MARK: - iCloud

    static let syncWithICloud = BrowserSettingsRow(name: "syncWithICloud", title: "Sync with iCloud")
    static let syncStatus = BrowserSettingsRow(name: "syncStatus", title: "Status")
    static let iCloudAccount = BrowserSettingsRow(name: "iCloudAccount", title: "iCloud account")
    static let syncNow = BrowserSettingsRow(name: "syncNow", title: "Sync Now")
    static let pullFromICloud = BrowserSettingsRow(name: "pullFromICloud", title: "Pull from iCloud…")

    // MARK: - What syncs and diagnostics

    static let syncsSpacesTabsHistory = BrowserSettingsRow(
        name: "syncsSpacesTabsHistory", title: "Spaces, tabs and history")
    static let syncsCrestPasswords = BrowserSettingsRow(name: "syncsCrestPasswords", title: "Crest Passwords")
    static let syncsWebsiteData = BrowserSettingsRow(name: "syncsWebsiteData", title: "Cookies and website data")
    static let syncDiagnostics = BrowserSettingsRow(name: "syncDiagnostics", title: "Diagnostics")
}
