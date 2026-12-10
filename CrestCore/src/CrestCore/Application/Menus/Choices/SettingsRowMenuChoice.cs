using CrestCore.Application;

namespace CrestCore.Contracts;

/// A settings row's menu row `Action` chosen for the row `Item` in `Section`
/// on the Settings page `Destination`.
public sealed record SettingsRowMenuChoice(SettingsDestination Destination, SettingsSection Section, SettingsItem Item,
    SettingsRowMenuAction Action) : MenuChoice {
    #region Actions - Choosing

    internal override void Perform(MenuTurn turn) => Action.Run(new SettingsLink(Destination, Section, Item), turn);

    #endregion
}
