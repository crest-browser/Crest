import Foundation

extension BrowserStore {
    /// Puts open tabs in a new folder, or a new group when `isGroup`, and
    /// answers its identity, or nil when the core refused it.
    @discardableResult
    func createTabFolder(_ tabs: [UUID], in spaceID: UUID, isGroup: Bool = false) -> UUID? {
        guard !isDeleting(spaceID), !tabs.isEmpty else { return nil }
        let id = UUID()
        let creation = CreateFolder(
            workspaceID: family.workspaceID, spaceID: spaceID, folderID: id, placement: .current,
            parentID: nil, title: isGroup ? Self.newGroupTitle : Self.newFolderTitle, color: BrandColor.folderDefault,
            symbol: FolderState.defaultSymbol, tabIDs: tabs, leavesSplits: false, isGroup: isGroup)
        guard family.send(creation, from: self) else { return nil }
        return spaceModel(spaceID)?.folders.contains(id) == true ? id : nil
    }

    @discardableResult
    func fileTabs(
        _ tabs: [UUID], matching assignment: BrowserSpaceRuntimeAssignment,
        into folderID: UUID?, location: BrowserFolderLocation, before anchor: UUID? = nil,
        beforeFolderID: UUID? = nil
    ) -> Bool {
        guard spaceModel(matching: assignment) != nil else { return false }
        return family.send(
            FileTabs(
                workspaceID: family.workspaceID, windowID: windowID, spaceID: assignment.spaceID,
                selection: TabSelection(tabIDs: tabs, folderIDs: [], memberTabIDs: tabs),
                placement: location.tabPlacement, folderID: folderID, beforeTabID: anchor,
                beforeFolderID: beforeFolderID, leavesSplits: false),
            from: self)
    }

    /// Moves a folder to the top level of `location`'s section.
    @discardableResult
    func moveFolder(
        _ id: UUID, matching assignment: BrowserSpaceRuntimeAssignment, to location: BrowserFolderLocation
    ) -> Bool {
        guard spaceModel(matching: assignment) != nil else { return false }
        return family.send(
            MoveFolder(
                workspaceID: family.workspaceID, spaceID: assignment.spaceID, folderID: id,
                placement: location.tabPlacement, parentID: nil, beforeFolderID: nil, beforeTabID: nil),
            from: self)
    }
}
