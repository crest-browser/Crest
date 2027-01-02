using CrestCore.Contracts;

namespace CrestCore.Application;

/// The platform captures key combinations for the shared shortcut editor.
internal sealed class ShortcutsSettingsPage() : SettingsPageDescription(Sections,
    typeof(ShortcutsChanged)) {
    #region Static Variables

    private static readonly IReadOnlyList<SettingsSectionDescription> Sections = [
        new(SettingsSection.Shortcuts, [
            new SurfaceRowDescription(SettingsItem.Shortcuts, SettingsSurface.Shortcuts,
                offered: context => context.Platform.SupportsShortcutCustomization)
        ])
    ];

    #endregion
}
