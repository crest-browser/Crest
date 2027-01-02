using CrestCore.Application;

namespace CrestCore.Contracts;

/// Presents one of the current Space's Library views in this window. The
/// presenter supplies the Space and profile it saw before the request.
public sealed record ShowWindowLibrary(Guid WindowId, Guid SpaceId, Guid ProfileId, UtilitySurface Surface) : TurnIntent {
    #region Actions - Library

    internal override void Run(CoreTurn turn) {
        var device = turn.App.Device;
        if (device.OpenWindow(WindowId) is not { } window ||
            MenuSpace.Shown(turn.App, window.WorkspaceId, WindowId, SpaceId, ProfileId) is not { } scope) return;
        var id = turn.App.Ids.Next();
        lock (device.Gate) {
            var draft = window.Library.Present(new(WindowId, id, 0), scope.Space, Surface);
            turn.Changes.Publish(new LibraryDraftChanged(draft));
        }
    }

    #endregion
}
