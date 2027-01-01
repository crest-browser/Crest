using CrestCore.Contracts;

namespace CrestCore.Application;

/// Keeps each tab's back and forward history on disk, so the tab still goes
/// back and forward after a relaunch, in a file of its own (see
/// `TabHistoryFolder`). A history is written soon after it changes, when its
/// page goes, and when the core closes.
///
/// Only tabs of the persistent workspace keep one, open or in the Archive.
/// Private browsing and borrowed workspaces keep none. Whether a Space that
/// asks for authentication keeps one is the platform's rule
/// (`TabRules.SavesEverySpacesHistory`), and its files go when it locks.
internal sealed class TabHistories(TabHistoryFolder folder, Device device) {
    #region Types

    /// The history a page's tab last had written: which tab's, in which Space,
    /// and how far the page's history had come.
    private readonly record struct Written(Guid SpaceId, Guid TabId, int Revision);

    #endregion

    #region Static Variables

    /// How long changes gather before they are written, as long as the library's.
    public static readonly TimeSpan GatheringTime = TimeSpan.FromMilliseconds(500);

    #endregion

    #region Variables

    /// What each open page's tab has on disk.
    private readonly Dictionary<Guid, Written> written = [];

    private bool isGathering;

    /// The session the files were last held against.
    private SessionState? pruned;

    /// The Spaces last seen open.
    private readonly HashSet<Guid> opened = [];

    #endregion

    #region Actions - Following

    /// Has the files follow the pages: removes those whose tabs may keep none
    /// any more, and writes what changed once changes gathered for
    /// `GatheringTime`.
    internal void Follow(CoreTurn turn) {
        Prune();
        if (isGathering || !turn.Pages.All.Any(IsUnwritten)) return;
        isGathering = true;
        turn.App.After(GatheringTime, later => {
            isGathering = false;
            Save(later.Pages.All);
        });
    }

    /// Writes the history of every page of `pages` that changed since its tab's
    /// file was written.
    internal void Save(IEnumerable<Page> pages) {
        foreach (var page in pages.Where(IsUnwritten)) Write(page);
    }

    /// Waits for what was asked to be written; see `TabHistoryFolder.Finish`.
    internal bool Finish() => folder.Finish();

    /// Writes the history of `page`, which is going, unless its file has it.
    internal void Leave(Page page) {
        if (IsUnwritten(page)) Write(page);
        written.Remove(page.Id);
    }

    /// Writes what `closed` left its tab, with what its engine handed back. A
    /// page that closed before it showed anything leaves the file as it is.
    internal void Keep(KeptTabPages.ClosedPage closed) {
        if (closed.History.Shown is not null && Keeps(closed.WorkspaceId, closed.SpaceId, closed.TabId))
            Write(closed.SpaceId, closed.TabId, new(closed.History, closed.State));
    }

    /// Writes the history of the open `page` with `state`, what its engine
    /// needs to bring that history back.
    internal void Keep(Page page, byte[] state) {
        if (page.TabId is not { } tabId || page.History.Shown is not { } shown || !Keeps(page.WorkspaceId, page.SpaceId, tabId)) return;
        Write(page.SpaceId, tabId, new(page.History, new(page.Engine.Kind, new PageRestoreState(shown.Url, state))));
        Opened(page);
    }

    /// Writes `stored`, which the platform kept for `tabId` itself before the
    /// core did, unless the tab has a file already or may keep none now.
    internal void TakeOver(Guid spaceId, Guid tabId, StoredTabHistory stored) {
        if (folder.Tabs.Any(tab => tab.TabId == tabId) || device.PersistentWorkspace is not { } workspaceId || !Keeps(workspaceId, spaceId, tabId)) return;
        Write(spaceId, tabId, stored);
    }

    /// `page` opened with the history its tab's file or last page kept, so the
    /// file already has it.
    internal void Opened(Page page) {
        if (page.TabId is { } tabId) written[page.Id] = new(page.SpaceId, tabId, page.History.Revision);
    }

    private bool IsUnwritten(Page page) => page.TabId is { } tabId
        && (!written.TryGetValue(page.Id, out var last) || last != new Written(page.SpaceId, tabId, page.History.Revision))
        && Keeps(page.WorkspaceId, page.SpaceId, tabId) && page.History.Shown is not null;

    private void Write(Page page) {
        Write(page.SpaceId, page.TabId!.Value, new(page.History, State: null));
        Opened(page);
    }

    private void Write(Guid spaceId, Guid tabId, StoredTabHistory history) {
        if (history.Encode() is { } contents) folder.Write(spaceId, tabId, contents);
        else folder.Remove(tabId);
    }

    #endregion

    #region Actions - Reading

    /// What the file of `tabId`, a tab of `spaceId`, keeps, or null when it
    /// keeps nothing this build can read.
    internal StoredTabHistory? Read(Guid workspaceId, Guid spaceId, Guid tabId) =>
        Keeps(workspaceId, spaceId, tabId) ? StoredTabHistory.Decode(folder.Read(spaceId, tabId)) : null;

    /// What the file of the source `copied` names keeps, for its copy in the
    /// same Space `spaceId`, or null when the copy may keep none.
    internal StoredTabHistory? ReadSource(Guid spaceId, TabCopied copied) =>
        Keeps(copied.WorkspaceId, spaceId, copied.CopyTabId) ? StoredTabHistory.Decode(folder.Read(spaceId, copied.SourceTabId)) : null;

    #endregion

    #region Actions - Forgetting

    /// Removes the file of a tab that starts over.
    internal void Forget(Guid tabId) => folder.Remove(tabId);

    /// Removes the files of tabs that may keep none any more, once the
    /// persistent session changed. Until that session is open every file stays.
    internal void Prune() {
        ForgetLocked();
        if (Persistent() is not { } session || ReferenceEquals(session, pruned)) return;
        pruned = session;
        foreach (var space in folder.Tabs.GroupBy(tab => tab.SpaceId, tab => tab.TabId).ToArray()) {
            var keeping = Keeping(session, space.Key);
            foreach (var tabId in space.Where(tabId => !keeping.Contains(tabId))) folder.Remove(tabId);
        }
    }

    /// Removes the files of the Spaces that locked since they were last seen
    /// open, and of those that browse with their profiles.
    private void ForgetLocked() {
        if (Workspace() is not { } workspace) return;
        var session = workspace.Current;
        HashSet<Guid> locked = [];
        foreach (var space in session.Spaces) {
            if (!workspace.IsLocked(space)) opened.Add(space.Id);
            else if (opened.Remove(space.Id)) locked.Add(space.ProfileId);
        }
        if (locked.Count == 0) return;
        var forgotten = session.Spaces.Where(space => locked.Contains(space.ProfileId)).Select(space => space.Id).ToHashSet();
        foreach (var (_, tabId) in folder.Tabs.Where(tab => forgotten.Contains(tab.SpaceId)).ToArray()) folder.Remove(tabId);
        foreach (var page in written.Where(page => forgotten.Contains(page.Value.SpaceId)).Select(page => page.Key).ToArray())
            written.Remove(page);
    }

    #endregion

    #region Actions - Rules

    private NativeSessionAuthority? Workspace() =>
        device.PersistentWorkspace is { } workspaceId ? device.Attached(workspaceId) : null;

    private SessionState? Persistent() => Workspace()?.Current;

    private bool Keeps(Guid workspaceId, Guid spaceId, Guid tabId) =>
        workspaceId == device.PersistentWorkspace && Workspace() is { } workspace
        && workspace.Current.ViewedSpace(spaceId) is { } space && !workspace.IsLocked(space)
        && Keeping(workspace.Current, spaceId).Contains(tabId);

    /// The tabs of `spaceId` that may keep a file: those it shows or archived,
    /// unless the Space is being deleted, or it, or a Space that browses with
    /// its profile, asks for authentication and the platform's rule
    /// leaves those out.
    private HashSet<Guid> Keeping(SessionState session, Guid spaceId) {
        if (session.PendingDeletion(spaceId) is not null || session.ViewedSpace(spaceId) is not { } space
            || !device.Platform.Tabs.SavesEverySpacesHistory && session.Spaces.Any(other => other.ProfileId == space.ProfileId && other.Settings.RequiresAuthentication)) return [];
        return [.. space.Tabs.Select(tab => tab.Id), .. space.ArchivedTabs.Select(entry => entry.Tab.Id)];
    }

    #endregion
}
