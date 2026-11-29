using CrestCore.Contracts;

namespace CrestCore.Application;

/// A Space's Privacy tab, as the Mac's `BrowserPrivacySettingsPane` shows it
/// for one Space: its lock, where the workspace locks Spaces
/// (`BrowserSpaceAccessPolicySection`), then how long it keeps each kind of
/// record, where a shorter time asks first since it deletes older records at
/// once (`BrowserDataRetentionSettingsSection`). The saved site permissions,
/// website data and clearing browsing data the Mac lists after them are not
/// described here yet: each platform still draws them after these groups.
internal sealed class SpacePrivacySettingsPage() : SettingsPageDescription(Sections) {
    #region Static Variables

    private static readonly IReadOnlyList<SettingsSectionDescription> Sections = [
        new(SettingsSection.SpaceLock, [new SurfaceRowDescription(SettingsItem.SpaceLock, SettingsSurface.SpaceLock)],
            footnotes: [SettingsFootnote.LocksInBackground], offered: context => context.WorkspaceKind.LocksSpaces),
        new(SettingsSection.Keep, [
            Keeping(SettingsItem.KeepsHistory, DataRetentionCategory.History),
            Keeping(SettingsItem.KeepsArchivedTabs, DataRetentionCategory.Archive),
            Keeping(SettingsItem.KeepsDownloadRecords, DataRetentionCategory.Downloads)
        ], footnotes: [SettingsFootnote.DownloadRecordsStay])
    ];

    #endregion

    #region Actions - Rows

    /// The menu of how long the Space keeps `category`'s records: a longer
    /// time is kept at once, and a shorter one once the person confirms the
    /// Mac's question, which names the records and the time.
    private static MenuChoiceRowDescription<DataRetention> Keeping(SettingsItem item, DataRetentionCategory category) =>
        new(item,
            options: _ => DataRetention.All,
            isSelected: (context, retention) => Kept(context, category) == retention,
            title: retention => new SettingsDataRetentionText(retention),
            choosing: (context, retention) => new SetSpaceRecordRetention(context.WorkspaceId, context.Space.Id, category, retention),
            committing: (context, retention, intent) => retention.Shortens(Kept(context, category))
                ? new SettingsConfirmedCommit(
                    new SettingsLabelText(SettingsLabel.RetentionShorteningQuestion),
                    new SettingsLabelTextPairText(SettingsLabel.RetentionShorteningMessage, new SettingsRetainedRecordsText(category),
                        new SettingsDataRetentionPhraseText(retention)),
                    new SettingsLabelNamedText(SettingsLabel.UseRetention, new SettingsDataRetentionText(retention)),
                    IsDestructive: true, intent)
                : new SettingsImmediateCommit(intent));

    /// How long the Space keeps `category`'s records now.
    private static DataRetention Kept(SettingsPageContext context, DataRetentionCategory category) =>
        category.Of(context.Space.Settings.BrowsingPreferences.DataRetention);

    #endregion
}
