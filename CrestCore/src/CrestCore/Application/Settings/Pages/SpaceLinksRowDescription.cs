using CrestCore.Contracts;

namespace CrestCore.Application;

/// A row that lists the window's Spaces, those not being deleted, in order,
/// each of which opens `tab` of its own page, as the Mac's Privacy page leads
/// to each Space's Privacy: its name and crest, and the accessibility
/// identifier the Mac's row ships with, which spells the Space's identifier
/// as Swift does, in capitals.
internal sealed class SpaceLinksRowDescription : SettingsRowDescription {
    #region Variables

    private readonly SettingsSpaceTab tab;

    #endregion

    #region Constructors

    internal SpaceLinksRowDescription(SettingsItem item, SettingsSpaceTab tab, Func<SettingsPageContext, bool>? offered = null)
        : base(item, offered, enabled: null) {
        this.tab = tab;
    }

    #endregion

    #region Actions - Answering

    protected override SettingsControl Control(SettingsPageContext context) => new SettingsSpaceLinksControl([
        .. context.Spaces.Select(space => new SettingsSpaceLink(space.Id, new SettingsLiteralText(space.Settings.Name), space.MenuIcon,
            tab, $"settings-space-{tab.Name}-{space.Id.ToString().ToUpperInvariant()}"))
    ]);

    #endregion
}
