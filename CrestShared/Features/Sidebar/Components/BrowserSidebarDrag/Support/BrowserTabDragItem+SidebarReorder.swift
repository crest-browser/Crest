import Foundation

extension BrowserTabDragItem: BrowserSidebarDraggedItem {
    // MARK: - Variables

    var rowID: BrowserSidebarReorderItemID { .tab(tabID) }

    var firstSelectionID: BrowserSelectionItemID? { .tab(tabID) }

    var carried: CarriedItem { .carriedTab(CarriedTab(tabID: tabID)) }

    var showsFolderNestOutline: Bool { false }

    // MARK: - Actions - Lifting

    @MainActor
    func stands(
        in space: SpaceModel, section: BrowserSidebarReorderSection, parentItemID: BrowserSidebarReorderItemID?
    ) -> Bool {
        guard let tab = space.shownTab(tabID),
            space.shownSplit(containing: tab.id).map(BrowserSidebarReorderItemID.splitGroup) == parentItemID
        else { return false }
        return section == .tabs(placement: tab.placement, folderID: tab.folderID)
    }
}
