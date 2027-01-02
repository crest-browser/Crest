using CrestCore.Domain;

namespace CrestCore.Contracts;

/// Sets the app-wide behavior preferences. The persistent workspace keeps
/// them on this device; they never sync. The translation rules keep to the
/// rule set's own limits, the palette names each kind of result once, and the
/// development sites keep only what names a host.
public sealed record SetAppPreferences(Guid WorkspaceId, AppPreferences Preferences) : AppPreferenceIntent(WorkspaceId) {
    #region Actions - Changing

    internal override AppPreferences Changed(AppPreferences preferences) => Preferences with {
        TranslationRules = AutomaticTranslationRules.Restore(Preferences.TranslationRules).Rules,
        Palette = Preferences.Palette.Restored(),
        DevelopmentHosts = Domain.DevelopmentHosts.Restore(Preferences.DevelopmentHosts).Hosts
    };

    #endregion
}
