using CrestCore.Contracts;

namespace CrestCore.Application;

/// Device, startup and browsing preferences supported by the platform and its engines.
internal sealed class GeneralSettingsPage() : SettingsPageDescription(Sections,
    typeof(AppPreferencesChanged), typeof(DeviceAppearanceChanged), typeof(SpaceLockChanged), typeof(SpaceSettingsChanged), typeof(SpacesChanged), typeof(WindowChanged), typeof(WindowClosed), typeof(WorkspaceChanged), typeof(WorkspaceOpened)) {
    #region Static Variables

    /// Pages translate through the system's own translation, and only on an
    /// engine that translates.
    private static readonly Func<SettingsPageContext, bool> Translates = context =>
        context.Platform.Pages.SupportsTranslation && context.Offers(EngineCapability.Translation);

    /// A page translates without being asked only where the system can.
    private static readonly Func<SettingsPageContext, bool> TranslatesAutomatically = context =>
        Translates(context) && context.Offers(OperatingSystemFeature.AutomaticTranslation);

    private static readonly Func<SettingsPageContext, bool> CustomPictureInPicture = context =>
        context.Platform.Pages.UsesCustomPictureInPictureWindow;

    private static readonly Func<SettingsPageContext, bool> Folds = context =>
        context.Platform.Sidebar.SupportsCompactFloating && context.Offers(OperatingSystemFeature.FoldingDisplay);

    private static readonly IReadOnlyList<SettingsSectionDescription> Sections = [
        new(SettingsSection.DefaultBrowser, [new SurfaceRowDescription(SettingsItem.DefaultBrowser, SettingsSurface.DefaultBrowser)]),
        new(SettingsSection.Startup, [
            new SwitchRowDescription(SettingsItem.ReopensLoadedTabs, AppPreferenceSwitch.ReopensLoadedTabs),
            // A launch that reopens the tabs returns to the one the person was on.
            new MenuChoiceRowDescription<StartupBehavior>(SettingsItem.StartupBehavior,
                options: _ => [StartupBehavior.LastActiveTab, StartupBehavior.ShowStartPage],
                isSelected: (context, behavior) => context.Preferences.Startup == behavior,
                title: behavior => new SettingsStartupBehaviorText(behavior),
                choosing: (context, behavior) => new ChooseStartupBehavior(context.PreferencesWorkspaceId, behavior),
                offered: context => !context.Platform.SupportsStartingOnNewTab && !context.Preferences.ReopensLoadedTabs),
            new SwitchRowDescription(SettingsItem.StartsOnNewTab,
                isOn: context => context.Preferences.Startup.OpensNewTab,
                setting: (context, on) => new ChooseStartupBehavior(context.PreferencesWorkspaceId,
                    on ? StartupBehavior.NewTab : StartupBehavior.ShowStartPage),
                offered: context => context.Platform.SupportsStartingOnNewTab),
            new MenuChoiceRowDescription<SpaceState>(SettingsItem.DefaultSpace,
                options: context => context.Spaces,
                isSelected: (context, space) => space.Id == context.LaunchSpaceId,
                title: space => new SettingsLiteralText(space.Settings.Name),
                choosing: (context, space) => new SetDefaultSpace(context.WorkspaceId, space.Id),
                icon: space => space.MenuIcon)
        ]),
        new(SettingsSection.Sidebar, [new SwitchRowDescription(SettingsItem.AllowsFloatingSidebar, AppearanceSwitch.AllowsFloatingSidebar)],
            offered: context => context.Platform.Sidebar.SupportsCompactFloating),
        new(SettingsSection.ClosedDisplay, [
            new SwitchRowDescription(SettingsItem.FillsClosedDisplay, AppearanceSwitch.FillsClosedDisplay),
            new SwitchRowDescription(SettingsItem.ShowsClockOnClosedDisplay, AppearanceSwitch.ShowsClockOnClosedDisplay,
                enabled: context => context.Appearance.FillsClosedDisplay)
        ], offered: Folds),
        new(SettingsSection.HalfFolded, [new SwitchRowDescription(SettingsItem.CardsTakeFoldedHalf, AppearanceSwitch.CardsTakeFoldedHalf)],
            offered: Folds),
        new(SettingsSection.Translation, [
            new SwitchRowDescription(SettingsItem.OffersTranslation, AppPreferenceSwitch.OffersTranslation),
            new SwitchRowDescription(SettingsItem.AutomaticallyTranslates, AppPreferenceSwitch.AutomaticallyTranslates,
                offered: TranslatesAutomatically)
        ], offered: Translates),
        new(SettingsSection.TranslationLanguages,
            [new SurfaceRowDescription(SettingsItem.TranslationLanguages, SettingsSurface.TranslationLanguages)],
            footnotes: [SettingsFootnote.TranslationLanguagesInSystemSettings, SettingsFootnote.TranslationLanguagesInTranslateApp],
            offered: context => TranslatesAutomatically(context) && context.Preferences.AutomaticallyTranslates),
        new(SettingsSection.Webpages, [new SwitchRowDescription(SettingsItem.ChecksSpelling, AppPreferenceSwitch.ChecksSpelling)],
            footnotes: [SettingsFootnote.SpellingAppliesAfterRestart], offered: context => context.Platform.Pages.SupportsSpellChecking),
        new(SettingsSection.PictureInPicture, [
            new SurfaceRowDescription(SettingsItem.PictureInPicturePreview, SettingsSurface.PictureInPicturePreview,
                offered: CustomPictureInPicture),
            new SwitchRowDescription(SettingsItem.ShowsPictureInPictureBorder, AppearanceSwitch.ShowsPictureInPictureBorder,
                offered: CustomPictureInPicture),
            new SwitchRowDescription(SettingsItem.UsesSquarePictureInPictureCorners, AppearanceSwitch.UsesSquarePictureInPictureCorners,
                offered: CustomPictureInPicture),
            new SwitchRowDescription(SettingsItem.AutomaticallyEntersPictureInPicture, AppPreferenceSwitch.AutomaticallyEntersPictureInPicture),
            new SwitchRowDescription(SettingsItem.FloatsVideoOnAppSwitch, AppPreferenceSwitch.FloatsVideoOnAppSwitch,
                offered: CustomPictureInPicture),
            new SwitchRowDescription(SettingsItem.FloatsVideoOnDesktopSwitch, AppPreferenceSwitch.FloatsVideoOnDesktopSwitch,
                offered: CustomPictureInPicture),
            new SwitchRowDescription(SettingsItem.FloatsMutedVideo, AppPreferenceSwitch.FloatsMutedVideo),
            new SwitchRowDescription(SettingsItem.RedocksVideoOnFocus, AppPreferenceSwitch.RedocksVideoOnFocus),
            new SwitchRowDescription(SettingsItem.PausesVideoOnPictureInPictureClose,
                AppPreferenceSwitch.PausesVideoOnPictureInPictureClose, offered: CustomPictureInPicture)
        ], offered: context => context.Platform.Pages.SupportsAutomaticPictureInPicture),
        new(SettingsSection.Developer, [
            new SwitchRowDescription(SettingsItem.AutomaticallyShowsDeveloperToolbar, AppPreferenceSwitch.AutomaticallyShowsDeveloperToolbar),
            new SurfaceRowDescription(SettingsItem.DevelopmentSites, SettingsSurface.DevelopmentSites)
        ], footnotes: [SettingsFootnote.LocalPages], offered: context => context.Platform.SupportsDeveloperToolbar),
        new(SettingsSection.Quitting, [new SwitchRowDescription(SettingsItem.ConfirmsQuit, AppPreferenceSwitch.ConfirmsQuit)],
            offered: context => context.Platform.SupportsQuitConfirmation)
    ];

    #endregion

    #region Actions - Development sites

    protected override SettingsDevelopmentSites? DevelopmentSites(SettingsPageContext context) =>
        context.Platform.SupportsDeveloperToolbar
            ? new(context.PreferencesWorkspaceId, context.Preferences.DevelopmentHosts ?? []) : null;

    #endregion
}
