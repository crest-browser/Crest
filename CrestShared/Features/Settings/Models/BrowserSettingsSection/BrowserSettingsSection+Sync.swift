import Foundation

/// The sections of the Sync settings page.
///
/// iCloud sync, what syncs and diagnostics. A conflict between this device
/// and iCloud is the page's status, not a section search offers.
extension BrowserSettingsSection {
    static let iCloud = BrowserSettingsSection(
        name: "iCloud", title: "iCloud",
        searchTerms: "iCloud CloudKit sync now pull from iCloud status account upload download errors sync with iCloud",
        rows: [.syncWithICloud, .syncStatus, .iCloudAccount, .syncNow, .pullFromICloud])
    static let syncScope = BrowserSettingsSection(
        name: "syncScope", title: "What syncs",
        searchTerms:
            "Spaces tabs history Crest Passwords cookies website data cookies and website data Spaces, tabs and history",
        rows: [.syncsSpacesTabsHistory, .syncsCrestPasswords, .syncsWebsiteData]
    )
    static let syncDiagnostics = BrowserSettingsSection(
        name: "syncDiagnostics", title: "Diagnostics",
        searchTerms: "diagnostics monitor pending records",
        rows: [.syncDiagnostics])
}
