import Foundation

// MARK: - Types

/// The rows the accepted drop produced in the sidebar.
struct BrowserSidebarDropReceipt {
    let assignment: BrowserSpaceRuntimeAssignment
    let rows: Set<BrowserSidebarReorderItemID>
}

/// Hands the core its measured destination and keeps the images of the
/// copies it made. The receipt names the new rows and which roots stay picked.
@MainActor
struct BrowserSidebarDropCommit {
    // MARK: - Variables

    let browser: BrowserStore

    // MARK: - Actions - Committing

    @discardableResult
    func commit(_ drop: BrowserSidebarReorderDrop) -> BrowserSidebarDropReceipt? {
        let assignment = drop.item.spaceAssignment
        guard let space = browser.spaceModel(assignment.spaceID), space.profileID == assignment.profileID
        else { return nil }
        let workspaceID = browser.family.workspaceID
        let intent = PlaceSidebarLift(
            workspaceID: workspaceID, windowID: browser.windowID, spaceID: space.id, selection: drop.plan.selection,
            destination: drop.place, source: drop.plan.source)
        let sources = BrowserTabCopySources(space)
        let changes: [Change]
        do {
            changes = try browser.family.commit(intent, from: browser)
        } catch {
            browser.tabMultiSelection.message = error.placementExplanation
            browser.shakePins(refusing: error, in: browser.spaceModel(drop.destinationSpaceID))
            return nil
        }
        browser.prepareAcceptedCopies(
            changes.compactMap(\.tabCopied).filter { $0.workspaceID == workspaceID }, from: sources)
        guard
            let placed = changes.compactMap(\.sidebarLiftPlaced).first(where: {
                $0.workspaceID == workspaceID && $0.windowID == browser.windowID
            })
        else { return nil }
        let selection = browser.tabMultiSelection
        if drop.plan.selectionRevision == selection.interactionRevision {
            let picks = placed.picks.map(BrowserSelectionItemID.init)
            if picks.isEmpty {
                selection.clear()
            } else if selection.isPicking {
                BrowserSidebarPicks.take(picks, in: browser)
            } else {
                selection.reselect(picks)
            }
        }
        return BrowserSidebarDropReceipt(
            assignment: BrowserSpaceRuntimeAssignment(spaceID: placed.spaceID, profileID: placed.profileID),
            rows: Set(placed.rows.map(BrowserSidebarReorderItemID.init)))
    }
}
