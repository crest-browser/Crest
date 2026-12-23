import Foundation

/// Shared drag state and the collaborators authorized to commit its result.
@MainActor
struct BrowserSidebarReorderContext {
    // MARK: - Variables

    let state: BrowserSidebarReorderState
    let browser: BrowserStore
    let spaceAccess: BrowserSpaceAccessController

    // MARK: - Initializers

    init(browser: BrowserStore, spaceAccess: BrowserSpaceAccessController, state: BrowserSidebarReorderState) {
        self.state = state
        self.browser = browser
        self.spaceAccess = spaceAccess
    }

    // MARK: - Actions - Lifting

    /// What lifting `item` carries, as the core reads a sidebar selection, and
    /// where the core would let it land, asked once as the lift begins: the
    /// window's selection when the item carries one, and otherwise the row
    /// alone — a tab, every member of a split, or a folder with all it holds.
    func prepare(
        _ item: BrowserSidebarReorderItem, carrying picks: [BrowserSelectionItemID]? = nil
    ) -> PreparedSidebarLift? {
        let assignment = item.spaceAssignment
        let roots = picks.map { ($0.compactMap(\.tabID), $0.compactMap(\.folderID)) } ?? item.rowPicks
        return try? browser.core.query(
            PrepareSidebarLift(
                workspaceID: browser.family.workspaceID, windowID: browser.windowID, spaceID: assignment.spaceID,
                pressedRowID: item.id.rowID, tabIDs: roots.0, folderIDs: roots.1))
    }

    func plan(for item: BrowserSidebarReorderItem) -> BrowserSidebarLiftPlan? {
        guard let prepared = prepare(item) else { return nil }
        return plan(for: item, prepared: prepared)
    }

    func plan(for item: BrowserSidebarReorderItem, prepared: PreparedSidebarLift) -> BrowserSidebarLiftPlan? {
        guard let selection = item.selection?.selection ?? item.rowSelection(from: prepared.picks) else { return nil }
        return BrowserSidebarLiftPlan(
            selection: selection, targets: prepared.targets,
            selectionRevision: browser.tabMultiSelection.interactionRevision, browser: browser)
    }

    // MARK: - Actions - Dropping

    /// Commits a released lift as the core's drop intent for where it landed.
    @discardableResult
    func commit(_ drop: BrowserSidebarReorderDrop) -> BrowserSidebarDropReceipt? {
        BrowserSidebarDropCommit(browser: browser).commit(drop)
    }

    /// Shakes the pinned tabs that have no room for the lift released over
    /// them, which the core refused as it aimed there.
    func shakeFullPins() {
        guard let landing = state.picture.resolvedTarget?.insertion else { return }
        browser.shakePins(refusing: state.picture.carry?.refusal, in: browser.spaceModel(landing.spaceID))
    }
}
