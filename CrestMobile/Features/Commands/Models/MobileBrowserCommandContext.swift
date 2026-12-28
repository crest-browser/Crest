import SwiftUI

struct MobileBrowserCommandContext {
    let isPrivateBrowsing: Bool
    let canGoBack: Bool
    let canGoForward: Bool
    let hasSelectedTab: Bool
    let hasActivePage: Bool
    /// The active page shows a site, whose data the site commands clear.
    let showsSite: Bool
    let isLoading: Bool
    /// Whether closing the shown tab leaves the window something to show, with
    /// nothing over the tab to close first.
    let canDismissSelectedTab: Bool
    /// Whether no Peek or Quick Window stands over the shown tab.
    let showsNothingOverTab: Bool
    /// Whether the shown Space is unlocked and has a folder open to collapse.
    let canCollapseAllFolders: Bool
    /// Where each numbered command leads in this window, per the core.
    let numberedSelections: [BrowserCommand: NumberedSelection]
    /// Whether the device offers a command at all: the default engine or an
    /// engine a page is open on supports the command's feature.
    let isOffered: @MainActor (BrowserCommand) -> Bool
    /// Whether what the window shows allows a command, per the core.
    let isAllowed: @MainActor (BrowserCommand) -> Bool
    /// Whether a narrow window shows its tabs over the page, where picking
    /// even the shown tab or Space opens the page.
    let opensPageFromTabViewer: Bool
    let readerModeActionTitle: LocalizedStringResource
    let canToggleReaderMode: Bool
    let canToggleTranslationToolbar: Bool
    let isTranslationToolbarVisible: Bool
    let contentBlockingActionTitle: LocalizedStringResource

    let openNewTab: () -> Void
    let togglePrivateBrowsing: () -> Void
    let openLocation: () -> Void
    let goBack: () -> Void
    let goForward: () -> Void
    let reloadOrStop: () -> Void
    let stopLoading: () -> Void
    let reloadFromOrigin: () -> Void
    let toggleSelectedTabPinned: () -> Void
    /// Whether the focused card has anywhere to go on a side of the screen.
    let canMoveFocusedSplitCard: (BrowserSplitCardMoveDirection) -> Bool
    /// Runs a command in the core, and then has the window follow it.
    let runInCore: (BrowserCommand, MobileCommandFollowUp) -> Void
    let toggleReaderMode: () -> Void
    let setTranslationToolbarVisible: (Bool) -> Void
    let toggleContentBlocking: () async -> Void
    let pickElementToBlock: () -> Void
    let hasBlockedElements: Bool
    let showBlockedElements: () -> Void
    let presentFind: () -> Void
    let zoomIn: () -> Void
    let zoomOut: () -> Void
    let resetZoom: () -> Void
    let copyPageLink: () -> Void
    let copyPageLinkAsMarkdown: () -> Void
    let printPage: () -> Void
    /// Clears what the active page's site keeps in a category, reloads it,
    /// and says how it went.
    let clearSiteData: (BrowsingDataCategory) async -> Void
    let toggleSidebar: () -> Void
    let presentHistory: () -> Void
    let presentArchive: () -> Void
    let presentDownloads: () -> Void
    let copyPageTitle: () -> Void
    /// Opens the active page's address in private browsing.
    let openPageInPrivateBrowsing: () -> Void
    /// Opens the active page's address as a new tab in another Space of the
    /// window, unlocking it first.
    let openPageInSpace: (UUID) -> Void
    /// Opens Settings at a destination.
    let openSettings: (BrowserSettingsDestination) -> Void
}
