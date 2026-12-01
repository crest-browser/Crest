using CrestCore.Application;

namespace CrestCore.Contracts;

/// Opens a disposable window over a borrowed Space or republishes the
/// workspace and window for a native frame whose interface reloaded.
public sealed record OpenBorrowedWindow(Guid WindowId, Guid WorkspaceId, Guid SpaceId, Guid ProfileId) : Intent {
    #region Actions - App

    internal override IReadOnlyList<Change> Route(CrestApp app) =>
        app.Turn(changes => app.OpenBorrowedWindow(WindowId, WorkspaceId, SpaceId, ProfileId, changes));

    #endregion
}
