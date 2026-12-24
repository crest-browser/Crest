import Foundation

/// One action on the tabs and folders a window's sidebar selected: the intent
/// the window sends the core, and what the window does once the core accepts
/// it. `BrowserStore` makes one for each action; see `BrowserStore+TabBatch`.
struct BrowserTabBatch {
    // MARK: - Variables

    let intent: any SessionIntent
    /// What the window's multi-selection holds once the action is done.
    let reselection: BrowserTabReselection
    /// Whether the action closes the selected tabs' pages, which may first
    /// ask the person to leave them.
    let closesPages: Bool
    /// What the window offers to take back once the core accepts the action,
    /// or nil for an action it has no Undo for.
    let undo: BrowserTabsClearing?

    // MARK: - Initializers

    init(
        _ intent: any SessionIntent, reselection: BrowserTabReselection, closesPages: Bool = false,
        undo: BrowserTabsClearing? = nil
    ) {
        self.intent = intent
        self.reselection = reselection
        self.closesPages = closesPages
        self.undo = undo
    }
}
