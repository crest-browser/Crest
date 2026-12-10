using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// The canonical address of a settings link.
public sealed record SettingsLinkAddressAnswer(string Address);

#endregion

/// The canonical address of the row `Item` in `Section` on the Settings page
/// `Destination`, as a row's Copy Link copies it. It reads no state, so a host
/// may ask it without an app.
public sealed record SettingsLinkAddress(SettingsDestination Destination, SettingsSection Section, SettingsItem Item)
    : StandaloneQuery<SettingsLinkAddressAnswer> {
    #region Actions - Answering

    internal override SettingsLinkAddressAnswer Answer(StandaloneContext context) =>
        new(new SettingsLink(Destination, Section, Item).Address);

    #endregion
}
