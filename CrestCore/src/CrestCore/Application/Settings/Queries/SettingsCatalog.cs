using CrestCore.Application;

namespace CrestCore.Contracts;

/// The Settings destinations and per-Space tabs this device offers now,
/// filtered by its platform and the capabilities its registered engines offer.
[RefreshedBy(typeof(EnginesChanged))]
public sealed record SettingsCatalog : Query<SettingsCatalogAnswer> {
    #region Static Variables

    private static readonly SettingsWindowRow[] WindowRows = [
        new(SettingsDestination.Spaces.AccessibilityIdentifier, BrowserCommand.ShowSpaces, "rectangle.split.3x1.fill",
            new SettingsDestinationTitleText(SettingsDestination.Spaces), new SettingsLabelText(SettingsLabel.OpenSpaceManager),
            SettingsDestination.Spaces),
        new("settings-layout", BrowserCommand.CustomizeLayout, "rectangle.3.group.fill",
            new SettingsLabelText(SettingsLabel.Layout), new SettingsLabelText(SettingsLabel.CustomizeWindow), null)
    ];

    #endregion

    #region Actions - Answering

    internal override SettingsCatalogAnswer Answer(CrestApp app) {
        var platform = app.Device.Platform;
        var capabilities = app.RegisteredEngines().Offered;
        var offered = SettingsDestination.All
            .Where(destination => destination.IsOffered(platform, capabilities.Contains, app.HasNativeLoginTestSession))
            .ToArray();
        var tabs = SettingsSpaceTab.All.Where(tab => tab.IsOffered(platform, capabilities.Contains)).ToArray();
        var home = SettingsDestination.General;
        SettingsPath Path(SettingsDestination requested) {
            var page = offered.Contains(requested) ? requested : home;
            return new(requested, page, page.Parent ?? page, tabs.FirstOrDefault(tab => tab.Destination == page));
        }

        // A nested page finds its parent only if this device can open it.
        SettingsSidebarPage Page(SettingsDestination page) =>
            new(page, [.. offered.Where(candidate => candidate == page || candidate.Parent == page)]);

        return new(
            Leading: [.. offered.Where(destination => destination.Placement.ListsInLeading(platform)).Select(Page)],
            OverWindow: [.. WindowRows.Where(row => row.Command.IsOffered(platform, capabilities.Contains))],
            Trailing: [.. offered.Where(destination => destination.Placement.ListsInTrailing(platform)).Select(Page)],
            Offered: offered,
            SpaceTabs: tabs,
            Home: home, SpaceHome: SettingsSpaceTab.Appearance, Paths: [.. SettingsDestination.All.Select(Path)]);
    }

    #endregion
}
