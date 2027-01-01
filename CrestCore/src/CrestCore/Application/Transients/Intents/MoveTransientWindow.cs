using CrestCore.Application;

namespace CrestCore.Contracts;

/// Moves the Quick Window `Id` to the Space `SpaceId`, where it opens a page
/// of its own at the address it shows. Moving a page, not an empty Quick
/// Window, remembers the Space for its site. Refused when the Space is not
/// there, is being deleted or is locked.
public sealed record MoveTransientWindow(Guid Id, Guid SpaceId) : TransientWindowIntent {
    #region Actions - Transient windows

    internal override void Apply(TransientWindows windows, CoreTurn turn) {
        var window = windows.Known(Id);
        if (window.State.SpaceId == SpaceId) return;
        var space = windows.RequireUsable(window.State.WorkspaceId, SpaceId);
        var address = windows.Address(window);
        windows.Remember(window, SpaceId, address, turn);
        window.Move(SpaceId, space.ProfileId, address);
        window.Use(turn.Now, window.IsHeld);
        windows.Wait(window, turn);
        turn.Changes.Publish(new TransientWindowChanged(window.State));
    }

    #endregion
}
