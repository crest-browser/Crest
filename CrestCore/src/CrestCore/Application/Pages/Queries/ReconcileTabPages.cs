using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

public sealed record TabPageReconciliation(IReadOnlyList<Guid> Release, IReadOnlyList<Guid> Archive,
    IReadOnlyList<TabPageAssignment> DiscardCopies, TabHistoryMembership? History);

public sealed record ProfileTabHistory(Guid ProfileId, IReadOnlyList<Guid> TabIds);
public sealed record TabHistoryMembership(long Revision, IReadOnlyList<ProfileTabHistory> Profiles);

#endregion

/// Which native views and pending copies still belong to their tabs. A host
/// with a disk archive sends the last history revision it applied, starting
/// at zero. The full membership crosses the bridge only when it changes.
public sealed record ReconcileTabPages(Guid WorkspaceId, IReadOnlyList<TabPageAssignment> Residents,
    IReadOnlyList<TabPageAssignment> Copies, long? HistoryRevision) : Query<TabPageReconciliation> {
    #region Actions - Answering

    internal override TabPageReconciliation Answer(CrestApp app) {
        var workspace = app.Device.Attached(WorkspaceId);
        if (workspace is null)
            return new([.. Residents.Select(page => page.TabId)], [], Copies, null);
        var session = workspace.Current;
        List<Guid> release = [];
        List<Guid> archive = [];
        foreach (var group in Residents.GroupBy(page => page.SpaceId)) {
            var space = session.ViewedSpace(group.Key);
            if (space is null) {
                release.AddRange(group.Select(page => page.TabId));
                continue;
            }
            var live = space.Tabs.Where(tab => tab.NativeContent is null).Select(tab => tab.Id).ToHashSet();
            foreach (var page in group) {
                if (space.ProfileId == page.ProfileId) {
                    if (live.Contains(page.TabId)) continue;
                    if (space.ArchivedTabs.Any(entry => entry.Tab.Id == page.TabId)) archive.Add(page.TabId);
                }
                release.Add(page.TabId);
            }
        }
        var discarded = Copies.Where(copy => session.Space(copy.SpaceId) is not { } space
            || space.ProfileId != copy.ProfileId || !space.Tabs.Any(tab => tab.Id == copy.TabId));
        var history = HistoryRevision is { } revision && app.Device.PersistentWorkspace == WorkspaceId
            ? app.Pages.ProfileHistories.Since(revision, workspace, session) : null;
        return new(release, archive, [.. discarded], history);
    }

    #endregion
}
