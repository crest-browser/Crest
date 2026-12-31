import Foundation

/// The menu rows the core runs over this window's sidebar selection, from a
/// menu or from the selection's keys, and what they leave of the selection.
extension BrowserStore {
    // MARK: - Actions - Choosing

    /// Runs the row `choice` on the Space `assignment` names, over the
    /// selection as it stands, and prepares the pages of the copies it made.
    /// Returns only replies for this menu. A row that closes tabs can go
    /// on later through the window once its pages answer. A row that
    /// put a Space in a group says once what other devices need.
    @discardableResult
    func choose(
        _ choice: MenuChoice, matching assignment: BrowserSpaceRuntimeAssignment,
        direction: InterfaceLayoutDirection = .leftToRight, surface: SidebarMenuSurface? = nil
    ) -> [MenuReply] {
        guard let space = spaceModel(matching: assignment) else { return [] }
        let context = CommandContext(
            windowID: windowID, pageID: nil, layoutDirection: direction, pageFacts: nil,
            selectionRevision: tabMultiSelection.interactionRevision,
            folderTitles: NewFolderTitles(folder: Self.newFolderTitle, group: Self.newGroupTitle),
            fromKeys: false)
        let subSpaces = spaceModels.filter(isSubSpace).count
        let changes = run(ChooseMenuEntry(choice: choice, context: context, surface: surface), in: space)
        if spaceModels.filter(isSubSpace).count > subSpaces { BrowserSpaceGroupUpdateNotice.showIfDue() }
        // A preview has no window performer to copy its prepared links.
        if !hasActionPerformer {
            for case .copyLinkURLs(let links) in changes.compactMap({ $0.platformActionRequested?.action }) {
                links.copy()
            }
        }
        return changes.compactMap { change in
            guard let answer = change.menuReplied, answer.windowID == windowID else { return nil }
            return answer.reply
        }
    }

    /// Asks the core to show a saved or pinned tab at its saved address,
    /// for the row's original Space and profile.
    func showSavedAddress(_ tabID: UUID, in assignment: BrowserSpaceRuntimeAssignment) {
        let choice = SavedAddressChoice(
            workspaceID: family.workspaceID, spaceID: assignment.spaceID, profileID: assignment.profileID, tabID: tabID)
        choose(.savedAddressChoice(choice), matching: assignment)
    }

    /// A choice that names its own source and needs no tab snapshot or sidebar selection.
    func chooseInWindow(_ choice: MenuChoice) {
        choose(choice, in: CommandContext(windowID: windowID, layoutDirection: .leftToRight, fromKeys: false))
    }

    /// Runs the menu bar's row `choice` where `context` says: in this window,
    /// or where no browser window has the keyboard.
    func choose(_ choice: MenuChoice, in context: CommandContext) {
        _ = run(ChooseMenuEntry(choice: choice, context: context, surface: nil), in: nil)
    }

    /// Runs `command` in this window through the core, behind what `inFront`
    /// says stands over its tab, on the page `pageID` names where it acts on
    /// one. `fromKeys` says a person pressed keys for it. Answers as
    /// `perform(_:in:)` does.
    func perform(
        _ command: BrowserCommand, on pageID: UUID? = nil, inFront: [CommandFront],
        direction: InterfaceLayoutDirection, fromKeys: Bool
    ) -> [PlatformAction] {
        perform(
            command,
            in: CommandContext(
                windowID: windowID, pageID: pageID, layoutDirection: direction, pageFacts: nil, inFront: inFront,
                fromKeys: fromKeys))
    }

    /// Runs `command` through the core where `context` says: in this window,
    /// or where no browser window has the keyboard, such as in a Quick Window.
    /// Answers what the core asked of the platform before this returned; one
    /// that closes tabs goes on later once their pages answered.
    @discardableResult
    func perform(_ command: BrowserCommand, in context: CommandContext) -> [PlatformAction] {
        guard context.windowID == windowID else {
            return run(PerformCommand(command: command, context: context), in: nil)
                .compactMap { $0.platformActionRequested?.action }
        }
        let shown = window
        let origin = selectedSpaceID
        let actions = run(PerformCommand(command: command, context: context), in: command.copiesTabs ? shownSpace : nil)
        if window != shown { showsAnew() }
        if selectedSpaceID != origin { followSpaceMove(from: origin, direction: command.spaceDirection) }
        return actions.compactMap { $0.platformActionRequested?.action }
    }

    /// Runs `intent`, a row or a command chosen in `space`, and prepares the
    /// pages of the copies it made there.
    private func run(_ intent: some Intent, in space: SpaceModel?) -> [Change] {
        let sources = space.map { BrowserTabCopySources($0) }
        guard let changes = family.perform(intent, from: self)?.changes else { return [] }
        if let sources {
            prepareAcceptedCopies(
                changes.compactMap(\.tabCopied).filter { $0.workspaceID == family.workspaceID }, from: sources)
        }
        return changes
    }

    /// Runs `action` of the selection's menu on `request`, as its key does.
    func perform(_ action: SelectionMenuAction, for request: BrowserCapturedSelection) {
        let choice = SelectionMenuChoice(
            workspaceID: family.workspaceID, spaceID: request.spaceID, selection: request.selection, action: action)
        choose(.selectionMenuChoice(choice), matching: request.assignment)
    }

    // MARK: - Actions - Following

    /// Follows what the core asks of this window's selection while it is open,
    /// at once or after the pages a row takes agreed to go. A selection the
    /// person changed meanwhile stays.
    func followSelectionActions() {
        core.follow(PlatformActionRequested.self, owner: self) { [weak self] requested in
            guard let self, let windowID = requested.windowID, isOpen(as: windowID) else { return }
            switch requested.action {
            case .clearSidebarSelection(let clearing):
                selection(ifUnchangedSince: clearing.expectedRevision)?.clear()
            case .reselectSidebarItems(let items):
                reselect(items)
            case .showRejectionNotice(let notice): explain(notice.rejection)
            default: break
            }
        }
    }

    /// Keeps what a row moved selected where it landed. Picking in a mode of
    /// its own is done once a row has moved its picks.
    private func reselect(_ items: ReselectSidebarItems) {
        guard let selection = selection(ifUnchangedSince: items.expectedRevision) else { return }
        guard !selection.isPicking else {
            selection.clear()
            return
        }
        let picks = items.tabIDs.map(BrowserSelectionItemID.tab) + items.folderIDs.map(BrowserSelectionItemID.folder)
        selection.reselect(picks)
    }

    /// The window's selection, unless the person changed it since `revision`.
    private func selection(ifUnchangedSince revision: Int?) -> BrowserTabMultiSelection? {
        revision == nil || tabMultiSelection.interactionRevision == revision ? tabMultiSelection : nil
    }

    /// Says in the selection's message why the core refused a row, unless the
    /// window's performer says it, and shakes
    /// pinned tabs that have no room for what it would pin. A save that failed
    /// once the pages had answered shows as any failed save does, and a link's
    /// refused route is announced on its own, wherever it came from.
    private func explain(_ rejection: Rejection) {
        if let failed = rejection.saveFailed {
            localSyncErrorDescription = CoreState.description(of: failed.reason)
        } else if rejection.linkRouteUnavailable == nil {
            if !hasActionPerformer { tabMultiSelection.message = rejection.placementExplanation }
            shakePins(refusing: rejection)
        }
    }
}
