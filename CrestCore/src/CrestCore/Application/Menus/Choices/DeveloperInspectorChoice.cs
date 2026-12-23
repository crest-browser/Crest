using CrestCore.Application;

namespace CrestCore.Contracts;

/// Runs an inspector action on the page that offered it.
public sealed record DeveloperInspectorChoice(SiteControlAction Action) : MenuChoice {
    #region Actions - Choosing

    internal override void Perform(MenuTurn turn) =>
        CommandExecution.Create(turn.Turn, turn.Context).Perform(Action);

    #endregion
}
