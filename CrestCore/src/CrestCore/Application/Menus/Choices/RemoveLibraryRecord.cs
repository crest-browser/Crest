using CrestCore.Application;

namespace CrestCore.Contracts;

/// The same scoped deletion as Clear, for one record in the row's menu.
public sealed record RemoveLibraryRecord(LibraryVisit Visit, LibrarySelection Selection) : MenuChoice {
    #region Actions - Choosing

    internal override void Perform(CommandTurn turn) {
        if (turn.WindowId != Visit.WindowId || Visit.Current(turn.App.Device) is not { } view ||
            view.Draft.ProfileId != Selection.ProfileId) return;
        turn.TryCommit(new ClearLibrary(view.WorkspaceId, view.Draft.SpaceId, view.Draft.Surface, Selection), announces: false);
    }

    #endregion
}
