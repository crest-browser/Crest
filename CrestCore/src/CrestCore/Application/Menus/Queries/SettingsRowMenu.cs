using CrestCore.Application;

namespace CrestCore.Contracts;

/// The menu of the row `Item` in `Section` on a Settings page the core draws,
/// `Destination`, as the desktop offers it: copying the row's link.
public sealed record SettingsRowMenu(SettingsDestination Destination, SettingsSection Section, SettingsItem Item)
    : Query<MenuAnswer> {
    #region Actions - Answering

    internal override MenuAnswer Answer(CrestApp app) =>
        new MenuBuilder().Add(SettingsRowMenuAction.CopyLink.Row(Destination, Section, Item)).Build();

    #endregion
}
