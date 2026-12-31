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
        let selection = browser.tabMultiSelection
        let picks = item.firstSelectionID.flatMap { BrowserSidebarSelection.picks(for: $0, in: browser) }
        let carried = picks.map {
            SidebarSelection(
                picked: $0.map(\.row), anchor: selection.current.anchor, focus: selection.current.focus,
                isEngaged: true, rangeBase: nil)
        }
        guard
            let prepared = try? browser.core.query(
                PrepareSidebarLift(
                    workspaceID: browser.family.workspaceID, windowID: browser.windowID, spaceID: assignment.spaceID,
                    profileID: assignment.profileID, pressed: item.carried, picks: carried))
        else { return nil }
        if let next = prepared.afterRelease {
            selection.shake(pins: prepared.releasedPinIDs)
            selection.followLift(next)
        }
        guard let source = prepared.source else { return nil }
        selection.forgetPress()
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
