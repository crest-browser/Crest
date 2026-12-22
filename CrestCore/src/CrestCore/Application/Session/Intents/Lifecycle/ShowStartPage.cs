using CrestCore.Application;
using CrestCore.Domain;

namespace CrestCore.Contracts;

/// Shows a Start Page in a Space: the window that asked shows the Space's first
/// open Start Page that no other window shows, or, when `OutsideSplits`, its
/// first such one in no split; when the Space has none, a new one, `TabId`,
/// opens after the tab the window shows there. A Start Page another window
/// shows stays that window's, so what is typed in one window never loads in
/// the other's page. A window returning to a Space asks for one outside splits, so it
/// never lands on half of a split. When `PlacesAsNewTab`, as for a new tab the
/// person asked for, a new Start Page goes where the app's preferences put a
/// new tab, as `OpenTab` places one, and, while they open new tabs in their
/// folder, a tab the window shows inside a folder has the Start Page in that
/// folder instead: the one it holds, or a new one, saved with a saved folder.
/// While new tabs open after the current tab, one the Space already has moves
/// there first, unless it is in a split. One in a folder new tabs don't open
/// in stays there, and a new one opens.
public sealed record ShowStartPage(Guid WorkspaceId, Guid WindowId, Guid SpaceId, Guid TabId, bool OutsideSplits,
    bool PlacesAsNewTab = false) : SessionIntent(WorkspaceId) {
    #region Actions - Session

    /// Shows the Space's first open Start Page no other window shows, outside
    /// splits when asked, or opens one after the tab the window shows there;
    /// for a new tab from a tab in a folder, the Start Page of that folder.
    /// Showing the one it has records its use, as showing a tab does.
    internal override SessionEdit? Edit(NativeSessionAuthority workspace, SessionTurn turn) {
        var space = workspace.Editable(turn.Basis, SpaceId);
        var followUp = new WindowFollowUp(workspace.IssuingWindow(WindowId));
        var edited = BrowserTabCollection.Restore(space);
        var shown = followUp.Window?.Tab(space.Id);
        var elsewhere = workspace.TabsShownElsewhere(WindowId, space.Id);
        var folder = PlacesAsNewTab && shown is { } shownId && workspace.NewTabsJoinFolder(turn.Basis)
            ? space.Tabs.FirstOrDefault(tab => tab.Id == shownId)?.FolderId : null;
        // A Start Page never leaves a folder to follow the shown tab, since a
        // folder it left empty would go.
        var followsShown = PlacesAsNewTab && workspace.PositionForNewTabs(turn.Basis).PlacesAfterCurrent;
        bool Reusable(TabState tab) => tab.IsStartPage && !elsewhere.Contains(tab.Id)
            && (!OutsideSplits || edited.SplitMembers(tab.Id).Count < SplitGroupState.MinimumMembers);
        var draft = folder is { } joined ? space.Tabs.FirstOrDefault(tab => Reusable(tab) && tab.FolderId == joined)
            : space.Tabs.FirstOrDefault(tab => Reusable(tab) && !tab.Placement.IsDurable
                && (!followsShown || tab.FolderId is null || tab.Id == shown));
        if (draft is null)
            return new OpenTab(WorkspaceId, WindowId, space.Id, TabId,
                new TabContent(Address: null, View: null, Title: null), TabPlacement.Current,
                AfterTabId: shown, Shows: true, PlacesAsNewTab ? TabOpening.NewTab : TabOpening.Beside).Edit(workspace, turn);
        var placed = followsShown && shown is { } current && current != draft.Id && draft.SplitGroupId is null
                ? Moved(edited, space, draft.Id, current, joinsFolder: folder is not null, turn.Now) : space;
        followUp.ShowTab(space.Id, draft.Id).ShowSpace(space.Id);
        var used = StoredSessionCodec.Date(StoredSessionCodec.Seconds(turn.Now));
        var tabs = placed.Tabs.Select(tab => tab.Id == draft.Id ? tab with { LastActivatedAt = used } : tab);
        return new(turn.Basis.Replacing(placed with { Tabs = [.. tabs] }),
            ReferenceEquals(placed, space) ? SyncStaging.TabUse : SyncStaging.Edit, followUp);
    }

    /// The Space once the Start Page `draft` sits where a new tab opened from
    /// `current` would, or `space` itself when it already does.
    private static SpaceState Moved(BrowserTabCollection edited, SpaceState space, Guid draft, Guid current, bool joinsFolder,
        DateTimeOffset now) {
        edited.MoveAfter(draft, current, now);
        if (joinsFolder) edited.JoinFolderOf(current, draft, now, savesInSavedFolder: true, followsOrigin: true);
        return edited.TabStates.Select(tab => (tab.Id, tab.FolderId)).SequenceEqual(space.Tabs.Select(tab => (tab.Id, tab.FolderId)))
            ? space : edited.Capture(space);
    }

    #endregion
}
