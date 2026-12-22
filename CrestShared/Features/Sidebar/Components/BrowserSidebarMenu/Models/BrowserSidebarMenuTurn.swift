import Foundation

/// One row the person chose from a sidebar menu, run by the core. The window
/// then does what only it can: prepares the pages of copies, follows a tab to
/// another Space, and performs the actions the core asks of the platform.
@MainActor
struct BrowserSidebarMenuTurn {
    // MARK: - Variables

    let host: BrowserSidebarMenuHost
    let choice: MenuChoice
    /// The selection the person chose the row over. A row that finishes after
    /// a page was asked leaves a newer selection alone.
    private let selectionRevision: Int

    var context: BrowserSidebarListContext { host.context }
    var browser: BrowserStore { context.browser }

    // MARK: - Initializers

    init(host: BrowserSidebarMenuHost, choice: MenuChoice) {
        self.host = host
        self.choice = choice
        selectionRevision = host.context.browser.tabMultiSelection.interactionRevision
    }

    // MARK: - Actions - Running

    /// Sends the choice, naming the tabs whose pages agreed to go when a
    /// closing row runs again. Answers whether the session changed.
    @discardableResult
    func run(agreedTabIDs: [UUID]? = nil) -> Bool {
        guard let space = browser.spaceModel(matching: host.assignment) else { return false }
        let sources = BrowserTabCopySources(space)
        let shownSpaceID = browser.selectedSpaceID
        guard
            let sent = browser.family.perform(
                ChooseMenuEntry(
                    choice: choice, context: commandContext(agreedTabIDs: agreedTabIDs), surface: host.surface),
                from: browser)
        else { return false }
        browser.prepareAcceptedCopies(
            sent.changes.compactMap(\.tabCopied).filter { $0.workspaceID == browser.family.workspaceID }, from: sources)
        if browser.selectedSpaceID != shownSpaceID { followToShownSpace() }
        for requested in sent.changes.compactMap(\.platformActionRequested) { requested.action.perform(on: self) }
        return sent.changed
    }

    private func commandContext(agreedTabIDs: [UUID]?) -> CommandContext {
        CommandContext(
            windowID: browser.windowID, pageID: nil, layoutDirection: host.direction, pageFacts: nil,
            selectionRevision: selectionRevision,
            folderTitles: NewFolderTitles(folder: BrowserStore.newFolderTitle, group: BrowserStore.newGroupTitle),
            agreedTabIDs: agreedTabIDs)
    }

    /// The core had the window follow what moved, so the tab it shows there
    /// opens in its new profile.
    private func followToShownSpace() {
        guard let space = browser.shownSpace, let tabID = browser.selectedTabID(in: space.id) else { return }
        browser.pendingMovedTabActivation = BrowserTabRuntimeAssignment(
            tabID: tabID, spaceID: space.id, profileID: space.profileID)
    }

    // MARK: - Actions - Selection

    /// The window's selection, unless the person changed it since `revision`.
    func selection(ifUnchangedSince revision: Int?) -> BrowserTabMultiSelection? {
        let selection = browser.tabMultiSelection
        return revision == nil || selection.interactionRevision == revision ? selection : nil
    }
}
