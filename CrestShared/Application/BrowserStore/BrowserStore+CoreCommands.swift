import Foundation

// Store commands use the owned core session: they send intent and name this
// window, which the core's device moves when the command commits.
extension BrowserStore {
    /// The name a new folder takes, in the app's language.
    static var newFolderTitle: String { String(localized: "New Folder") }

    /// The name a new group takes, in the app's language.
    static var newGroupTitle: String { String(localized: "New Group") }

    /// Turns a folder into a group, or a group back into a folder, and answers
    /// whether the core accepted it.
    @discardableResult
    func setSessionFolderGroup(_ folderID: UUID, in spaceID: UUID, isGroup: Bool) -> Bool {
        family.send(setFolderGroup(folderID, in: spaceID, isGroup: isGroup), from: self)
    }

    /// Whether the core would turn the folder into a group, or back.
    func canSetSessionFolderGroup(_ folderID: UUID, in spaceID: UUID, isGroup: Bool) -> Bool {
        family.canSend(setFolderGroup(folderID, in: spaceID, isGroup: isGroup), from: self)
    }

    private func setFolderGroup(_ folderID: UUID, in spaceID: UUID, isGroup: Bool) -> SetFolderGroup {
        SetFolderGroup(workspaceID: family.workspaceID, spaceID: spaceID, folderID: folderID, isGroup: isGroup)
    }

    /// Files the Space's loose open tabs into a Group for each of Tidy's
    /// `topics`, in one edit. Throws the rule that refused it, such as a tab
    /// that moved while the topics were found.
    func tidySessionTabs(into topics: [TidyTopic], in spaceID: UUID) throws(Rejection) {
        _ = try family.commit(TidyTabs(workspaceID: family.workspaceID, spaceID: spaceID, topics: topics), from: self)
    }

    /// Keeps a Quick Window's or Peek's page as a new tab of `spaceID` at the
    /// address the page shows, which this window then shows, and answers the
    /// core's promotion: the tab's identity and whether the tab may take the
    /// live page. Nil when a rule refused it, such as a locked Space or a page
    /// already kept.
    func promoteTransientPage(_ page: CorePage, into spaceID: UUID) -> TransientPagePromoted? {
        let promotion = PromoteTransientPage(
            workspaceID: family.workspaceID, windowID: windowID, pageID: page.id, spaceID: spaceID,
            placement: .current)
        return family.perform(promotion, from: self)?.changes.compactMap(\.transientPagePromoted).first {
            $0.pageID == page.id
        }
    }

    /// Opens a tab showing `content` in `placement`'s section and answers its
    /// identity, or nil when the core refused it. The core places a tab
    /// opened from `origin` after it and outside its split, or, when
    /// `placesAsNewTab`, where the app's preferences put a new tab: at the top
    /// or bottom of the open tabs, or at the end of the folder `origin` sits
    /// in, a saved one too when `savesInSavedFolder`; it resolves its address
    /// and names a page it was given no title for.
    @discardableResult
    func openSessionTab(
        _ content: TabContent, in spaceID: UUID, placement: TabPlacement = .current,
        insertingAfter origin: UUID? = nil, shouldSelect: Bool = true, placesAsNewTab: Bool = false,
        savesInSavedFolder: Bool = false
    ) -> UUID? {
        let id = UUID()
        let opening = OpenTab(
            workspaceID: family.workspaceID, windowID: windowID, spaceID: spaceID, tabID: id,
            content: content, placement: placement, afterTabID: origin, shows: shouldSelect,
            placesAsNewTab: placesAsNewTab, savesInSavedFolder: savesInSavedFolder)
        return family.perform(opening, from: self) == nil ? nil : id
    }

    /// Closes a tab the way its section closes one: the core archives an open
    /// tab and puts a saved or pinned tab's page away. A window that showed it
    /// returns to the tab it showed before, which the core's device chooses.
    @discardableResult
    func closeSessionTab(_ id: UUID, in spaceID: UUID) -> Bool {
        family.perform(
            CloseTab(
                workspaceID: family.workspaceID, windowID: windowID, spaceID: spaceID,
                tabID: id, returnTabID: nil),
            from: self) != nil
    }

    /// Whether closing `id` leaves only its window to close: the core keeps
    /// the Start Page that is its Space's only tab.
    func closingLeavesOnlyTheWindow(_ id: UUID, in spaceID: UUID) -> Bool {
        let closing = CloseTab(
            workspaceID: family.workspaceID, windowID: windowID, spaceID: spaceID, tabID: id, returnTabID: nil)
        return family.refusal(of: closing, from: self)?.lastStartPage != nil
    }

    /// Takes back `clearing`: the core opens the tabs it archived again where
    /// they stood, and this window shows its Space on the tab it showed then.
    /// Throws the rule that refused it, such as `ClearedTabsGone` once nothing
    /// is left to bring back.
    func restoreClearedTabs(_ clearing: BrowserTabsClearing) throws(Rejection) {
        try family.commit(
            RestoreClearedTabs(
                workspaceID: family.workspaceID, windowID: windowID, spaceID: clearing.space.spaceID,
                clearID: clearing.id),
            from: self)
    }
}
