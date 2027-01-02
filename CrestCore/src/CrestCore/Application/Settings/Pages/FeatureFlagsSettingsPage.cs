using CrestCore.Contracts;

namespace CrestCore.Application;

/// The default engine supplies the flag editor and determines which performance controls apply.
internal sealed class FeatureFlagsSettingsPage() : SettingsPageDescription(Sections,
    typeof(PagePreferencesChanged)) {
    #region Static Variables

    /// Whether the platform and its default engine expose WebKit's performance settings.
    private static readonly Func<SettingsPageContext, bool> OffersPerformance = context =>
        context.Platform.Pages.SupportsPerformanceSettings && (context.DefaultEngine?.SupportsPagePerformanceSettings ?? false);

    private static readonly IReadOnlyList<SettingsSectionDescription> Sections = [
        new(SettingsSection.Performance, [
            new SegmentedChoiceRowDescription<BackgroundPageActivity>(SettingsItem.BackgroundTabActivity,
                options: _ => BackgroundPageActivity.All,
                isSelected: (context, activity) => context.Pages.BackgroundActivity == activity,
                title: activity => new SettingsBackgroundPageActivityText(activity),
                choosing: (_, activity) => new SetBackgroundPageActivity(activity)),
            new SwitchRowDescription(SettingsItem.AllowsHighFrameRate,
                isOn: context => context.Pages.AllowsHighFrameRate,
                setting: (_, allowed) => new SetHighFrameRate(allowed),
                offered: context => context.Offers(OperatingSystemFeature.HighFrameRateFeatureFlag))
        ], offered: OffersPerformance),
        new(SettingsSection.EngineFeatureFlags, [
            new SurfaceRowDescription(SettingsItem.EngineFeatureFlags, SettingsSurface.EngineFeatureFlags)
        ], offered: context => context.Platform.SupportsFeatureFlags && context.Offers(EngineCapability.FeatureFlags))
    ];

    #endregion
}
