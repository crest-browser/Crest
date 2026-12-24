import Foundation

// MARK: - Types

/// Open tabs of a Space that the core sent to the Archive together from a
/// window, by a clear or by archiving several of them, and remembers as `id`,
/// so the window can take that back and, where it has Redo, do it again.
struct BrowserTabsClearing {
    // MARK: - Variables

    let id: UUID
    let space: BrowserSpaceRuntimeAssignment
    /// What the notice that offers Undo says.
    let message: String
    /// What Edit › Undo and Redo call it: the title of the command or the
    /// menu's row that did it.
    let actionName: String
    /// Does it again in the window of the browser it is handed, which offers
    /// its own Undo, and answers whether the tabs went at once. An undo manager
    /// keeps this, so it holds what to archive and never the browser.
    let again: @MainActor (BrowserStore) -> Bool
}

/// The window's own Undo for tabs that went to the Archive together, which
/// takes that back through the core. A window without one leaves the tabs in
/// the Archive.
@MainActor
protocol BrowserTabsClearUndoing: AnyObject {
    /// Offers to take back `clearing`, which the core just made from this
    /// window.
    func offerUndo(of clearing: BrowserTabsClearing)
}
