import Foundation

extension BrowserStore {
    /// Moves a tab within its Space, and answers whether it moved. The core
    /// takes a split member out of its split for a section that holds none.
    func moveSessionTab(
        _ id: UUID, in spaceID: UUID, to placement: TabPlacement,
        folderID: UUID? = nil, before anchor: UUID? = nil
    ) -> Bool {
        family.send(
            MoveTab(
                workspaceID: family.workspaceID, spaceID: spaceID, tabID: id, placement: placement,
                folderID: folderID, beforeTabID: anchor, leavesSplit: false, windowID: windowID),
            from: self)
    }
}
