using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// The tabs whose views go, and those among them in their Space's Archive
/// now, whose pages close keeping their state.
public sealed record TabPageReconciliation(IReadOnlyList<Guid> Release, IReadOnlyList<Guid> Archived);

/// The native view a host holds for one tab.
public sealed record TabPageAssignment(Guid TabId, Guid SpaceId, Guid ProfileId);

#endregion

/// Which of a host's native views still belong to their tabs.
public sealed record ReconcileTabPages(Guid WorkspaceId, IReadOnlyList<TabPageAssignment> Residents) : Query<TabPageReconciliation> {
    #region Actions - Answering

    internal override TabPageReconciliation Answer(CrestApp app) {
        var workspace = app.Device.Attached(WorkspaceId);
        if (workspace is null)
            return new([.. Residents.Select(page => page.TabId)], []);
        var session = workspace.Current;
        List<Guid> release = [];
        List<Guid> archived = [];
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
                    if (space.ArchivedTabs.Any(entry => entry.Tab.Id == page.TabId)) archived.Add(page.TabId);
                }
                release.Add(page.TabId);
            }
        }
        return new(release, archived);
    }

    #endregion
}
