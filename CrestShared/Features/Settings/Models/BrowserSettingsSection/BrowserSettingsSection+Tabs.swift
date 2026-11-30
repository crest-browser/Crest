import Foundation

/// The sections of the Tabs settings page.
///
/// New, pinned and saved tabs, switching, Tidy and sidebar widgets.
extension BrowserSettingsSection {
    static let newTabs = BrowserSettingsSection(
        name: "newTabs", title: "New tabs",
        searchTerms:
            "switch focus tabs opened from links Shift follow tabs moved to another Space move between Spaces open new tabs at position current folder Command-click middle-click open new tabs in the current folder",
        rows: [.switchToOpenedTabs, .followMovedTabs, .newTabPosition, .newTabsJoinFolder]
    )
    static let durableTabs = BrowserSettingsSection(
        name: "durableTabs", title: "Pinned and saved tabs",
        searchTerms:
            "pinned saved close resume restore root URL favicon unload unloading return click the favicon to return to the saved URL keep saved tabs after unloading",
        rows: durableTabRows
    )
    static let splitFocus = BrowserSettingsSection(
        name: "splitFocus", title: "Split View",
        searchTerms: "Split View focus follows pointer mouse",
        rows: [.splitFocusFollowsPointer])
    static let recentTabs = BrowserSettingsSection(
        name: "recentTabs", title: "Switching",
        searchTerms: "recent tabs switcher switching Control-Tab show recent tabs while switching",
        rows: [.showRecentTabs])
    static let tidy = BrowserSettingsSection(
        name: "tidy", title: "Tidy",
        searchTerms: "Tidy organize sort open tabs into groups by topic Apple Intelligence offer Tidy for open tabs",
        rows: [.offerTidy])
    static let sidebarWidgets = BrowserSettingsSection(
        name: "sidebarWidgets", title: "Sidebar widgets",
        searchTerms: "sidebar widgets Now Playing media cards")

    /// Only the Mac's saved tabs return to their saved URL from the favicon.
    private static var durableTabRows: [BrowserSettingsRow] {
        #if os(macOS)
            [.pinnedTabsAfterClosing, .savedTabsAfterClosing, .keepSavedTabsAfterUnloading, .faviconReturnsToSavedURL]
        #else
            [.pinnedTabsAfterClosing, .savedTabsAfterClosing, .keepSavedTabsAfterUnloading]
        #endif
    }
}
