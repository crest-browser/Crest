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

    /// The core takes the pressed row and the visible picks. It can release
    /// mixed pins, lift an enclosing folder or split, or decline the lift.
    func lifting(
        _ item: BrowserSidebarReorderItem, from section: BrowserSidebarReorderSection
    ) -> (BrowserSidebarReorderItem, BrowserSidebarReorderSection, BrowserSidebarLiftPlan)? {
        let assignment = item.spaceAssignment
        let picks = item.firstSelectionID.flatMap { BrowserSidebarSelection.picks(for: $0, in: browser) }
        guard
            let prepared = try? browser.core.query(
                PrepareSidebarLift(
                    workspaceID: browser.family.workspaceID, windowID: browser.windowID, spaceID: assignment.spaceID,
                    profileID: assignment.profileID, pressed: item.carried, picks: picks?.map(\.row)))
        else { return nil }
        if !prepared.releasedPinIDs.isEmpty {
            browser.tabMultiSelection.releasePinnedTabs(
                prepared.releasedPinIDs, keeping: prepared.picks.members.map(\.id),
                units: BrowserSidebarSelection.itemUnits(in: browser))
        }
        guard let source = prepared.source else { return nil }
        let captured = picks == nil ? nil : BrowserCapturedSelection(assignment: assignment, selected: prepared.picks)
        let lifted = BrowserSidebarReorderItem(source.item, in: assignment, selection: captured)
        let plan = BrowserSidebarLiftPlan(
            source: source, prepared: prepared,
            selectionRevision: captured == nil ? nil : browser.tabMultiSelection.interactionRevision, browser: browser)
        return (lifted, lifted.id == item.id ? section : source.section.reorderSection, plan)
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
