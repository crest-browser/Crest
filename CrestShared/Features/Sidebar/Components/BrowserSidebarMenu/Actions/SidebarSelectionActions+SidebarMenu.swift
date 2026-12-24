import Foundation

// The actions a menu's row takes on the window's sidebar selection.

extension AddTabToSidebarSelection {
    @MainActor func perform(on turn: BrowserSidebarMenuTurn) {
        turn.addToSelection(.tab(tabID))
    }
}

extension AddFolderToSidebarSelection {
    @MainActor func perform(on turn: BrowserSidebarMenuTurn) {
        turn.addToSelection(.folder(folderID))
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

extension OfferClearUndo {
    /// Offers the window's Undo for the tabs the row archived, which Edit ›
    /// Undo calls what the row does.
    @MainActor func perform(on turn: BrowserSidebarMenuTurn) {
        let title = (turn.choice.rowLabel ?? .archiveTabs).text
        turn.browser.clearUndo?.offerUndo(
            of: BrowserTabBatchActions(browser: turn.browser, spaceAccess: turn.context.spaceAccess).archiving(
                turn.dismissedTabIDs, in: turn.host.assignment, as: clearID, saying: message,
                named: String(localized: title)))
    }
}

extension ReselectSidebarItems {
    /// Keeps what the row moved selected where it landed. Picking in a mode of
    /// its own is done once a row has moved its picks.
    @MainActor func perform(on turn: BrowserSidebarMenuTurn) {
        guard let selection = turn.selection(ifUnchangedSince: expectedRevision) else { return }
        guard !selection.isPicking else {
            selection.clear()
            return
        }
        let items = tabIDs.map(BrowserSelectionItemID.tab) + folderIDs.map(BrowserSelectionItemID.folder)
        selection.selectAll(units: items.map { [$0] })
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

extension MenuChoice {
    /// The title of the row that made the choice, for a row of a folder or a
    /// selection, whose tabs it may archive together, or nil for any other.
    fileprivate var rowLabel: MenuLabel? {
        switch self {
        case .folderMenuChoice(let choice): choice.action.label
        case .selectionMenuChoice(let choice): choice.action.label
        default: nil
        }
    }
}
