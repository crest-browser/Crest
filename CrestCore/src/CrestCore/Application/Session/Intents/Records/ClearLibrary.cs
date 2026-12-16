using CrestCore.Application;

namespace CrestCore.Contracts;

/// Removes only reviewed records from the selected Library view. The view,
/// Space, profile and record timestamps must still agree at commit time.
/// A transfer still running and a file on disk are never removal targets.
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
        var ids = app.Downloads.Ledger.Items.Where(item => item.ProfileId == space.ProfileId && !item.Phase.IsLive
            && records.Contains((item.Id, item.CreatedAt.ToUnixTimeMilliseconds()))).Select(item => item.Id).ToArray();
        foreach (var id in ids) new RemoveDownload(id).Run(app, changes);
    }

    internal override SessionEdit? Edit(NativeSessionAuthority workspace, SessionTurn turn) {
        var space = workspace.Editable(turn.Basis, SpaceId);
        if (space.ProfileId != Selection.ProfileId) return null;
        var history = Reviewed(Selection.History);
        var archive = Reviewed(Selection.Archive);
        var addresses = new HashSet<string>(StringComparer.Ordinal);
        if (history.Count > 0 && Surface.Includes(UtilitySurface.History)) {
            foreach (var entry in turn.Basis.GroupHistory(space)) {
                if (history.Contains((entry.Id, entry.LastVisitedAt.ToUnixTimeMilliseconds()))) addresses.Add(entry.Url);
            }
        }

        IReadOnlyList<SpaceState> members = addresses.Count > 0 ? workspace.GroupEditable(turn.Basis, SpaceId) : [space];
        var edits = new List<SpaceState>();
        foreach (var member in members) {
            var edited = addresses.Count > 0 ? member.WithoutHistory(entry => addresses.Contains(entry.Url)) : member;
            if (member.Id == SpaceId && archive.Count > 0 && Surface.Includes(UtilitySurface.Archive)) {
                var kept = member.ArchivedTabs.Where(tab => !archive.Contains((tab.Tab.Id, tab.ArchivedAt.ToUnixTimeMilliseconds()))).ToArray();
                if (kept.Length != member.ArchivedTabs.Count) edited = edited with { ArchivedTabs = kept };
            }
            if (!ReferenceEquals(edited, member)) edits.Add(edited);
        }
        return edits.Count == 0 ? null : new(turn.Basis.Replacing([.. edits]), SyncStaging.Deletion);
    }

    private static HashSet<(Guid, long)> Reviewed(IReadOnlyList<LibraryRecord> records) =>
        records.Select(record => (record.Id, record.Date.ToUnixTimeMilliseconds())).ToHashSet();

    #endregion
}
