import Foundation

/// The sections of the Privacy settings page and its Space pages.
///
/// System permissions on the Mac, and each Space's privacy.
extension BrowserSettingsSection {
    static let systemPermissions = BrowserSettingsSection(
        name: "systemPermissions", title: "System permissions",
        searchTerms:
            "system permissions access camera microphone location notifications passkeys files folders downloads allow blocked repair",
        rows: systemPermissionRows
    )
    static let spacePrivacyPages = BrowserSettingsSection(
        name: "spacePrivacyPages", title: "Spaces",
        searchTerms: "each Space history site permissions privacy")
    static let privacySpace = BrowserSettingsSection(
        name: "privacySpace", title: "Space",
        searchTerms: "choose Space",
        rows: [.privacySpace])
    /// Shown where the window's workspace locks Spaces, which a private
    /// window's doesn't.
    static let spaceLock = BrowserSettingsSection(
        name: "spaceLock", title: "Lock",
        searchTerms: "lock Touch ID Face ID password private protect locks again background",
        rows: [.spaceLock],
        isShownForSpace: { browser, _ in browser.family.workspace?.kind.locksSpaces == true })
    static let dataRetention = BrowserSettingsSection(
        name: "dataRetention", title: "Keep",
        searchTerms: "history retention keep records archive downloads delete older records",
        rows: BrowserDataRetentionCategory.all.map(BrowserSettingsRow.keeping))
    static let sitePermissions = BrowserSettingsSection(
        name: "sitePermissions", title: "Site permissions",
        searchTerms:
            "site permissions camera microphone location notifications reset all",
        rows: [.resetSitePermissions],
        requiredCapability: .permissions
    )
    static let websiteData = BrowserSettingsSection(
        name: "websiteData", title: "Website data",
        searchTerms: "cookies website data cache storage remove signed out",
        rows: [.searchWebsiteData, .removeAllWebsiteData])
    static let clearBrowsingData = BrowserSettingsSection(
        name: "clearBrowsingData", title: "Clear browsing data",
        searchTerms: "clear browsing data history cache time range",
        rows: [.clearingTimeRange] + BrowsingDataCategory.all.map(BrowserSettingsRow.clearing) + [.clearBrowsingData])

    // MARK: - Platform rows

    /// What macOS lets Crest reach; other systems ask each site's permission
    /// themselves.
    private static var systemPermissionRows: [BrowserSettingsRow] {
        #if os(macOS)
            BrowserSystemPermission.all.map(BrowserSettingsRow.systemPermission)
        #else
            []
        #endif
    }
}
