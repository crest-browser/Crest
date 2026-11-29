using CrestCore.Contracts;

namespace CrestCore.Application;

/// About settings, as the Mac's `BrowserAboutSettingsPane` shows them: who
/// Crest is, software updates where the platform manages its own, What's New
/// where the platform links to its release notes, and the community and
/// support links.
internal sealed class AboutSettingsPage() : SettingsPageDescription(Sections) {
    #region Static Variables

    private static readonly IReadOnlyList<SettingsSectionDescription> Sections = [
        new(SettingsSection.AppIdentity, [new SurfaceRowDescription(SettingsItem.AppIdentity, SettingsSurface.AppIdentity)]),
        new(SettingsSection.SoftwareUpdates,
            [new SurfaceRowDescription(SettingsItem.SoftwareUpdates, SettingsSurface.SoftwareUpdates)],
            offered: context => context.Platform.SupportsSoftwareUpdates),
        new(SettingsSection.ReleaseNotes, [new SurfaceRowDescription(SettingsItem.ReleaseNotes, SettingsSurface.ReleaseNotes)],
            offered: context => context.Platform.SupportsReleaseNotes),
        new(SettingsSection.CommunityAndSupport, [
            new ActionRowDescription(SettingsItem.ShareFeedback,
                _ => new SettingsImmediateCommit(new OpenSupportLink(SupportLink.Feedback)), symbol: "arrow.up.right"),
            new ActionRowDescription(SettingsItem.ReportIssue,
                _ => new SettingsImmediateCommit(new OpenSupportLink(SupportLink.Issues)), symbol: "arrow.up.right"),
            new ActionRowDescription(SettingsItem.ViewRoadmap,
                _ => new SettingsImmediateCommit(new OpenSupportLink(SupportLink.Roadmap)), symbol: "arrow.up.right")
        ], footnotes: [SettingsFootnote.RedditIsPublic])
    ];

    #endregion
}
