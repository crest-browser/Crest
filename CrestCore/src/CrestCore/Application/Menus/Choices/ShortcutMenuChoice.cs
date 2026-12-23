using CrestCore.Application;

namespace CrestCore.Contracts;

/// A shortcut row's menu row `Action` chosen for the command `Command`.
public sealed record ShortcutMenuChoice(BrowserCommand Command, ShortcutMenuAction Action) : MenuChoice {
    #region Actions - Choosing

    internal override void Perform(CommandTurn turn) {
        if (ShortcutMenuAction.Binding(turn.App, Command) is { } binding) Action.Run(binding, turn);
    }

    #endregion
}
