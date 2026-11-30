import Foundation

/// The rows of the Tabs settings page that list themselves.
extension BrowserSettingsRow {
    // MARK: - New tabs

    static let switchToOpenedTabs = BrowserSettingsRow(
        name: "switchToOpenedTabs", title: "Switch to tabs opened from links")
    static let followMovedTabs = BrowserSettingsRow(
        name: "followMovedTabs", title: "Follow tabs moved to another Space")
    static let newTabPosition = BrowserSettingsRow(
        name: "newTabPosition", title: "Open new tabs at", choices: NewTabPosition.all.map(\.title))
    static let newTabsJoinFolder = BrowserSettingsRow(
        name: "newTabsJoinFolder", title: "Open new tabs in the current folder")

    // MARK: - Pinned and saved tabs

    static let pinnedTabsAfterClosing = BrowserSettingsRow(
        name: "pinnedTabsAfterClosing", title: "Pinned tabs after closing",
        choices: SavedTabClosePolicy.all.map(\.title))
    static let savedTabsAfterClosing = BrowserSettingsRow(
        name: "savedTabsAfterClosing", title: "Saved tabs after closing", choices: SavedTabClosePolicy.all.map(\.title))
    static let keepSavedTabsAfterUnloading = BrowserSettingsRow(
        name: "keepSavedTabsAfterUnloading", title: "Keep saved tabs after unloading")
    static let faviconReturnsToSavedURL = BrowserSettingsRow(
        name: "faviconReturnsToSavedURL", title: "Click the favicon to return to the saved URL")

    // MARK: - Split View, switching and Tidy

    static let splitFocusFollowsPointer = BrowserSettingsRow(
        name: "splitFocusFollowsPointer", title: "Focus follows pointer")
    static let showRecentTabs = BrowserSettingsRow(name: "showRecentTabs", title: "Show recent tabs while switching")
    static let offerTidy = BrowserSettingsRow(name: "offerTidy", title: "Offer Tidy for open tabs")
}
