using CrestCore.Application;

namespace CrestCore.Contracts;

/// Only a confirmation prepared by this window can clear records.
public sealed record ClearWindowLibrary(LibraryVisit Visit, Guid ReviewId) : TurnIntent {
    #region Actions - Library

    internal override void Run(CoreTurn turn) {
        var device = turn.App.Device;
        ClearLibrary clear;
        lock (device.Gate) {
            if (Visit.Current(device) is not { } view ||
                view.Library.TakeReview(ReviewId) is not { } selection) return;
            clear = new(view.WorkspaceId, view.Draft.SpaceId, view.Draft.Surface, selection);
        }
        turn.Commit(clear);
    }

    #endregion
}
