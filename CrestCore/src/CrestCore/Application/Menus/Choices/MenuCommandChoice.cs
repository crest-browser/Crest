using CrestCore.Application;

namespace CrestCore.Contracts;

/// A row that runs the command `Command`, as `PerformCommand` runs it, in the
/// window and page the choice names.
public sealed record MenuCommandChoice(ShortcutCommand Command) : MenuChoice {
    #region Actions - Choosing

    internal override void Perform(MenuTurn turn) => turn.Perform(Command);

    #endregion
}
