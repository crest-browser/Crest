using CrestCore.Application;

namespace CrestCore.Contracts;

/// The same unlocked snapshot supplies a list's rows and the websites its
/// filter offers. A website search reads the addresses without building rows.
internal sealed record UtilityListContext(
    SessionState Session,
    SpaceState Space,
    IReadOnlyList<DownloadState> Downloads,
    DevicePlatform Platform) {
    #region Variables

    internal IReadOnlyList<HistoryEntryState> History => Session.GroupHistory(Space);

    internal IEnumerable<DownloadState> Files =>
        Downloads.Where(download => download.ProfileId == Space.ProfileId).DistinctBy(download => download.Id);

    #endregion

    #region Actions - Reading

    /// Only reading the Space and copying the mutable download ledger holds
    /// the app lock. A locked Space or one pending deletion lists nothing.
    internal static UtilityListContext? Read(CrestApp app, Guid workspaceId, Guid spaceId, UtilitySurface surface) {
        lock (app.Gate) {
            var authority = app.Device.Workspace(workspaceId);
            var session = authority.Current;
            var space = session.KnownSpace(spaceId);
            if (authority.IsLocked(space) || session.PendingDeletion(space.Id) is not null) return null;
            return new(session, space, surface.Includes(UtilitySurface.Downloads) ? [.. app.Downloads.Ledger.Items] : [],
                app.Device.Platform);
        }
    }

    #endregion
}
