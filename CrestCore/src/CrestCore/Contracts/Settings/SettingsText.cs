namespace CrestCore.Contracts;

/// Text a Settings page shows, which each platform resolves in the person's
/// language: Swift receives a localized `String` and the desktop interface an
/// English `string`. A case's shape says how: words from a fixed set's
/// `[Localized]` property, or words the person wrote.
[ContractUnion(ResolvesToText = true)]
public abstract record SettingsText;

#region Words

/// Words the person wrote, shown as they are and never translated, such as a
/// Space's name.
public sealed record SettingsLiteralText(string Text) : SettingsText;

/// A page's title, `SettingsDestination.Title`.
[LocalizedSource(nameof(SettingsDestination.Title))]
public sealed record SettingsDestinationTitleText(SettingsDestination Destination) : SettingsText;

/// A group's heading, `SettingsSection.Title`.
public sealed record SettingsSectionTitleText(SettingsSection Section) : SettingsText;

/// A row's title, `SettingsItem.Title`.
[LocalizedSource(nameof(SettingsItem.Title))]
public sealed record SettingsItemTitleText(SettingsItem Item) : SettingsText;

/// The line under a row's title, `SettingsItem.Subtitle`, for an item that has
/// one.
[LocalizedSource(nameof(SettingsItem.Subtitle))]
public sealed record SettingsItemSubtitleText(SettingsItem Item) : SettingsText;

/// The note under a group, `SettingsFootnote.Text`.
public sealed record SettingsFootnoteText(SettingsFootnote Footnote) : SettingsText;

/// What a new window shows first, `StartupBehavior.Title`.
public sealed record SettingsStartupBehaviorText(StartupBehavior Behavior) : SettingsText;

/// Where a new tab goes, `NewTabPosition.Title`.
public sealed record SettingsNewTabPositionText(NewTabPosition Position) : SettingsText;

/// Where a closed pinned or saved tab opens, `SavedTabClosePolicy.Title`.
public sealed record SettingsClosePolicyText(SavedTabClosePolicy Policy) : SettingsText;

#endregion
