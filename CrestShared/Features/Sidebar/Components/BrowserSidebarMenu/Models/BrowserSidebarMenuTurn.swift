import Foundation

/// One row the person chose from a sidebar menu, run by the core. The window
/// then does what only it can: prepares the pages of copies and performs the
/// actions the core asks of the platform.
@MainActor
struct BrowserSidebarMenuTurn {
    // MARK: - Variables

    let host: BrowserSidebarMenuHost
    let choice: MenuChoice
    /// The selection the person chose the row over. A row that finishes after
    /// a page was asked leaves a newer selection alone.
    private let selectionRevision: Int
    /// The tabs whose pages agreed to go as the row went on, which the
    /// window's Undo names once they are archived.
    private(set) var dismissedTabIDs: [UUID] = []

    var context: BrowserSidebarListContext { host.context }
    var browser: BrowserStore { context.browser }

    // MARK: - Initializers

    init(host: BrowserSidebarMenuHost, choice: MenuChoice) {
        self.host = host
        self.choice = choice
        selectionRevision = host.context.browser.tabMultiSelection.interactionRevision
    }

    // MARK: - Actions - Running

    /// Sends the choice. Answers whether the session changed.
    @discardableResult
    func run() -> Bool {
        send(ChooseMenuEntry(choice: choice, context: commandContext, surface: host.surface))
    }

    /// Goes on with the row the core holds as `runID`, once every page of
    /// `tabIDs`, the tabs it closes, agreed to go. Answers whether the session
    /// changed.
    func continueRun(_ runID: UUID, dismissing tabIDs: [UUID]) -> Bool {
        var turn = self
        turn.dismissedTabIDs = tabIDs
        return turn.send(ContinueRun(runID: runID))
    }

    private func send(_ intent: some Intent) -> Bool {
        guard let space = browser.spaceModel(matching: host.assignment) else { return false }
        let sources = BrowserTabCopySources(space)
        guard let sent = browser.family.perform(intent, from: browser) else { return false }
        browser.prepareAcceptedCopies(
            sent.changes.compactMap(\.tabCopied).filter { $0.workspaceID == browser.family.workspaceID }, from: sources)
        for requested in sent.changes.compactMap(\.platformActionRequested) { requested.action.perform(on: self) }
        return sent.changed
    }

    private var commandContext: CommandContext {
        CommandContext(
            windowID: browser.windowID, pageID: nil, layoutDirection: host.direction, pageFacts: nil,
            selectionRevision: selectionRevision,
            folderTitles: NewFolderTitles(folder: BrowserStore.newFolderTitle, group: BrowserStore.newGroupTitle),
            fromKeys: false)
    }

    // MARK: - Actions - Selection

    /// Adds `item` to the window's selection, or starts picking with it where
    /// the sidebar picks by tapping.
    func addToSelection(_ item: BrowserSelectionItemID) {
        if host.picksByTapping {
            BrowserSidebarPicks.begin(with: item, in: browser)
        } else {
            browser.tabMultiSelection.add(item, units: BrowserSidebarSelection.itemUnits(in: browser))
        }
    }

    /// The window's selection, unless the person changed it since `revision`.
    func selection(ifUnchangedSince revision: Int?) -> BrowserTabMultiSelection? {
        let selection = browser.tabMultiSelection
        return revision == nil || selection.interactionRevision == revision ? selection : nil
    }
}
