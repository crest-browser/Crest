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

    /// Runs an intent the window issued that copies tabs, and answers the
    /// copies it made, or nil when the core refused it. The core gives each
    /// copy its source's back and forward history.
    @discardableResult
    func sendCopying(_ intent: some Intent) -> [TabCopied]? {
        try? commitCopying(intent)
    }

    /// Runs an intent as `sendCopying` does, and answers the copies or throws
    /// the rule that refused it.
    @discardableResult
    func commitCopying(_ intent: some Intent) throws(Rejection) -> [TabCopied] {
        try family.commit(intent, from: self).compactMap(\.tabCopied)
            .filter { $0.workspaceID == family.workspaceID }
    }
}
