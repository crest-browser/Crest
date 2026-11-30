import Foundation

/// The rows of the About settings page that list themselves. An update's
/// status and its actions follow the update under way, so search finds them
/// by their section.
extension BrowserSettingsRow {
    // MARK: - Software updates

    #if os(macOS)
        static let checkForUpdatesAutomatically = BrowserSettingsRow(
            name: "checkForUpdatesAutomatically", title: "Check for updates automatically")
        static let installUpdatesAutomatically = BrowserSettingsRow(
            name: "installUpdatesAutomatically", title: "Download and install updates automatically")
        static let updateChannel = BrowserSettingsRow(
            name: "updateChannel", title: "Update channel", choices: BrowserSoftwareUpdateChannel.offered.map(\.title))
        static let checkForUpdates = BrowserSettingsRow(name: "checkForUpdates", title: "Check for Updates…")
    #endif

    // MARK: - What's new and community

    /// The link to this build's release page, named with its version.
    static let whatsNewInCrest = BrowserSettingsRow(
        name: "whatsNewInCrest", title: "What's New in Crest \(BrowserAboutBuildInformation.current.version)")
    static let shareFeedback = BrowserSettingsRow(name: "shareFeedback", title: "Share Feedback on r/CrestBrowser")
    static let reportIssue = BrowserSettingsRow(name: "reportIssue", title: "Report an Issue")
    static let viewRoadmap = BrowserSettingsRow(name: "viewRoadmap", title: "View the Roadmap")
}
