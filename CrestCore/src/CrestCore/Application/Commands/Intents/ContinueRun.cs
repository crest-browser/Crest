using CrestCore.Application;

namespace CrestCore.Contracts;

/// Finishes the menu row the run `RunId` holds, once every page
/// `PrepareTabDismissal` had the platform ask agreed to go. The row is checked
/// afresh, as `ChooseMenuEntry` checks one, and closes its tabs only while
/// they are the ones whose pages were asked. A run finishes once: one that
/// already has, or that the core no longer holds, changes nothing.
public sealed record ContinueRun(Guid RunId) : TurnIntent {
    #region Actions - Routing

    internal sealed override void Run(CoreTurn turn) {
        if (turn.App.PendingRuns.Take(RunId) is not { } run) return;
        run.Entry.Choice.Perform(new CommandTurn(turn, run));
        turn.App.Pages.RecoverShown(turn);
    }

    #endregion
}
