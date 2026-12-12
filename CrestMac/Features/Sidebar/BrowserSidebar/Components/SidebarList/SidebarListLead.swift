import SwiftUI

/// The tab the window shows in the native sidebar list, which the selection
/// follows: where it lies among the list's entries, and how its row draws
/// there.
@MainActor
struct SidebarListLead {
    // MARK: - Variables

    let tab: TabStateModel
    /// The entry that holds the tab's row: the row itself, its split, or the
    /// outermost folder around it.
    let entryID: SidebarListEntry.ID
    /// The folders around the tab, from the nearest out.
    let folderIDs: [UUID]
    /// Whether the row stands in a split's container.
    let isSplitMember: Bool

    var id: UUID { tab.id }
    var rowID: BrowserSidebarReorderItemID { .tab(tab.id) }
    /// Whether the list itself stands the row in place, rather than a folder
    /// or a split inside one of its entries.
    var isEntry: Bool { entryID == .item(rowID) }
    /// How many containers hold the row, which its corners follow.
    var layerDepth: Int { folderIDs.count + (isSplitMember ? 1 : 0) }
    /// How far the row moves its icon and title in past where its surface
    /// puts them.
    var contentIndent: CGFloat {
        BrowserFolderLayout.rowContentIndent(depth: folderIDs.count)
            + (isSplitMember ? BrowserFolderLayout.contentIndent : 0)
    }
    /// How far the row's surface stands in from the row's sides.
    var surfaceInset: CGFloat { isSplitMember ? 0 : BrowserSidebarMetrics.layerInset }

    // MARK: - Initializers

    init(_ tab: TabStateModel, in space: SpaceModel) {
        self.tab = tab
        var folderIDs: [UUID] = []
        var next = tab.folderID
        while let id = next, !folderIDs.contains(id), let folder = space.folders.model(id) {
            folderIDs.append(id)
            next = folder.parentID
        }
        self.folderIDs = folderIDs
        isSplitMember = tab.splitGroupID != nil
        entryID =
            if let outermost = folderIDs.last {
                .item(.folder(outermost))
            } else if let group = tab.splitGroupID {
                .item(.splitGroup(group))
            } else {
                .item(.tab(tab.id))
            }
    }

    // MARK: - Actions - Reading

    /// Whether `drag` carries the row, alone or in what holds it.
    func isCarried(by drag: SidebarListView.DragLayout) -> Bool {
        var holders = folderIDs.map { BrowserSidebarReorderItemID.folder($0) } + [rowID]
        if let group = tab.splitGroupID { holders.append(.splitGroup(group)) }
        return holders.contains { drag.liftedIDs.contains($0) || drag.liftOwnerID == $0 }
    }

    /// The outermost closed folder around the tab, which shows in its place.
    func closedFolderID(in space: SpaceModel) -> UUID? {
        folderIDs.last { space.folders.model($0)?.isCollapsed == true }
    }
}

extension SidebarListLead: @MainActor Equatable {
    /// Two are equal when the same tab's row lies in the same containers.
    static func == (lhs: SidebarListLead, rhs: SidebarListLead) -> Bool {
        lhs.tab === rhs.tab && lhs.entryID == rhs.entryID && lhs.folderIDs == rhs.folderIDs
            && lhs.isSplitMember == rhs.isSplitMember
    }
}
