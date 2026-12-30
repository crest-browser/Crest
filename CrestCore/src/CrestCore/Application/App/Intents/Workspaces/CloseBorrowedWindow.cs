using CrestCore.Application;

namespace CrestCore.Contracts;

/// Closes a borrowed window and discards its workspace. A tab that was dragged
/// there goes to the archive of the Space it came from. It never closes or
/// erases the Space that lent its profile, and repeating the close has no
/// effect.
public sealed record CloseBorrowedWindow(Guid WindowId) : WorkspaceIntent {
    #region Actions - App

    internal override void Apply(CrestApp app) => app.CloseBorrowedWindow(WindowId);

    #endregion
}
