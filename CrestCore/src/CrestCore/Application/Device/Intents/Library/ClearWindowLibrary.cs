using CrestCore.Application;

namespace CrestCore.Contracts;

/// Clear only the records the person reviewed in the still open view.
/// Capture its owner under the device lock and release it before the
/// session checks access and verifies the individual record timestamps.
public sealed record ClearWindowLibrary(LibraryVisit Visit, LibrarySelection Selection) : TurnIntent {
    #region Actions - Library

    internal ClearLibrary? Reviewed(Device device) {
        if (Visit.Current(device) is not { } view || view.Draft.ProfileId != Selection.ProfileId) return null;
        return new(view.WorkspaceId, view.Draft.SpaceId, view.Draft.Surface, Selection);
    }

    internal override void Run(CoreTurn turn) {
        if (Reviewed(turn.App.Device) is { } clear) turn.Commit(clear);
    }

    #endregion
}
