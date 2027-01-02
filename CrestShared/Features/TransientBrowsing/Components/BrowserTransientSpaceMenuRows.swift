import SwiftUI

/// The Spaces a Peek or Quick Window may go to, as the core lists them: every
/// unlocked one that stays. What holds the page takes it to the one chosen,
/// since the page is its own.
struct BrowserTransientSpaceMenuRows: View {
    // MARK: - Variables

    let browser: BrowserStore
    let select: (BrowserSpaceRuntimeAssignment) -> Void

    /// The core's answer is a value, so the menu observes the session it was
    /// made from.
    var rows: [MenuRow] {
        _ = browser.sessionRevision
        return (try? browser.core.query(PeekDestinationMenu(workspaceID: browser.family.workspaceID)).rows) ?? []
    }

    // MARK: - Actions - Presentation

    var body: some View {
        CoreMenuRows(rows: rows) { choice in
            guard case .peekDestinationChoice(let destination) = choice,
                destination.workspaceID == browser.family.workspaceID
            else { return }
            let assignment = BrowserSpaceRuntimeAssignment(
                spaceID: destination.spaceID, profileID: destination.profileID)
            guard browser.spaceModel(matching: assignment)?.isLocked == false else { return }
            select(assignment)
        }
    }
}
