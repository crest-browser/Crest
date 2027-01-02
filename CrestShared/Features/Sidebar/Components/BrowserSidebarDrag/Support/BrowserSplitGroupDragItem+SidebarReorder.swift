import Foundation

extension BrowserSplitGroupDragItem: BrowserSidebarDraggedItem {
    // MARK: - Variables

    var rowID: BrowserSidebarReorderItemID { .splitGroup(groupID) }

    var firstSelectionID: BrowserSelectionItemID? { memberTabIDs.first.map(BrowserSelectionItemID.tab) }

    var carried: CarriedItem { .carriedSplit(CarriedSplit(groupID: groupID, memberTabIDs: memberTabIDs)) }

    /// A split group can never appear here: it moves as one block and refuses
    /// folder zones outright.
    var showsFolderNestOutline: Bool { false }

    // MARK: - Actions - Lifting

    @MainActor
    func stands(
        in space: SpaceModel, section: BrowserSidebarReorderSection, parentItemID: BrowserSidebarReorderItemID?
    ) -> Bool {
        let members = space.splitMembers(of: groupID)
        guard let first = members.first, members.map(\.id) == memberTabIDs else { return false }
        return section == .tabs(placement: first.placement, folderID: first.folderID)
    }
}
