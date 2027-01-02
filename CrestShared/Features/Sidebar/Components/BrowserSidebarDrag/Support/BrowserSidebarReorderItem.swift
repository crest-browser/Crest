import Foundation

/// Something the sidebar can reorder in place. Tabs, folders, and split groups
/// share the same lift, displacement, and drop-indicator machinery; only the
/// committed move differs.
enum BrowserSidebarReorderItem: Equatable, Sendable {
    case tab(BrowserTabDragItem)
    case folder(BrowserFolderDragItem)
    /// The group header moves all members together.
    case splitGroup(BrowserSplitGroupDragItem)

    // MARK: - Variables

    /// The item's payload, which carries every rule that differs by kind.
    var dragged: any BrowserSidebarDraggedItem {
        switch self {
        case .tab(let item): item
        case .folder(let item): item
        case .splitGroup(let item): item
        }
    }

    var id: BrowserSidebarReorderItemID { dragged.rowID }

    var selection: BrowserCapturedSelection? { dragged.selection }

    var spaceAssignment: BrowserSpaceRuntimeAssignment { dragged.spaceAssignment }

    /// The pick that stands for the row in the window's selection: the tab,
    /// the first member of a split, or the folder.
    var firstSelectionID: BrowserSelectionItemID? { dragged.firstSelectionID }

    /// The row as the core carries it.
    var carried: CarriedItem { dragged.carried }

    /// Whether a folder's header wears an outline around the whole row when
    /// this lift would land inside it.
    var showsFolderNestOutline: Bool { dragged.showsFolderNestOutline }

    // MARK: - Initializers

    /// Turn the core's chosen row into the payload the drag session needs.
    init(_ item: CarriedItem, in assignment: BrowserSpaceRuntimeAssignment, selection: BrowserCapturedSelection?) {
        let (spaceID, profileID) = (assignment.spaceID, assignment.profileID)
        switch item {
        case .carriedTab(let tab):
            self = .tab(
                BrowserTabDragItem(tabID: tab.tabID, spaceID: spaceID, profileID: profileID, selection: selection))
        case .carriedFolder(let folder):
            self = .folder(
                BrowserFolderDragItem(
                    folderID: folder.folderID, spaceID: spaceID, profileID: profileID, selection: selection))
        case .carriedSplit(let split):
            self = .splitGroup(
                BrowserSplitGroupDragItem(
                    groupID: split.groupID, spaceID: spaceID, profileID: profileID,
                    memberTabIDs: split.memberTabIDs, selection: selection))
        }
    }

    // MARK: - Actions - Lifting

    /// Whether the row still stands in `space` where it was lifted from, in
    /// `section` and inside `parentItemID`'s row: the Space still lists it
    /// there, and a split still holds the members it stood for.
    @MainActor
    func stands(
        in space: SpaceModel, section: BrowserSidebarReorderSection, parentItemID: BrowserSidebarReorderItemID?
    ) -> Bool {
        dragged.stands(in: space, section: section, parentItemID: parentItemID)
    }
}

/// Identity for a reorderable row, so one registry can hold tabs, folders, and
/// split groups.
enum BrowserSidebarReorderItemID: Hashable, Sendable {
    case tab(UUID)
    case folder(UUID)
    case splitGroup(UUID)

    // MARK: - Initializers

    /// The row the core names `key`.
    init(_ key: CarryRowId) {
        self = key.kind.opensList ? .folder(key.id) : key.kind.groupsTabs ? .splitGroup(key.id) : .tab(key.id)
    }

    // MARK: - Variables

    /// The row as the core names it.
    var key: CarryRowId {
        switch self {
        case .tab(let id): CarryRowId(kind: .tab, id: id)
        case .folder(let id): CarryRowId(kind: .folder, id: id)
        case .splitGroup(let id): CarryRowId(kind: .split, id: id)
        }
    }

    var folderID: UUID? {
        guard case .folder(let id) = self else { return nil }
        return id
    }

    var tabID: UUID? {
        guard case .tab(let id) = self else { return nil }
        return id
    }

    /// The identity the core's sidebar outline gives this row.
    var rowID: UUID {
        switch self {
        case .tab(let id), .folder(let id), .splitGroup(let id): id
        }
    }
}
