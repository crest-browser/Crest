import Foundation

/// The actions a window takes on the tabs and folders its sidebar selected.
/// Each is one intent whose rules the core owns: a caller asks `canSend` before
/// it offers one, and `send` shows the window what the core did. The menus'
/// rows run in the core instead, through `BrowserSidebarMenuTurn`.
extension BrowserStore {
    // MARK: - Actions - Batches

    /// Archives the selected open tabs.
    func closing(_ request: BrowserCapturedSelection) -> BrowserTabBatch {
        BrowserTabBatch(
            CloseTabs(
                workspaceID: family.workspaceID, windowID: windowID, spaceID: request.spaceID,
                selection: request.selection),
            reselection: .cleared, closesPages: true)
    }

    /// Deletes the selected tabs, saved and pinned ones included.
    func deleting(_ request: BrowserCapturedSelection) -> BrowserTabBatch {
        BrowserTabBatch(
            DeleteTabs(
                workspaceID: family.workspaceID, windowID: windowID, spaceID: request.spaceID,
                selection: request.selection),
            reselection: .cleared, closesPages: true)
    }

    /// Copies the selected tabs to the end of the open tabs.
    func duplicating(_ request: BrowserCapturedSelection) -> BrowserTabBatch {
        BrowserTabBatch(
            DuplicateTabs(
                workspaceID: family.workspaceID, windowID: windowID, spaceID: request.spaceID,
                selection: request.selection),
            reselection: .copies)
    }

    /// Keeps the selected tabs' pages loaded, or lets them unload.
    func keepingLoaded(_ request: BrowserCapturedSelection, _ keeps: Bool) -> BrowserTabBatch {
        BrowserTabBatch(
            KeepTabsLoaded(
                workspaceID: family.workspaceID, windowID: windowID, spaceID: request.spaceID,
                selection: request.selection,
                keeps: keeps),
            reselection: .items)
    }

    // MARK: - Actions - Sending

    /// Whether the core would accept the action now.
    func canSend(_ batch: BrowserTabBatch) -> Bool {
        family.canSend(batch.intent, from: self)
    }

    /// The rule that would refuse the action now, or nil when the core would take it.
    func refusal(of batch: BrowserTabBatch) -> Rejection? { family.refusal(of: batch.intent, from: self) }

    /// Sends the action, and then prepares the pages of the copies it made and
    /// selects what the action leaves selected. Throws the rule that refused it.
    func send(_ batch: BrowserTabBatch, for request: BrowserCapturedSelection) throws(Rejection) {
        let sources = spaceModel(matching: request.assignment).map(BrowserTabCopySources.init)
        let changes = try family.commit(batch.intent, from: self)
        let copies = changes.compactMap(\.tabCopied).filter { $0.workspaceID == family.workspaceID }
        if let sources { prepareAcceptedCopies(copies, from: sources) }
        batch.reselection.apply(tabMultiSelection, copies, request)
    }
}
