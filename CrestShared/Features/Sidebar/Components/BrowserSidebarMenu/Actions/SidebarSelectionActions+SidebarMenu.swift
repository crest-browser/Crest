import Foundation

// The actions a menu's row takes on the window's sidebar selection.

extension AddTabToSidebarSelection {
    @MainActor func perform(on turn: BrowserSidebarMenuTurn) {
        turn.browser.tabMultiSelection.click(
            .tab(tabID), units: BrowserSidebarSelection.itemUnits(in: turn.browser), command: true)
    }
}

extension AddFolderToSidebarSelection {
    @MainActor func perform(on turn: BrowserSidebarMenuTurn) {
        turn.browser.tabMultiSelection.click(
            .folder(folderID), units: BrowserSidebarSelection.itemUnits(in: turn.browser), command: true)
    }
}

extension SelectAllSidebarItems {
    @MainActor func perform(on turn: BrowserSidebarMenuTurn) {
        BrowserSidebarSelection.selectAll(in: turn.browser, spaceID: spaceID, sections: sections.map(Set.init))
    }
}

extension ClearSidebarSelection {
    @MainActor func perform(on turn: BrowserSidebarMenuTurn) {
        turn.selection(ifUnchangedSince: expectedRevision)?.clear()
    }
}

extension ReselectSidebarItems {
    @MainActor func perform(on turn: BrowserSidebarMenuTurn) {
        let items = tabIDs.map(BrowserSelectionItemID.tab) + folderIDs.map(BrowserSelectionItemID.folder)
        turn.selection(ifUnchangedSince: expectedRevision)?.selectAll(units: items.map { [$0] })
    }
}

extension ShowRejectionNotice {
    /// Says in the selection's message why the core refused a row, and shakes
    /// pinned tabs that have no room for what it would pin. A link's
    /// refused route is announced on its own, wherever it came from.
    @MainActor func perform(on turn: BrowserSidebarMenuTurn) {
        guard rejection.linkRouteUnavailable == nil else { return }
        turn.browser.tabMultiSelection.message = rejection.placementExplanation
        turn.browser.shakePins(refusing: rejection)
    }
}
