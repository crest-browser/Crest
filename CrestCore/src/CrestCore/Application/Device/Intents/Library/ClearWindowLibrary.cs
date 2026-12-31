using CrestCore.Application;

namespace CrestCore.Contracts;

/// Clear only the records the person reviewed in the still open view.
/// Capture its owner under the device lock and release it before the
/// session checks access and verifies the individual record timestamps.
public sealed record ClearWindowLibrary(Guid WindowId, Guid ViewId, LibrarySelection Selection) : TurnIntent {
    #region Actions - Library

    internal ClearLibrary? Reviewed(Device device) {
        if (device.OpenWindow(WindowId) is not { } window) return null;
        lock (device.Gate) {
            if (window.Library.Current is not { } draft || draft.Id != ViewId || draft.ProfileId != Selection.ProfileId) return null;
            return new(window.WorkspaceId, draft.SpaceId, draft.Surface, Selection);
        }
    }

    internal override void Run(CoreTurn turn) {
        if (Reviewed(turn.App.Device) is { } clear) turn.Commit(clear);
    }

    #endregion
}
