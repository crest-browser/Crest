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
        let spaceID = item.spaceAssignment.spaceID
        guard let selection = item.selection?.selection ?? item.rowSelection(from: prepared.picks) else { return nil }
        return BrowserSidebarLiftPlan(
            selection: selection, targets: prepared.targets,
            refusals: BrowserSidebarDropRefusals(browser: browser, spaceID: spaceID),
            selectionRevision: browser.tabMultiSelection.interactionRevision)
    }

    // MARK: - Actions - Dropping

    /// Commits a released lift as the core's drop intent for where it landed.
    @discardableResult
    func commit(_ drop: BrowserSidebarReorderDrop) -> BrowserSidebarDropReceipt? {
        guard let plan = drop.plan,
            let receipt = BrowserSidebarDropCommit(browser: browser).commit(drop.target, for: drop.item, plan: plan)
        else { return nil }

        // A swipe takes the window along with the tab. A list drop alone
        // keeps the previous selection, as it should in the Space manager.
        if drop.pagedSpace == receipt.assignment, case .tab(let tab) = drop.item,
            let space = browser.spaceModel(matching: receipt.assignment), space.tabs.contains(tab.tabID)
        {
            let moved = BrowserTabRuntimeAssignment(tabID: tab.tabID, in: receipt.assignment)
            if browser.shownTabAssignment != moved {
                _ = browser.activateSessionTab(tab.tabID, in: space.id)
            }
            if browser.shownTabAssignment == moved { browser.pendingMovedTabActivation = moved }
        }
        return receipt
    }
}
