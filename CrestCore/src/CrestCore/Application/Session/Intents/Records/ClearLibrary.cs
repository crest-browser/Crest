using CrestCore.Application;

namespace CrestCore.Contracts;

/// Removes only reviewed records from the selected Library view. The view,
/// Space, profile and record timestamps must still agree at commit time.
/// A reviewed visit goes from whichever Space of the group holds it, and no
/// other visit to its address goes with it. A transfer still running and a
/// file on disk are never removal targets.
public sealed record ClearLibrary(Guid WorkspaceId, Guid SpaceId, UtilitySurface Surface, LibrarySelection Selection)
    : SessionIntent(WorkspaceId) {
    #region Actions - Session

    internal override void Commit(CrestApp app, ChangeFeed changes) {
        var workspace = app.Device.Workspace(WorkspaceId);
        var space = workspace.Editable(workspace.Current, SpaceId);
        if (space.ProfileId != Selection.ProfileId) return;
        if (Selection.History.Count > 0 || Selection.Archive.Count > 0) base.Commit(app, changes);
        if (Selection.Downloads.Count == 0 || !Surface.Includes(UtilitySurface.Downloads)) return;

        var records = Reviewed(Selection.Downloads);
        var removed = app.Downloads.Ledger.RemoveWhere(item => item.ProfileId == space.ProfileId && !item.Phase.IsLive
            && records.Contains((item.Id, item.CreatedAt.ToUnixTimeMilliseconds())));
        if (removed.Count == 0) return;
        var turn = new CoreTurn(app, changes);
        foreach (var item in removed) app.EngineDownloads.Remove(item.Id, turn);
        Downloads.Removed(removed, changes);
        app.ClosePreparations.DownloadsChanged(turn);
    }

    internal override SessionEdit? Edit(NativeSessionAuthority workspace, SessionTurn turn) {
        var space = workspace.Editable(turn.Basis, SpaceId);
        if (space.ProfileId != Selection.ProfileId) return null;
        var history = Surface.Includes(UtilitySurface.History) ? Reviewed(Selection.History) : [];
        var archive = Surface.Includes(UtilitySurface.Archive) ? Reviewed(Selection.Archive) : [];
        IReadOnlyList<SpaceState> members = history.Count > 0 ? workspace.GroupEditable(turn.Basis, SpaceId) : [space];
        var edits = new List<SpaceState>();
        foreach (var member in members) {
            var edited = member.WithoutHistory(entry => history.Contains((entry.Id, entry.LastVisitedAt.ToUnixTimeMilliseconds())));
            if (member.Id == SpaceId && archive.Count > 0) {
                var kept = member.ArchivedTabs.Where(tab => !archive.Contains((tab.Tab.Id, tab.ArchivedAt.ToUnixTimeMilliseconds()))).ToArray();
                if (kept.Length != member.ArchivedTabs.Count) edited = edited with { ArchivedTabs = kept };
            }
            if (!ReferenceEquals(edited, member)) edits.Add(edited);
        }
        return edits.Count == 0 ? null : new(turn.Basis.Replacing([.. edits]), SyncStaging.Deletion);
    }

    private static HashSet<(Guid, long)> Reviewed(IReadOnlyList<LibraryRecord> records) {
        HashSet<(Guid, long)> reviewed = [with(capacity: records.Count)];
        foreach (var record in records) reviewed.Add((record.Id, record.Date.ToUnixTimeMilliseconds()));
        return reviewed;
    }

    #endregion
}
