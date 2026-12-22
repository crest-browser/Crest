import Foundation
import Observation

/// Owns the interaction state shared by one window's sidebar and page surfaces.
@Observable
@MainActor
final class BrowserSidebarInteractionState: BrowserStoreInteractionObserving {
    let tabDragState = BrowserTabDragState()
    let folderDragState = BrowserFolderDragState()
    let sidebarReorderState = BrowserSidebarReorderState()
    /// The card of the tab the window's sidebar is rested on.
    let tabPreview = BrowserTabPreviewState()
    /// The folder whose title the window's sidebar is editing, such as one it
    /// just made. The folder's row starts editing when it appears.
    var editingFolderRequest: BrowserFolderRuntimeAssignment?
    /// The last tab the window opened or stepped to, until its list takes it.
    var revealRequest: BrowserSidebarRevealRequest?
    @ObservationIgnored weak var sidebarSpaceAccess: BrowserSpaceAccessController?
    @ObservationIgnored private var collapsedFolders: [BrowserFolderRuntimeAssignment: BrowserSidebarFolderVisibility] =
        [:]
    /// The saved tabs whose delete control waits after the sidebar unloaded
    /// them, each with the hold that last began. They belong to the window,
    /// not to a row, which the sidebar can build anew as its tab unloads.
    private var deleteHolds: [UUID: UUID] = [:]
    /// The selection each Space's list in a customized side lends, while it
    /// shows, to the layout's pinned tabs in a bar or a rail, by Space.
    private var lentSelectionStages: [UUID: BrowserSidebarSelectionStage] = [:]

    // SwiftUI can evaluate a discarded root initializer while retaining the visible model.
    static func connected(to browser: BrowserStore) -> BrowserSidebarInteractionState {
        if let existing = browser.interactionObserver as? BrowserSidebarInteractionState { return existing }
        let interaction = BrowserSidebarInteractionState()
        browser.interactionObserver = interaction
        return interaction
    }

    /// A state no window's sidebar uses, for a sidebar drawn somewhere else
    /// over the window's own store, as the Space manager's cards are: what
    /// they register never reaches the window's sidebar.
    static func detached() -> BrowserSidebarInteractionState {
        BrowserSidebarInteractionState()
    }

    private init() {}

    // MARK: - Actions - Carrying

    /// The tab being carried: lifted in the sidebar, or dragged as the
    /// system drags it.
    var carriedTab: BrowserTabDragItem? {
        if let item = tabDragState.item { return item }
        guard let lift = sidebarReorderState.lift, case .tab(let item) = lift.item else { return nil }
        return item
    }

    /// Whether a tab is being carried.
    var carriesTab: Bool { carriedTab != nil }

    /// Whether a tab is being carried that is not one of `space`'s pins,
    /// which the pins make room for.
    func carriesTab(into space: SpaceModel) -> Bool {
        guard let tabID = carriedTab?.tabID else { return false }
        return !space.shownPins.contains { $0.id == tabID }
    }

    /// Whether a tab carried from elsewhere is aimed into `space`'s pins,
    /// which open a place for it only then.
    func aimsTab(into space: SpaceModel) -> Bool {
        carriesTab(into: space) && sidebarReorderState.aimsIntoPins(of: BrowserSpaceRuntimeAssignment(space: space))
    }

    // MARK: - Actions - Selection

    /// The selection `spaceID`'s list in a customized side moves between its
    /// rows and the layout's pinned tabs wherever the layout stands them, or
    /// nil while no such list shows. Reading it observes which list lends it.
    func lentSelectionStage(for spaceID: UUID) -> BrowserSidebarSelectionStage? {
        lentSelectionStages[spaceID]
    }

    /// Lends `stage`, the selection of `spaceID`'s list that now shows, to
    /// the layout's pinned tabs, in place of any list's before it.
    func lend(_ stage: BrowserSidebarSelectionStage, for spaceID: UUID) {
        guard lentSelectionStages[spaceID] !== stage else { return }
        lentSelectionStages[spaceID] = stage
    }

    /// Takes `stage` back from the pinned tabs as its list goes, unless a
    /// list that came in its place lent its own already.
    func takeBack(_ stage: BrowserSidebarSelectionStage, for spaceID: UUID) {
        guard lentSelectionStages[spaceID] === stage else { return }
        lentSelectionStages[spaceID] = nil
    }

    // MARK: - Actions - Paging

    /// Whether something in flight owns the horizontal axis, so the Space
    /// strip must not page under it.
    var ownsHorizontalAxis: Bool {
        Self.ownsHorizontalAxis(
            hasSidebarLift: sidebarReorderState.hasLiftInFlight,
            hasTabDrag: tabDragState.item != nil,
            hasFolderDrag: folderDragState.item != nil
        )
    }

    /// Whether something in flight owns the horizontal axis.
    ///
    /// Three sources, because a sidebar item can be picked up three ways and any
    /// of them is spoiled by the strip paging underneath it. The sidebar lift is
    /// named first and separately: it is the only one a touch shell ever raises,
    /// and reading the two pointer drag states alone left the pager live under
    /// every finger drag.
    static func ownsHorizontalAxis(
        hasSidebarLift: Bool,
        hasTabDrag: Bool,
        hasFolderDrag: Bool
    ) -> Bool {
        hasSidebarLift || hasTabDrag || hasFolderDrag
    }

    func cancel() {
        tabDragState.end()
        folderDragState.end()
        sidebarReorderState.cancel()
        tabPreview.dismiss()
    }

    func browserWillResetSession() {
        revealRequest = nil
        cancel()
        prune(keeping: [])
    }

    /// The tabs a collapsed folder keeps on screen belong to the window, not a
    /// disposable SwiftUI row. Separate boxes keep updates local to the affected folder.
    func collapsedFolderVisibility(for assignment: BrowserFolderRuntimeAssignment) -> BrowserSidebarFolderVisibility {
        if let existing = collapsedFolders[assignment] { return existing }
        let visibility = BrowserSidebarFolderVisibility()
        collapsedFolders[assignment] = visibility
        return visibility
    }

    func reconcileCollapsedFolder(
        _ assignment: BrowserFolderRuntimeAssignment, isExpanded: Bool, selectedTabID: UUID?,
        folderTabIDs: [UUID], residentFolderTabIDs: [UUID], loadedFolderTabIDs: [UUID]
    ) {
        let visibility = collapsedFolderVisibility(for: assignment)
        var next = visibility.state
        if visibility.wasExpanded != isExpanded {
            next.expansionDidChange(
                isExpanded: isExpanded, selectedTabID: selectedTabID, folderTabIDs: folderTabIDs,
                residentFolderTabIDs: residentFolderTabIDs)
        }
        next.selectionDidChange(isExpanded: isExpanded, selectedTabID: selectedTabID, folderTabIDs: folderTabIDs)
        next.residencyDidChange(
            isExpanded: isExpanded, selectedTabID: selectedTabID, residentFolderTabIDs: residentFolderTabIDs,
            loadedFolderTabIDs: loadedFolderTabIDs)
        visibility.wasExpanded = isExpanded
        if next != visibility.state { visibility.state = next }
    }

    /// Starts renaming the folder `folderID` of `space` where the sidebar draws
    /// it, as a group is named the moment it is made.
    func beginRenaming(folder folderID: UUID, in space: SpaceModel) {
        editingFolderRequest = BrowserFolderRuntimeAssignment(
            folderID: folderID, spaceID: space.id, profileID: space.profileID)
    }

    /// Takes the rows a closed folder keeps again, as though it closed now, as
    /// when it turns into a group or back and its new kind keeps other rows.
    func rekeepCollapsedFolder(
        _ assignment: BrowserFolderRuntimeAssignment, isExpanded: Bool, selectedTabID: UUID?,
        folderTabIDs: [UUID], residentFolderTabIDs: [UUID]
    ) {
        let visibility = collapsedFolderVisibility(for: assignment)
        var next = visibility.state
        next.expansionDidChange(
            isExpanded: isExpanded, selectedTabID: selectedTabID, folderTabIDs: folderTabIDs,
            residentFolderTabIDs: residentFolderTabIDs)
        if next != visibility.state { visibility.state = next }
    }

    /// Forgets the kept rows of folders none of `spaces` holds any longer.
    func pruneCollapsedFolders(keepingFoldersOf spaces: [SpaceModel]) {
        let kept = spaces.flatMap { space in
            space.folders.models.map {
                BrowserFolderRuntimeAssignment(folderID: $0.id, spaceID: space.id, profileID: space.profileID)
            }
        }
        prune(keeping: kept)
    }

    private func prune(keeping kept: [BrowserFolderRuntimeAssignment]) {
        let valid = Set(kept)
        for assignment in Array(collapsedFolders.keys) where !valid.contains(assignment) {
            let removed = collapsedFolders.removeValue(forKey: assignment)
            removed?.state = BrowserCollapsedFolderTabVisibilityState()
        }
    }

    // MARK: - Actions - Delete hold

    /// Whether the delete control of the saved tab `tabID` is held back.
    func holdsDelete(of tabID: UUID) -> Bool {
        deleteHolds[tabID] != nil
    }

    /// Holds back the delete control of the saved tab `tabID` for `duration`,
    /// so the second click or tap of a double one on unload never deletes it.
    func holdDelete(of tabID: UUID, for duration: Duration) {
        let hold = UUID()
        deleteHolds[tabID] = hold
        Task { [weak self] in
            try? await Task.sleep(for: duration)
            guard let self, self.deleteHolds[tabID] == hold else { return }
            self.deleteHolds[tabID] = nil
        }
    }

    func browserDidMoveTab(from source: BrowserTabRuntimeAssignment, to destination: BrowserSpaceRuntimeAssignment) {
        guard tabDragState.isDragging(source) else { return }
        tabDragState.relocate(to: destination)
    }
}

@Observable
@MainActor
final class BrowserSidebarFolderVisibility {
    var state = BrowserCollapsedFolderTabVisibilityState()
    @ObservationIgnored var wasExpanded: Bool?
}
