using CrestCore.Contracts;

namespace CrestCore.Application;

/// Build information, updates and support links available on this platform.
internal sealed class AboutSettingsPage() : SettingsPageDescription(Sections,
    typeof(AppPreferencesChanged), typeof(WorkspaceOpened)) {
    #region Static Variables

    private static readonly IReadOnlyList<SettingsSectionDescription> Sections = [
        new(SettingsSection.AppIdentity, [new SurfaceRowDescription(SettingsItem.AppIdentity, SettingsSurface.AppIdentity)]),
        new(SettingsSection.SoftwareUpdates,
            [new SurfaceRowDescription(SettingsItem.SoftwareUpdates, SettingsSurface.SoftwareUpdates)],
            offered: context => context.Platform.Updates.SupportsSoftwareUpdates),
        new(SettingsSection.ReleaseNotes, [
            new SurfaceRowDescription(SettingsItem.ReleaseNotes, SettingsSurface.ReleaseNotes),
            new SwitchRowDescription(SettingsItem.OpensReleaseNotesAfterUpdate, AppPreferenceSwitch.OpensReleaseNotesAfterUpdate,
                offered: context => context.Platform.Updates.OpensReleaseNotesAfterUpdate)
        ]),
        new(SettingsSection.CommunityAndSupport, [
            new LinkRowDescription(SettingsItem.ShareFeedback,
                _ => new SettingsImmediateCommit(new OpenSupportLink(SupportLink.Feedback))),
            new LinkRowDescription(SettingsItem.ReportIssue,
                _ => new SettingsImmediateCommit(new OpenSupportLink(SupportLink.Issues))),
            new LinkRowDescription(SettingsItem.ViewRoadmap,
                _ => new SettingsImmediateCommit(new OpenSupportLink(SupportLink.Roadmap)))
        ], footnotes: [SettingsFootnote.RedditIsPublic])
    ];

    #endregion
}
