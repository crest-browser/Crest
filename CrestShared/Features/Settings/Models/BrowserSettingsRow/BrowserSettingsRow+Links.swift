import Foundation

/// The rows of the Links settings page that list themselves.
extension BrowserSettingsRow {
    // MARK: - Links from other apps and Quick Window

    static let externalLinkDestination = BrowserSettingsRow(
        name: "externalLinkDestination", title: "Open in", choices: ExternalLinkDestination.all.map(\.title))
    static let externalLinkSpace = BrowserSettingsRow(name: "externalLinkSpace", title: "Space")
    static let quickWindowAutoArchive = BrowserSettingsRow(
        name: "quickWindowAutoArchive", title: "Auto-archive", choices: QuickWindowArchivePolicy.all.map(\.title))
    static let quickWindowRemembersSpace = BrowserSettingsRow(
        name: "quickWindowRemembersSpace", title: "Remember the chosen Space for each site")

    // MARK: - Peek

    static let peekOpensCrossSiteLinks = BrowserSettingsRow(
        name: "peekOpensCrossSiteLinks", title: "Open cross-site links from pinned and saved tabs in Peek")
    static let peekClickModifier = BrowserSettingsRow(
        name: "peekClickModifier", title: "Open Peek with", choices: LinkPeekModifier.all.map(\.title))
    static let dragLinksToPeek = BrowserSettingsRow(name: "dragLinksToPeek", title: "Drag links to Peek")
    static let dimPageBehindPeek = BrowserSettingsRow(name: "dimPageBehindPeek", title: "Dim the page behind Peek")
    static let peekSize = BrowserSettingsRow(name: "peekSize", title: "Peek size")
    static let peekAnimationTime = BrowserSettingsRow(name: "peekAnimationTime", title: "Peek animation time")
    static let testPeek = BrowserSettingsRow(name: "testPeek", title: "Test Peek")

    // MARK: - Routing

    static let newRoute = BrowserSettingsRow(name: "newRoute", title: "New Route")
}
