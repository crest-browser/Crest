namespace CrestCore.Contracts;

#region Types

/// The session a retained Space belongs to, the profile it browses with
/// and the Space whose pinned tabs it shows in place of its own.
public sealed record SpaceMembershipUpdate(Guid SpaceId, SpaceMembership? Membership, Guid ProfileId, Guid? PinOwnerId);

#endregion

/// A workspace's Spaces in their new <see cref="Order"/>. A Space that arrives
/// again whole is named in both <see cref="Removed"/> and <see cref="Added"/>.
/// A retained Space takes its new session from <see cref="Memberships"/> and
/// keeps its records, which publish their own changes.
public sealed record SpacesChanged(Guid WorkspaceId, IReadOnlyList<SpaceState> Added, IReadOnlyList<Guid> Removed,
    IReadOnlyList<Guid> Order, IReadOnlyList<SpaceMembershipUpdate> Memberships) : Change {
    #region Actions - Sync

    /// A Space that is gone takes every record it held with it; one the
    /// change sends again whole names only the records it lost.
    internal override IEnumerable<string> RemovedRecords(SessionState previous) {
        foreach (var id in Removed) {
            var old = previous.Spaces.Single(space => space.Id == id);
            var resent = Added.FirstOrDefault(space => space.Id == id);
            HashSet<string> kept = resent is null ? [] : Records(resent).ToHashSet(StringComparer.Ordinal);
            if (resent is null) yield return SyncRecordKind.Space.RecordName(id);
            foreach (var name in Records(old).Where(name => !kept.Contains(name))) yield return name;
        }
    }

    /// The names of the records a Space holds besides its own.
    private static IEnumerable<string> Records(SpaceState space) =>
        space.Folders.Select(folder => SyncRecordKind.Folder.RecordName(folder.Id))
            .Concat(space.Tabs.Select(tab => SyncRecordKind.Tab.RecordName(tab.Id)))
            .Concat(space.ArchivedTabs.Select(archived => SyncRecordKind.Archive.RecordName(archived.Tab.Id)))
            .Concat(space.History.Select(entry => SyncRecordKind.History.RecordName(entry.Id)));

    #endregion
}
