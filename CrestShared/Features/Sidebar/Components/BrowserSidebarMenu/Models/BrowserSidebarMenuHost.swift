import SwiftUI

/// The surface that shows a sidebar menu: the list it acts through, what it
/// edits in place, and how it asks before a folder goes. It asks the core for
/// the rows and hands a chosen one back.
@MainActor
struct BrowserSidebarMenuHost {
    // MARK: - Variables

    let context: BrowserSidebarListContext
    /// The Space the row was drawn for, as it stood then, so a menu can never
    /// act for a profile that replaced it.
    let assignment: BrowserSpaceRuntimeAssignment
    let direction: InterfaceLayoutDirection
    /// The same capabilities the core reads to offer a row govern how the
    /// sidebar applies the resulting selection.
    let surface: SidebarMenuSurface
    let sidebarInteraction: BrowserSidebarInteractionState?
    let editing: BrowserSidebarMenuEditing
    /// Asks before a folder goes with what it holds.
    let confirmDeletion: (() -> Void)?

    // MARK: - Initializers

    init(
        context: BrowserSidebarListContext, assignment: BrowserSpaceRuntimeAssignment, layoutDirection: LayoutDirection,
        capabilities: BrowserInteractionCapabilities, sidebarInteraction: BrowserSidebarInteractionState?,
        editing: BrowserSidebarMenuEditing, confirmDeletion: (() -> Void)? = nil
    ) {
        self.context = context
        self.assignment = assignment
        direction = layoutDirection == .rightToLeft ? .rightToLeft : .leftToRight
        surface = SidebarMenuSurface(
            selectsItems: capabilities.allowsMultiSelection, picksByTapping: capabilities.picksByTapping,
            opensTabs: true, customizesLayout: true)
        self.sidebarInteraction = sidebarInteraction
        self.editing = editing
        self.confirmDeletion = confirmDeletion
    }

    // MARK: - Actions - Reading

    /// The menu of `subject`, or of the window's selection while it holds it.
    /// The core's answer is a value, so the menu observes the session, the
    /// window's room for pins and the pages it was made from.
    func rows(for subject: BrowserSidebarMenuSubject) -> [MenuRow] {
        let browser = context.browser
        _ = browser.sessionRevision
        _ = browser.windowModel?.pinnedRoom
        _ = context.pageAccess.residencyRevision()
        guard surface.selectsItems, browser.selectedSpaceID == assignment.spaceID,
            let item = subject.item, let picks = BrowserSidebarSelection.picks(for: item, in: browser)
        else { return subject.rows(on: self) }
        let selection = SelectionContextMenu(
            workspaceID: browser.family.workspaceID, windowID: browser.windowID, spaceID: assignment.spaceID,
            tabIDs: picks.compactMap(\.tabID), folderIDs: picks.compactMap(\.folderID), surface: surface)
        return (try? browser.core.query(selection).rows) ?? []
    }

    // MARK: - Actions - Choosing

    /// Runs the row the person chose, while the window shows the Space the
    /// menu was drawn for, or its rows act as though it did, unlocked.
    func choose(_ choice: MenuChoice) {
        guard context.isCurrent(assignment) else { return }
        BrowserSidebarMenuTurn(host: self, choice: choice).run()
    }
}
