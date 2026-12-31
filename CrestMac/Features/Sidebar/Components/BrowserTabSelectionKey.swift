import Foundation

/// Gives a key the core bound to the selection to the rows of this window.
/// The window keeps focus, cancels a lift and opens a row as a click would.
@MainActor
struct BrowserTabSelectionKey {
    // MARK: - Variables

    let browser: BrowserStore
    let interaction: BrowserSidebarInteractionState
    let assignment: BrowserSpaceRuntimeAssignment
    let activate: ((UUID) -> Void)?

    private var selection: BrowserTabMultiSelection { browser.tabMultiSelection }
    private var units: [[BrowserSelectionItemID]] { BrowserSidebarSelection.itemUnits(in: browser) }

    // MARK: - Actions - Lookup

    /// Menu hints and key presses read the same bindings.
    static func action(for shortcut: BrowserShortcut, in browser: BrowserStore) -> SidebarKeyAction? {
        let keys = shortcut.keys
        return browser.core.state.sidebarShortcuts.first { binding in
            binding.keys.key == keys.key && binding.keys.isSpecialKey == keys.isSpecialKey
                && binding.keys.modifiers == keys.modifiers.subtracting(binding.ignored)
        }?.action
    }
}

extension BrowserTabSelectionKey: SidebarKeyActionVisitor {
    // MARK: - Actions - Selection

    func clearSidebarPicks(_ value: ClearSidebarPicks) -> Bool {
        if value.cancelsDrag { interaction.sidebarReorderState.cancel() }
        selection.clear()
        return true
    }

    func pickAllSidebarRows(_ value: PickAllSidebarRows) -> Bool {
        selection.selectAll(units: units)
        return true
    }

    func moveSidebarFocus(_ value: MoveSidebarFocus) -> Bool {
        let rows = units
        guard !rows.isEmpty else { return false }
        selection.step(
            value.step, units: rows,
            activeItem: browser.selectedTabID(in: assignment.spaceID).map(BrowserSelectionItemID.tab))
        return true
    }

    func applySelectionMenuAction(_ value: ApplySelectionMenuAction) -> Bool {
        selection.reconcile(units: units)
        guard let id = selection.focusedItem, let request = BrowserSidebarSelection.capture(for: id, in: browser)
        else { return false }
        browser.perform(value.action, for: request)
        return true
    }

    func activateSidebarFocus(_ value: ActivateSidebarFocus) -> Bool {
        selection.reconcile(units: units)
        guard let id = selection.focusedItem else { return false }
        if let tabID = id.tabID { activate?(tabID) }
        if let folderID = id.folderID, let folder = browser.shownSpace?.folders.model(folderID) {
            browser.setFolderCollapsed(folderID, matching: assignment, isCollapsed: !folder.isCollapsed)
        }
        return true
    }
}
