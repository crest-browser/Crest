import Foundation

// The actions a menu's row takes on the pages the window hosts.

extension CopyLinkUrls {
    /// One link goes to the pasteboard as an address, several as their text.
    @MainActor func perform(on turn: BrowserSidebarMenuTurn) {
        let prepared = copiedLinks
        if prepared.count == 1 {
            BrowserPageLinkClipboard.copy(prepared[0])
        } else {
            BrowserPageLinkClipboard.copy(prepared)
        }
    }
}

extension RefreshHostPageIcon {
    @MainActor func perform(on turn: BrowserSidebarMenuTurn) {
        guard case .tabMenuChoice(let choice) = turn.choice else { return }
        turn.context.pullNewIcon(choice.tabID)
    }
}

extension StopHostTabSharing {
    @MainActor func perform(on turn: BrowserSidebarMenuTurn) { turn.context.stopTabSharing(tabID) }
}

extension ReturnHostTabToSavedAddress {
    @MainActor func perform(on turn: BrowserSidebarMenuTurn) { turn.context.restoreSavedLocation?(tabID) }
}

extension UnloadHostTabs {
    @MainActor func perform(on turn: BrowserSidebarMenuTurn) {
        turn.context.pageAccess.unloadPages(tabIDs, turn.host.assignment) { afterUnload?.perform(on: turn) }
    }
}

extension PrepareTabDismissal {
    /// Asks the tabs' pages whether they may go, and has the core go on with
    /// the row once they agree.
    @MainActor func perform(on turn: BrowserSidebarMenuTurn) {
        let closing = tabIDs.map { BrowserTabRuntimeAssignment(tabID: $0, in: turn.host.assignment) }
        turn.browser.performPageDismissal(of: closing) { turn.continueRun(runID, dismissing: tabIDs) }
    }
}
