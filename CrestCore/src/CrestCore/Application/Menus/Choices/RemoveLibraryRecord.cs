using CrestCore.Application;

namespace CrestCore.Contracts;

/// The same scoped deletion as Clear, for one record in the row's menu.
public sealed record RemoveLibraryRecord(ClearWindowLibrary Review) : MenuChoice {
    #region Actions - Choosing

    internal override void Perform(CommandTurn turn) {
        if (turn.WindowId == Review.Visit.WindowId && Review.Reviewed(turn.App.Device) is { } clear)
            turn.TryCommit(clear, announces: false);
    }

    #endregion
}
