using CrestCore.Application;

namespace CrestCore.Contracts;

/// Opens the pending release notes in the first saved window that can show them.
/// The same core turn acknowledges the notes after opening the address succeeds.
public sealed record OpenReleaseNotesAtLaunch(Guid WorkspaceId, Guid WindowId, string? Channel) : Intent {
    #region Actions - Routing

    internal override IReadOnlyList<Change> Route(CrestApp app) => app.Turn(changes => {
        var device = app.Device;
        if (device.PendingReleaseNotes is not { } version
            || device.Snapshot(WorkspaceId, WindowId) is not { Saved: true } window) return;

        var address = device.Platform.Updates.ReleaseNotesAddress(version, Channel);
        new OpenAddress(WorkspaceId, WindowId, window.ShownSpaceId, app.Ids.Next(), address).Commit(app, changes);
        device.TakeReleaseNotes();
    });

    #endregion
}
