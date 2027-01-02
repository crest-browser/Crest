using CrestCore.Contracts;

namespace CrestCore.Application;

/// Setup entry points, engine flags and data portability.
internal sealed class AdvancedSettingsPage() : SettingsPageDescription(Sections) {
    #region Static Variables

    private static readonly IReadOnlyList<SettingsSectionDescription> Sections = [
        new(SettingsSection.Setup, [
            new ActionRowDescription(SettingsItem.RerunOnboarding,
                _ => new SettingsImmediateCommit(new OpenSetup(SetupEntry.Rerun))),
            new ActionRowDescription(SettingsItem.ReviewAndCustomizeSetup,
                _ => new SettingsImmediateCommit(new OpenSetup(SetupEntry.ManualSetup)),
                offered: context => context.Platform.Setup.SupportsManualEntry),
            new ActionRowDescription(SettingsItem.ImportFromAnotherBrowser,
                _ => new SettingsImmediateCommit(new OpenSetup(SetupEntry.ImportBrowser)),
                offered: context => context.Platform.ImportsBrowsers)
        ]),
        new(SettingsSection.FeatureFlags, [
            new DestinationRowDescription(SettingsItem.FeatureFlags, () => SettingsDestination.FeatureFlags)
        ]),
        new(SettingsSection.ImportAndExport,
            [new SurfaceRowDescription(SettingsItem.DataPortability, SettingsSurface.DataPortability)],
            footnotes: [SettingsFootnote.DataPortabilityExclusions])
    ];

    #endregion
}
