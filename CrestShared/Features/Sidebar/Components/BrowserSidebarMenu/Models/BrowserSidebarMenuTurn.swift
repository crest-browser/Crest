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

    /// Goes on with the row the core holds as `runID`, once every page it
    /// closes agreed to go. Answers whether the session changed.
    func continueRun(_ runID: UUID) -> Bool { send(ContinueRun(runID: runID)) }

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

    /// The window's selection, unless the person changed it since `revision`.
    func selection(ifUnchangedSince revision: Int?) -> BrowserTabMultiSelection? {
        let selection = browser.tabMultiSelection
        return revision == nil || selection.interactionRevision == revision ? selection : nil
    }
}
