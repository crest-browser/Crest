import Foundation

// The actions a menu's row takes on the window's sidebar selection.

extension AddTabToSidebarSelection {
    @MainActor func perform(on turn: BrowserSidebarMenuTurn) {
        turn.browser.tabMultiSelection.add(.tab(tabID), units: BrowserSidebarSelection.itemUnits(in: turn.browser))
    }
}

extension AddFolderToSidebarSelection {
    @MainActor func perform(on turn: BrowserSidebarMenuTurn) {
        turn.browser.tabMultiSelection.add(
            .folder(folderID), units: BrowserSidebarSelection.itemUnits(in: turn.browser))
    }
}

extension SelectAllSidebarItems {
    @MainActor func perform(on turn: BrowserSidebarMenuTurn) {
        BrowserSidebarSelection.selectAll(in: turn.browser, spaceID: spaceID, sections: sections.map(Set.init))
    }
}
