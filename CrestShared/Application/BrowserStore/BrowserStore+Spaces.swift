import Foundation

// MARK: - Spaces and Import

extension BrowserStore {
    /// Composition gives the app's one access controller every store whose
    /// workspace shows Spaces it may unlock, including private browsing. The
    /// core's own records refuse a locked Space whatever the views believe.
    func attachSpaceAccess(_ controller: BrowserSpaceAccessController) {
        controller.attach(self)
    }

    /// Adds a Space and shows it in this window, in a house's look, which the
    /// core gives it. Throws the rule that refused it, such as the Space limit.
    func addSpace() throws(Rejection) {
        try family.commit(
            CreateSpace(workspaceID: family.workspaceID, windowID: windowID, spaceID: UUID()), from: self)
    }

    /// Deletes a Space in two steps the core saves before each returns: the
    /// deletion begins, the platform erases the data of the profiles it
    /// erases and the Space's passwords, then the Space goes. A primary that
    /// leads Sub-Spaces hands its group to `newPrimaryID`, one of them, or to
    /// the first, which takes the group's passwords before the primary's are
    /// erased. A relaunch resumes a deletion that began, with the operation it
    /// recorded. Throws the rule the core applied or why erasing failed; the
    /// Space is then kept.
    func deleteSpace(
        _ id: UUID,
        newPrimaryID: UUID? = nil,
        dataDeleter: any BrowserSpaceDataDeleting
    ) async throws {
        guard spaceModel(id) != nil else {
            throw BrowserSpaceDeletionError.missingSpace
        }
        guard family.beginDeletingSpace(id) else {
            throw BrowserSpaceDeletionError.alreadyDeleting
        }
        defer { family.finishDeletingSpace(id) }

        let operationID = workspaceModel?.spaceDeletions.first(where: { $0.spaceID == id })?.id ?? UUID()
        try family.commit(
            BeginDeletingSpace(
                workspaceID: family.workspaceID, windowID: windowID, spaceID: id,
                operationID: operationID, newPrimaryID: newPrimaryID),
            from: self)
        guard let deletion = workspaceModel?.spaceDeletions.first(where: { $0.spaceID == id }) else {
            throw BrowserSpaceDeletionError.missingSpace
        }

        if let successorID = deletion.successorID {
            try await credentialVault.moveAll(from: id, to: successorID)
        }
        try await dataDeleter.deleteData(for: deletion)
        try await credentialVault.deleteAll(in: id)

        try family.commit(
            FinishDeletingSpace(
                workspaceID: family.workspaceID, windowID: windowID, spaceID: id,
                operationID: operationID),
            from: self)
    }

    func resumePendingSpaceDeletions(dataDeleter: any BrowserSpaceDataDeleting) async {
        var attempted: Set<UUID> = []
        while let intent = (workspaceModel?.spaceDeletions ?? []).first(where: {
            !attempted.contains($0.spaceID) && !family.isActivelyDeletingSpace($0.spaceID)
        }) {
            attempted.insert(intent.spaceID)
            do { try await deleteSpace(intent.spaceID, dataDeleter: dataDeleter) } catch {
                localSyncErrorDescription = String(
                    localized: "Space cleanup needs another attempt: \(error.localizedDescription)")
            }
        }
    }

    /// Adds `spaces`, as the core read them from a file, after this
    /// workspace's own. Throws the rule the core refused them with.
    func importSpaces(_ spaces: [SpaceState]) throws(Rejection) {
        guard !spaces.isEmpty else { return }
        try family.commit(
            ImportSpaces(workspaceID: family.workspaceID, windowID: windowID, spaces: spaces.map(\.seed)), from: self)
    }

    /// Imports the review setup holds for this workspace, as the person chose.
    /// Throws the rule that refused it.
    func importReviewedSpaces() throws(Rejection) {
        try family.commit(ImportReviewedSpaces(workspaceID: family.workspaceID, windowID: windowID), from: self)
    }

    /// The session importing the review setup holds would leave this
    /// workspace with. Throws the rule that would refuse it.
    func reviewedImportPreview() throws(Rejection) -> BrowserSessionPreview {
        try importPreview(ImportReviewedSpaces(workspaceID: family.workspaceID, windowID: windowID))
    }

    /// The session `intent` would leave this workspace with, wearing the
    /// images each tab would wear. Nothing changes. Throws the rule that
    /// would refuse the import.
    func importPreview(_ intent: some ImportWorkspace) throws(Rejection) -> BrowserSessionPreview {
        BrowserSessionPreview(importing: try core.query(ImportPreview(import: intent)), images: core.state.favicons)
    }

    func updateSpaceIdentity(
        _ spaceID: UUID,
        name: String,
        symbol: String,
        accent: SpaceAccent
    ) {
        sendSpaceSettings(
            SetSpaceIdentity(
                workspaceID: profileSettingsBrowser.family.workspaceID, spaceID: spaceID, name: name,
                symbol: symbol, accent: accent))
    }

    /// The core applies its branding rules to the look before it keeps it.
    func updateSpaceBranding(
        _ branding: SpaceBranding,
        in spaceID: UUID
    ) {
        sendSpaceSettings(
            SetSpaceBranding(
                workspaceID: profileSettingsBrowser.family.workspaceID, spaceID: spaceID,
                branding: branding))
    }

    func setDefaultSpace(_ spaceID: UUID) {
        sendSpaceSettings(
            SetDefaultSpace(workspaceID: profileSettingsBrowser.family.workspaceID, spaceID: spaceID))
    }

    /// Sets who may open a Space through the core, and answers the rule that
    /// refused it, such as the Space being locked, or nil once the core took
    /// it. A refusal is the caller's to show; it is no sync failure.
    @discardableResult
    func updateSpaceAccessPolicy(
        _ accessPolicy: SpaceAccessPolicy,
        in spaceID: UUID
    ) -> Rejection? {
        let owner = profileSettingsBrowser
        do throws(Rejection) {
            try owner.family.commit(
                SetSpaceAccess(workspaceID: owner.family.workspaceID, spaceID: spaceID, policy: accessPolicy),
                from: owner)
            return nil
        } catch {
            return error
        }
    }

    /// Sends an intent about a Space's settings to the workspace that owns
    /// the Space's profile: this one, or the one a borrowed workspace borrows
    /// its Space from. Answers whether the session changed.
    @discardableResult
    func sendSpaceSettings(_ intent: some Intent) -> Bool {
        let owner = profileSettingsBrowser
        return owner.family.send(intent, from: owner)
    }

    /// Sets a Space's browsing preferences through the core: when it cleans up
    /// current tabs, how it blocks content and how long it keeps what it
    /// browses, only when they differ from what the read model holds.
    func updateBrowsingPreferences(
        _ preferences: BrowsingPreferences,
        in spaceID: UUID
    ) {
        let owner = profileSettingsBrowser
        guard let current = owner.spaceModel(spaceID)?.settings.browsingPreferences else { return }
        guard
            preferences.currentTabCleanup != current.currentTabCleanup
                || preferences.contentBlocking != current.contentBlocking
                || preferences.dataRetention != current.dataRetention
        else { return }
        sendSpaceSettings(
            SetBrowsingPreferences(
                workspaceID: owner.family.workspaceID, spaceID: spaceID,
                currentTabCleanup: preferences.currentTabCleanup,
                contentBlocking: preferences.contentBlocking, dataRetention: preferences.dataRetention))
    }
}

// MARK: - Folders

extension BrowserStore {
    /// Whether the window shows `space`'s saved tabs: unfolded, or in a
    /// layout that stands the open tabs without the title that folds them.
    /// The Space manager's cards keep their titles in every layout, so there
    /// the fold alone says.
    func showsSavedTabs(in space: SpaceModel) -> Bool {
        if space.settings.isSavedTabsExpanded { return true }
        guard !showsSpaceManager, let layout = core.state.deviceLayout,
            let description = try? CrestCore.answer(DescribeLayout(layout: layout))
        else { return false }
        return !description.showsSpaceTitle
    }

    @discardableResult
    func setSavedTabsExpanded(
        _ isExpanded: Bool,
        in spaceID: UUID
    ) -> Bool {
        sendSpaceSettings(
            ExpandSavedTabs(
                workspaceID: profileSettingsBrowser.family.workspaceID, spaceID: spaceID,
                isExpanded: isExpanded))
    }

    @discardableResult
    func setSavedTabsExpanded(
        _ isExpanded: Bool,
        matching assignment: BrowserSpaceRuntimeAssignment
    ) -> Bool {
        guard spaceModel(matching: assignment) != nil else { return false }
        return setSavedTabsExpanded(isExpanded, in: assignment.spaceID)
    }

    @discardableResult
    func addFolder(
        title: String = BrowserStore.newFolderTitle,
        color: BrandColor = .folderDefault,
        parentID: UUID? = nil,
        in spaceID: UUID
    ) -> UUID? {
        let folderID = UUID()
        guard
            family.send(
                CreateFolder(
                    workspaceID: family.workspaceID, spaceID: spaceID, folderID: folderID,
                    placement: .saved, parentID: parentID, title: title, color: color,
                    symbol: FolderState.defaultSymbol,
                    tabIDs: [], leavesSplits: false, isGroup: false),
                from: self)
        else { return nil }
        return folderID
    }

    @discardableResult
    func addFolder(
        title: String = BrowserStore.newFolderTitle,
        color: BrandColor = .folderDefault,
        parentID: UUID? = nil,
        matching assignment: BrowserSpaceRuntimeAssignment
    ) -> UUID? {
        guard spaceModel(matching: assignment) != nil else { return nil }
        return addFolder(
            title: title,
            color: color,
            parentID: parentID,
            in: assignment.spaceID
        )
    }

    @discardableResult
    func renameFolder(_ folderID: UUID, in spaceID: UUID, title: String) -> Bool {
        guard renameSessionFolder(folderID, in: spaceID, title: title) else { return false }
        return true
    }

    @discardableResult
    func renameFolder(
        _ folderID: UUID,
        matching assignment: BrowserSpaceRuntimeAssignment,
        title: String
    ) -> Bool {
        guard let space = spaceModel(matching: assignment), space.folders.contains(folderID)
        else { return false }
        return renameFolder(folderID, in: assignment.spaceID, title: title)
    }

    @discardableResult
    func setFolderColor(
        _ folderID: UUID,
        in spaceID: UUID,
        color: BrandColor
    ) -> Bool {
        family.send(
            SetFolderColor(
                workspaceID: family.workspaceID, spaceID: spaceID, folderID: folderID,
                color: color),
            from: self)
    }

    @discardableResult
    func setFolderColor(
        _ folderID: UUID,
        matching assignment: BrowserSpaceRuntimeAssignment,
        color: BrandColor
    ) -> Bool {
        guard let space = spaceModel(matching: assignment), space.folders.contains(folderID)
        else { return false }
        return setFolderColor(
            folderID,
            in: assignment.spaceID,
            color: color
        )
    }

    @discardableResult
    func setFolderSymbol(
        _ folderID: UUID,
        in spaceID: UUID,
        symbol: String
    ) -> Bool {
        family.send(
            SetFolderSymbol(
                workspaceID: family.workspaceID, spaceID: spaceID, folderID: folderID,
                symbol: symbol),
            from: self)
    }

    @discardableResult
    func setFolderSymbol(
        _ folderID: UUID,
        matching assignment: BrowserSpaceRuntimeAssignment,
        symbol: String
    ) -> Bool {
        guard let space = spaceModel(matching: assignment), space.folders.contains(folderID)
        else { return false }
        return setFolderSymbol(
            folderID,
            in: assignment.spaceID,
            symbol: symbol
        )
    }

    @discardableResult
    func setFolderCollapsed(
        _ folderID: UUID,
        in spaceID: UUID,
        isCollapsed: Bool
    ) -> Bool {
        guard
            collapseSessionFolder(
                folderID,
                in: spaceID,
                isCollapsed: isCollapsed
            )
        else { return false }
        return true
    }

    @discardableResult
    func setFolderCollapsed(
        _ folderID: UUID,
        matching assignment: BrowserSpaceRuntimeAssignment,
        isCollapsed: Bool
    ) -> Bool {
        guard let space = spaceModel(matching: assignment), space.folders.contains(folderID)
        else { return false }
        return setFolderCollapsed(
            folderID,
            in: assignment.spaceID,
            isCollapsed: isCollapsed
        )
    }

    /// Opens every collapsed folder that holds `folderID`. A folder drawn on a
    /// collapsed folder's way to its kept tabs shows only that way, so a child
    /// made in it would stay hidden, and its title could never start editing,
    /// until the folders around it open.
    func expandFolders(around folderID: UUID, matching assignment: BrowserSpaceRuntimeAssignment) {
        guard let space = spaceModel(matching: assignment) else { return }
        var parentID = space.folders.model(folderID)?.parentID
        var visited: Set<UUID> = []
        while let id = parentID, visited.insert(id).inserted, let parent = space.folders.model(id) {
            if parent.isCollapsed { setFolderCollapsed(id, matching: assignment, isCollapsed: false) }
            parentID = parent.parentID
        }
    }

    /// Collapses every open folder of the Space, however deep, as the core's
    /// rule says; groups keep their state and every tab stays where it is.
    @discardableResult
    func collapseAllFolders(matching assignment: BrowserSpaceRuntimeAssignment) -> Bool {
        guard spaceModel(matching: assignment) != nil else { return false }
        return collapseAllSessionFolders(in: assignment.spaceID)
    }

    /// Whether the Space this window shows is unlocked and has a folder open
    /// to collapse, as the core's command rule says.
    func canCollapseShownSpaceFolders(accessController: BrowserSpaceAccessController) -> Bool {
        guard let space = shownSpace, !accessController.isLocked(space) else { return false }
        return allows(.collapseAllFolders)
    }

    /// Collapses every open folder of the Space this window shows, unless it
    /// is locked.
    @discardableResult
    func collapseShownSpaceFolders(accessController: BrowserSpaceAccessController) -> Bool {
        guard let space = shownSpace, !accessController.isLocked(space) else { return false }
        return collapseAllFolders(matching: BrowserSpaceRuntimeAssignment(space: space))
    }

    /// Deletes a folder and everything inside it, its tabs into the archive.
    @discardableResult
    func deleteFolderAndContents(_ folderID: UUID, matching assignment: BrowserSpaceRuntimeAssignment) -> Bool {
        guard !isDeleting(assignment.spaceID), let space = spaceModel(matching: assignment),
            space.folders.contains(folderID)
        else { return false }
        // Each page of the tabs the core would delete is asked whether it may
        // go before the core deletes them.
        let deleting = FolderDeletionTabs(workspaceID: family.workspaceID, spaceID: space.id, folderID: folderID)
        guard let tabIDs = try? core.query(deleting).tabIDs else { return false }
        let tabs = tabIDs.map {
            BrowserTabRuntimeAssignment(tabID: $0, spaceID: assignment.spaceID, profileID: assignment.profileID)
        }
        return performPageDismissal(of: tabs) { [weak self] in
            // A tab that joined or left the folder while its pages were asked
            // was not asked itself, so the folder stays as it is.
            guard let self, self.spaceModel(matching: assignment) != nil,
                Set((try? self.core.query(deleting).tabIDs) ?? []) == Set(tabIDs)
            else { return false }
            return self.family.send(
                DeleteFolderAndContents(
                    workspaceID: self.family.workspaceID, windowID: self.windowID, spaceID: assignment.spaceID,
                    folderID: folderID),
                from: self)
        }
    }

}
