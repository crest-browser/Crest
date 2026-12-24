import Foundation

/// A key the sidebar's selection takes while it has the keyboard, before any
/// command bound to it. Each key says which modifiers it takes and what it
/// does, so what the selection answers and what a control may show as its
/// own keys are read from one list.
@MainActor
struct BrowserTabSelectionKey {
    // MARK: - Types

    /// One press of a key, and what it acts on.
    struct Press {
        let browser: BrowserStore
        let spaceAccess: BrowserSpaceAccessController?
        let interaction: BrowserSidebarInteractionState
        let assignment: BrowserSpaceRuntimeAssignment?
        let units: [[BrowserSelectionItemID]]
        let modifiers: ShortcutModifiers
        let readsRightToLeft: Bool
        let activate: ((UUID) -> Void)?

        @MainActor var selection: BrowserTabMultiSelection { browser.tabMultiSelection }
    }

    // MARK: - Static Variables

    static let all = [
        BrowserTabSelectionKey(.special(.escape)) { press in
            press.interaction.sidebarReorderState.cancel()
            press.selection.clear()
            return true
        },
        BrowserTabSelectionKey(
            .character("a"), takes: { $0.contains(.command) },
            perform: { press in
                if press.modifiers.contains(.shift) {
                    press.selection.clear()
                } else {
                    press.selection.selectAll(units: press.units)
                }
                return true
            }),
        // Command-W goes on to Close Tab, which closes the selection while it
        // has the keyboard; see `BrowserCommandActions.closeTabOrWindow`.
        onSelection(.character("c")) { actions, request, _ in actions.copyLinks(request) },
        onSelection(.character("d")) { actions, request, browser in
            actions.perform(browser.duplicating(request), for: request)
        },
        onSelection(.special(.delete)) { actions, request, browser in
            actions.perform(browser.deleting(request), for: request)
        },
        BrowserTabSelectionKey(.special(.upArrow)) { $0.move(backwards: true) },
        BrowserTabSelectionKey(.special(.downArrow)) { $0.move(backwards: false) },
        // Pinned tabs stand side by side, the first one where reading starts.
        BrowserTabSelectionKey(.special(.leftArrow)) { $0.move(backwards: !$0.readsRightToLeft) },
        BrowserTabSelectionKey(.special(.rightArrow)) { $0.move(backwards: $0.readsRightToLeft) },
        BrowserTabSelectionKey(.special(.home)) { $0.move(backwards: true, toEdge: true) },
        BrowserTabSelectionKey(.special(.end)) { $0.move(backwards: false, toEdge: true) },
        BrowserTabSelectionKey(.special(.returnKey)) { $0.openFocusedItem() },
    ]

    // MARK: - Variables

    private let key: BrowserShortcutKey
    private let takes: (ShortcutModifiers) -> Bool
    /// Does what the key does, and answers whether there was anything to do.
    let perform: @MainActor (Press) -> Bool

    // MARK: - Initializers

    private init(
        _ key: BrowserShortcutKey, takes: @escaping (ShortcutModifiers) -> Bool = { _ in true },
        perform: @escaping @MainActor (Press) -> Bool
    ) {
        self.key = key
        self.takes = takes
        self.perform = perform
    }

    /// A key that does `action` to what the selection holds, with Command alone.
    private static func onSelection(
        _ key: BrowserShortcutKey,
        _ action: @escaping @MainActor (BrowserTabBatchActions, BrowserCapturedSelection, BrowserStore) -> Void
    ) -> BrowserTabSelectionKey {
        BrowserTabSelectionKey(
            key, takes: { $0 == .command },
            perform: { press in
                guard let spaceAccess = press.spaceAccess, let id = press.selection.focusedItem,
                    let request = BrowserSidebarSelection.capture(for: id, in: press.browser)
                else { return false }
                action(BrowserTabBatchActions(browser: press.browser, spaceAccess: spaceAccess), request, press.browser)
                return true
            })
    }

    // MARK: - Actions - Lookup

    /// The selection's key that `shortcut` presses, or nil for one it leaves
    /// to the commands.
    static func of(_ shortcut: BrowserShortcut) -> BrowserTabSelectionKey? {
        all.first { $0.key == shortcut.key && $0.takes(shortcut.modifiers) }
    }
}

extension BrowserTabSelectionKey.Press {
    // MARK: - Actions - Moving

    /// Moves to the row before or after the one in focus, or to the first or
    /// last with Command or `toEdge`, taking the rows between with Shift.
    @MainActor
    fileprivate func move(backwards: Bool, toEdge: Bool = false) -> Bool {
        guard !units.isEmpty else { return false }
        let current =
            units.firstIndex { $0.contains(selection.focusedItem ?? selection.anchorItem ?? units[0][0]) } ?? 0
        let edge = toEdge || modifiers.contains(.command)
        let shift = modifiers.contains(.shift)
        let index =
            edge ? (backwards ? 0 : units.count - 1) : min(max(current + (backwards ? -1 : 1), 0), units.count - 1)
        guard shift else {
            selection.selectForKeyboard(units[index][0], units: units)
            return true
        }
        selection.click(
            units[index][0], units: units, shift: true,
            activeItem: assignment.flatMap { browser.selectedTabID(in: $0.spaceID) }.map(BrowserSelectionItemID.tab),
            byKeys: true)
        return true
    }

    // MARK: - Actions - Opening

    /// Shows the tab in focus, or opens or closes the folder in focus.
    @MainActor
    fileprivate func openFocusedItem() -> Bool {
        guard let id = selection.focusedItem else { return false }
        if let tabID = id.tabID { activate?(tabID) }
        if let folderID = id.folderID, let space = browser.shownSpace, let folder = space.folders.model(folderID) {
            browser.setFolderCollapsed(
                folderID, matching: BrowserSpaceRuntimeAssignment(space: space), isCollapsed: !folder.isCollapsed)
        }
        return true
    }
}
