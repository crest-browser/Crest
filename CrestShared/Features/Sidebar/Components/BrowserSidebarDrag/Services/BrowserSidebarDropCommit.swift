import Foundation

// MARK: - Types

/// The rows the accepted drop produced in the sidebar.
struct BrowserSidebarDropReceipt {
    let assignment: BrowserSpaceRuntimeAssignment
    let rows: Set<BrowserSidebarReorderItemID>
}

/// Commits a sidebar drop as the core's drop intent for its target. Which
/// edit a drop makes, and every rule that refuses it, is the core's, locked
/// and departing Spaces included: this only names where the lift landed, and
/// shows the person a refusal's own words.
@MainActor
struct BrowserSidebarDropCommit {
    // MARK: - Variables

    let browser: BrowserStore

    // MARK: - Actions - Committing

    /// Drops `item`, lifted as `plan` holds it, on `target`, and resolves the
    /// accepted rows from the core's updated read model.
    @discardableResult
    func commit(
        _ target: BrowserSidebarReorderTarget, for item: BrowserSidebarReorderItem, plan: BrowserSidebarLiftPlan
    ) -> BrowserSidebarDropReceipt? {
        // The lift names its Space by profile too; a Space replaced under it
        // is not the one it was lifted from.
        let assignment = item.spaceAssignment
        guard let space = browser.spaceModel(assignment.spaceID), space.profileID == assignment.profileID,
            let drop = target.kind.drop(lifting: plan, in: space, from: browser)
        else { return nil }
        // Pinned Tabs with no room for the tabs the lift would pin there
        // shakes and takes none.
        if let insertion = target.kind.insertion, insertion.section.tabPlacement == .pinned,
            let receiving = browser.spaceModel(insertion.space.spaceID)
        {
            let pins = plan.selection.tabIDs.filter { receiving.shownTab($0)?.placement != .pinned }.count
            if browser.refusesPin(adding: pins, in: receiving) { return nil }
        }
        let intent = PlaceSidebarLift(
            workspaceID: browser.family.workspaceID, windowID: browser.windowID, spaceID: space.id,
            selection: plan.selection, destination: drop.landing)
        let sources = BrowserTabCopySources(space)
        let changes: [Change]
        do {
            changes = try browser.family.commit(intent, from: browser)
        } catch {
            browser.tabMultiSelection.message = error.placementExplanation
            return nil
        }
        let copies = changes.compactMap(\.tabCopied).filter { $0.workspaceID == browser.family.workspaceID }
        browser.prepareAcceptedCopies(copies, from: sources)
        // The window followed the lift when the core moved it to its Space.
        if let destination = drop.destination, browser.selectedSpaceID == destination.id {
            let destinationAssignment = BrowserSpaceRuntimeAssignment(
                spaceID: destination.id, profileID: destination.profileID)
            browser.pendingMovedTabActivation = browser.selectedTabID(in: destination.id).map {
                BrowserTabRuntimeAssignment(
                    tabID: $0, spaceID: destinationAssignment.spaceID, profileID: destinationAssignment.profileID)
            }
            if case .tab(let tab) = item, item.selection == nil {
                browser.interactionObserver?.browserDidMoveTab(from: tab.runtimeAssignment, to: destinationAssignment)
            }
        }
        if plan.selectionRevision == browser.tabMultiSelection.interactionRevision {
            reselect(after: drop, lifted: item, copies: copies)
        }
        let destination = drop.receivingSpace ?? drop.destination ?? space
        return BrowserSidebarDropReceipt(
            assignment: BrowserSpaceRuntimeAssignment(space: destination),
            rows: landedRows(for: item, drop: drop, in: destination, copies: copies)
        )
    }

    private func landedRows(
        for item: BrowserSidebarReorderItem, drop: BrowserSidebarDrop, in space: SpaceModel,
        copies: [TabCopied]
    ) -> Set<BrowserSidebarReorderItemID> {
        if case .sidebarTabCentre(let centre) = drop.landing,
            let folderID = space.shownTab(centre.tabID)?.folderID
        {
            return [.folder(folderID)]
        }
        let picks = item.rowPicks
        let roots =
            item.selection?.rootItems
            ?? (picks.folderIDs.map(BrowserSelectionItemID.folder) + picks.tabIDs.map(BrowserSelectionItemID.tab))
        let copied = Dictionary(uniqueKeysWithValues: copies.map { ($0.sourceTabID, $0.copyTabID) })
        return Set(
            roots.compactMap { root in
                if let folderID = root.folderID {
                    return space.folders.model(folderID).map { _ in .folder(folderID) }
                }
                guard let tabID = root.tabID, let tab = space.shownTab(copied[tabID] ?? tabID) else { return nil }
                return space.shownSplit(containing: tab.id).map(BrowserSidebarReorderItemID.splitGroup) ?? .tab(tab.id)
            })
    }

    /// A lifted selection stays selected where it landed, its copies in place
    /// of the tabs that stayed behind; one that left the Space is let go.
    private func reselect(
        after drop: BrowserSidebarDrop, lifted item: BrowserSidebarReorderItem,
        copies: [TabCopied]
    ) {
        guard let captured = item.selection else { return }
        let selection = browser.tabMultiSelection
        if drop.leavesSpace {
            selection.clear()
            return
        }
        let copied = Dictionary(uniqueKeysWithValues: copies.map { ($0.sourceTabID, $0.copyTabID) })
        selection.selectAll(
            units: captured.rootItems.map { root in
                guard case .tab(let id) = root, let copy = copied[id] else { return [root] }
                return [.tab(copy)]
            })
    }
}
