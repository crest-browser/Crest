using CrestCore.Application;
using CrestCore.Domain;

namespace CrestCore.Contracts;

/// Archives the open tabs of a Space and keeps its saved and pinned tabs. With
/// `KeepsShownTab`, the open tab the window that asked shows there stays too,
/// with the rest of its split. With `KeptTabId`, only that tab is exempt
/// from clearing, and the window shows it. Otherwise the window keeps the
/// tab it showed when it can, or shows the one its Space falls back to. The
/// workspace remembers the clear as `ClearId`, which `RestoreClearedTabs`
/// takes back. Refused with `NoCurrentTabs` when the Space has no open tab to
/// archive.
public sealed record ClearCurrentTabs(Guid WorkspaceId, Guid WindowId, Guid SpaceId, Guid ClearId,
    bool KeepsShownTab = false, Guid? KeptTabId = null)
    : SessionIntent(WorkspaceId) {
    #region Actions - Routing

    internal override void Commit(CrestApp app, ChangeFeed changes) =>
        CommitDismissing(app, changes, WindowId,
            workspace => Cleared(workspace.Editable(workspace.Current, SpaceId).Tabs,
                workspace.IssuingWindow(WindowId)?.Tab(SpaceId), KeepsShownTab, KeptTabId), new OfferClearUndo(SpaceId, ClearId));

    #endregion

    #region Actions - Session

    /// Archives the cleared tabs and remembers the Space and selection as
    /// they stood so Undo can put them back.
    internal override SessionEdit? Edit(NativeSessionAuthority workspace, SessionTurn turn) {
        var space = workspace.Editable(turn.Basis, SpaceId);
        var edited = BrowserTabCollection.Restore(space);
        var followUp = new WindowFollowUp(workspace.IssuingWindow(WindowId));
        var shown = followUp.Window?.Tab(space.Id);
        var open = Cleared(edited.TabStates, shown, KeepsShownTab, KeptTabId);
        if (open.Length == 0) throw new Rejected(new NoCurrentTabs(space.Id));
        var selected = edited.DismissTabs(open, KeptTabId ?? shown, null, turn.Now, ArchiveReason.Closed, ensureSelection: true);
        edited.PruneSplitMetadata();
        followUp.ShowTab(space.Id, selected);
        return new(turn.Basis.Replacing(edited.Capture(space)), SyncStaging.Creation, followUp,
            Clears: new(ClearId, space, open.ToHashSet(), shown));
    }

    /// The open tabs of `tabs` clearing archives, in order: every one, or
    /// except for `keptTabId` or, with `keepsShownTab`, the shown tab and its
    /// split. The commit and the `ClearedTabs` query read it here, and a window's
    /// `ShownCards.CanClearOthers` reads `Clearing` too, so none of them can
    /// disagree.
    internal static Guid[] Cleared(IReadOnlyList<TabState> tabs, Guid? shown, bool keepsShownTab, Guid? keptTabId) =>
        [.. Clearing(tabs, shown, keepsShownTab, keptTabId)];

    /// Whether Clear Other Tabs, offered in `space` while a window shows
    /// `shown` there, has a tab to archive: the Space's open tabs list a tab
    /// to offer it beside, and clearing them keeping the shown tab takes one
    /// away. A Start Page counts among the tabs it takes, as it does when it
    /// clears, but lists no row of its own.
    internal static bool ClearsOthers(SpaceState space, Guid shown) =>
        space.Sidebar.Lists.Any(list => list.FolderId is null && list.Section == TabPlacement.Current && list.TabCount > 0)
        && Clearing(space.Tabs, shown, keepsShownTab: true).Any();

    /// The open tabs of `tabs` clearing archives, as `Cleared` lists them,
    /// read one at a time so a caller that asks whether there is one stops at
    /// the first.
    private static IEnumerable<Guid> Clearing(IReadOnlyList<TabState> tabs, Guid? shown, bool keepsShownTab, Guid? keptTabId = null) {
        var (first, last) = Kept(tabs, shown, keepsShownTab, keptTabId);
        for (int at = 0; at < tabs.Count; at++)
            if (!tabs[at].Placement.IsDurable && (at < first || at > last)) yield return tabs[at].Id;
    }

    /// The range a clear keeps: the chosen tab alone, the shown tab and its
    /// split as a restored Space repairs it, or no tabs at (-1, -1).
    private static (int First, int Last) Kept(IReadOnlyList<TabState> tabs, Guid? shown, bool keepsShownTab, Guid? keptTabId) {
        int index = -1;
        if ((keptTabId ?? (keepsShownTab ? shown : null)) is { } id)
            for (int at = 0; at < tabs.Count && index < 0; at++)
                if (tabs[at].Id == id) index = at;
        if (keptTabId is { } chosen)
            return index >= 0 ? (index, index) : throw new Rejected(new UnknownTab(chosen));
        if (index < 0) return (-1, -1);
        // Repair only ever takes a tab out of its split, so a tab in none keeps itself alone.
        if (tabs[index].SplitGroupId is null) return (index, index);
        var groups = SplitMember.Repair([.. tabs.Select(tab => new SplitMember(tab.SplitGroupId, tab.Placement, tab.FolderId))]);
        return BrowserTabCollection.SplitRun(groups, index, group => group);
    }

    #endregion
}
