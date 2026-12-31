import Foundation

/// A window owns its picking mode. The core decides what each press,
/// range, sweep or drop picks in the Space the window shows.
@MainActor
enum BrowserSidebarPicks {
    // MARK: - Actions - Picking

    static func begin(with item: BrowserSelectionItemID? = nil, in browser: BrowserStore) {
        let selection = browser.tabMultiSelection
        selection.beginPicking()
        if let item { selection.pick(.pickSidebarRow(PickSidebarRow(row: item.row, toggles: false)), in: browser) }
    }

    static func press(_ item: BrowserSelectionItemID, in context: BrowserSidebarListContext) {
        guard context.isPicking, context.isCurrentAndUnlocked else { return }
        context.browser.tabMultiSelection.pick(
            .pickSidebarRow(PickSidebarRow(row: item.row, toggles: true)), in: context.browser)
    }

    static func pickRange(to item: BrowserSelectionItemID, in browser: BrowserStore) {
        let rows = BrowserSidebarSelection.itemUnits(in: browser)
        browser.tabMultiSelection.pick(
            .pickSidebarRange(PickSidebarRange(rows: rows, to: item.row, sweepStart: nil)), in: browser)
    }

    static func take(_ items: [BrowserSelectionItemID], in browser: BrowserStore) {
        browser.tabMultiSelection.pick(.pickLandedRows(PickLandedRows(items: items.map(\.row))), in: browser)
    }

    static func reconcile(units: [SelectableRow], in context: BrowserSidebarListContext) {
        let selection = context.browser.tabMultiSelection
        selection.reconcile(units: units)
        selection.pick(.includePickedContents(IncludePickedContents()), in: context.browser)
    }

    static func toggleOpenTabs(in context: BrowserSidebarListContext) {
        guard context.isPicking, context.isCurrentAndUnlocked else { return }
        context.browser.tabMultiSelection.pick(.toggleOpenTabPicks(ToggleOpenTabPicks()), in: context.browser)
    }

    // MARK: - Actions - Bar

    /// The title of the picks, and the rows that act on them, as the core
    /// answers them. The answer is a value, so reading it observes the
    /// session, the picks and the pages it was made from.
    static func bar(in context: BrowserSidebarListContext) -> SelectionBarAnswer? {
        let browser = context.browser
        _ = browser.sessionRevision
        _ = browser.windowModel?.pinnedRoom
        _ = context.pageAccess.residencyRevision()
        let picked = browser.tabMultiSelection.selectedItems
        return try? browser.core.query(
            SelectionBar(
                workspaceID: browser.family.workspaceID, windowID: browser.windowID, spaceID: context.space.id,
                tabIDs: picked.compactMap(\.tabID), folderIDs: picked.compactMap(\.folderID)))
    }
}

/// One drag down the circles. Each step starts from the same picks and
/// row order, so rows the finger leaves regain their original state.
@MainActor
struct BrowserSidebarPickSweep {
    // MARK: - Variables

    private let context: BrowserSidebarListContext
    private let assignment: BrowserSpaceRuntimeAssignment
    private let rows: [SelectableRow]
    private let start: CarryRowId
    private let base: SidebarSelection

    // MARK: - Initializers

    init?(from item: BrowserSelectionItemID, in context: BrowserSidebarListContext) {
        guard context.isPicking, context.isCurrentAndUnlocked else { return nil }
        let rows = BrowserSidebarSelection.itemUnits(in: context.browser)
        guard rows.contains(where: { $0.items.contains(item.row) }) else { return nil }
        self.context = context
        assignment = context.assignment
        self.rows = rows
        start = item.row
        base = context.browser.tabMultiSelection.current
    }

    // MARK: - Actions - Picking

    func reach(_ item: BrowserSelectionItemID) {
        guard context.isPicking, context.isCurrent(assignment) else { return }
        context.browser.tabMultiSelection.pick(
            .pickSidebarRange(PickSidebarRange(rows: rows, to: item.row, sweepStart: start)),
            in: context.browser, from: base)
    }
}
