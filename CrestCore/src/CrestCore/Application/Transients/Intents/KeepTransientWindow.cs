using CrestCore.Application;

namespace CrestCore.Contracts;

/// Keeps the page of the Quick Window or Peek `Id` as a new tab of the Space
/// `SpaceId`, as `PromoteTransientPage` does for the browser window
/// `WindowId`, and closes it. A Quick Window kept in another Space remembers
/// that Space for its site. One that shows nothing to keep only takes the
/// window to the Space. Refused, leaving it open, as `PromoteTransientPage` is.
public sealed record KeepTransientWindow(Guid Id, Guid WindowId, Guid SpaceId, bool Shows) : TransientWindowIntent {
    #region Actions - Transient windows

    internal override void Apply(TransientWindows windows, CoreTurn turn) {
        var window = windows.Known(Id);
        if (windows.Keepable(window) is { } pageId) {
            var address = windows.Address(window);
            turn.Commit(new PromoteTransientPage(window.State.WorkspaceId, WindowId, pageId, SpaceId, TabPlacement.Current, Shows));
            windows.Remember(window, SpaceId, address, turn);
        } else {
            windows.RequireUsable(window.State.WorkspaceId, SpaceId);
            turn.Commit(new ShowSpace(WindowId, SpaceId));
        }
        windows.Close(window, TransientWindowClosing.Kept, turn);
    }

    #endregion
}
