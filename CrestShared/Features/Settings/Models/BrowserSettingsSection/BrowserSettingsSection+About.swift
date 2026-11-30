import Foundation

/// The sections of the About settings page.
///
/// The version, updates, what's new and community links.
extension BrowserSettingsSection {
    static let version = BrowserSettingsSection(
        name: "version", title: "Version",
        searchTerms: "version build bundle identifier")
    static let softwareUpdates = BrowserSettingsSection(
        name: "softwareUpdates", title: "Software updates",
        searchTerms:
            "updates update channel check for updates automatically download install download and install updates automatically",
        rows: softwareUpdateRows
    )
    static let whatsNew = BrowserSettingsSection(
        name: "whatsNew", title: "What's New",
        searchTerms: "what's new changelog release notes",
        rows: [.whatsNewInCrest])
    static let community = BrowserSettingsSection(
        name: "community", title: "Community and support",
        searchTerms: "feedback Reddit GitHub issues report roadmap support community",
        rows: [.shareFeedback, .reportIssue, .viewRoadmap])

    // MARK: - Platform rows

    /// Crest updates itself only on the Mac; the App Store updates it
    /// elsewhere.
    private static var softwareUpdateRows: [BrowserSettingsRow] {
        #if os(macOS)
            [.checkForUpdatesAutomatically, .installUpdatesAutomatically, .updateChannel, .checkForUpdates]
        #else
            []
        #endif
    }
}
