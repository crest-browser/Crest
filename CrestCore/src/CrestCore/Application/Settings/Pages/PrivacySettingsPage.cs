using CrestCore.Contracts;

namespace CrestCore.Application;

/// A platform with separate Space pages links to each one. Other platforms embed the selected Space's privacy controls.
internal sealed class PrivacySettingsPage() : SettingsPageDescription(Sections,
    typeof(SpacesChanged), typeof(SpaceSettingsChanged), typeof(WorkspaceChanged)) {
    #region Static Variables

    private static readonly IReadOnlyList<SettingsSectionDescription> Sections = [
        new(SettingsSection.SystemPermissions,
            [new SurfaceRowDescription(SettingsItem.SystemPermissions, SettingsSurface.SystemPermissions)],
            offered: context => context.Platform.ListsSystemPermissions),
        new(SettingsSection.SpacesPrivacy, [new SpaceLinksRowDescription(SettingsItem.SpacePrivacyLinks, () => SettingsSpaceTab.Privacy)],
            footnotes: [SettingsFootnote.EachSpaceKeepsPrivacy], offered: context => context.Platform.ListsSpacesInSettings),
        new(SettingsSection.ChosenSpacePrivacy,
            [new SurfaceRowDescription(SettingsItem.ChosenSpacePrivacy, SettingsSurface.ChosenSpacePrivacy)],
            offered: context => !context.Platform.ListsSpacesInSettings)
    ];

    #endregion
}
