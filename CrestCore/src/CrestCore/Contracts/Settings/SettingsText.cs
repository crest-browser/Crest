namespace CrestCore.Contracts;

/// Text a Settings page shows, which each platform resolves in the person's
/// language: Swift receives a localized `String` and the desktop interface an
/// English `string`. A case's shape says how: words from a fixed set's
/// `[Localized]` property, a count, words the person wrote, or a number
/// formatted in a style.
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

/// Where a link from another app opens, `ExternalLinkDestination.Title`.
public sealed record SettingsExternalLinkDestinationText(ExternalLinkDestination Destination) : SettingsText;

/// How long an idle Quick Window lives, `QuickWindowArchivePolicy.Title`.
public sealed record SettingsArchivePolicyText(QuickWindowArchivePolicy Policy) : SettingsText;

/// The key that opens a clicked link in Peek with its symbol, as a keyboard
/// with Command and Option names it, `LinkPeekModifier.Title`.
[LocalizedSource(nameof(LinkPeekModifier.Title))]
public sealed record SettingsPeekModifierText(LinkPeekModifier Modifier) : SettingsText;

/// The key that opens a clicked link in Peek as a keyboard with Ctrl and Alt
/// names it, `LinkPeekModifier.KeyTitle`.
[LocalizedSource(nameof(LinkPeekModifier.KeyTitle))]
public sealed record SettingsPeekModifierKeyText(LinkPeekModifier Modifier) : SettingsText;

/// Plain words from a `SpaceQuestionLabel`, such as a confirmation button.
public sealed record SettingsSpaceQuestionText(SpaceQuestionLabel Label) : SettingsText;

/// Words from a `SpaceQuestionLabel` naming one Space.
public sealed record SettingsSpaceQuestionNamedText(SpaceQuestionLabel Label, string Argument) : SettingsText;

/// Words from a `SpaceQuestionLabel` naming two Spaces.
public sealed record SettingsSpaceQuestionPairText(SpaceQuestionLabel Label, string First, string Second) : SettingsText;

/// Words from a `SpaceQuestionLabel` naming a Space and counting its Sub-Spaces.
public sealed record SettingsSpaceQuestionCountText(SpaceQuestionLabel Label, string Argument, int Count) : SettingsText;

/// Words from `SettingsLabel` with no arguments.
public sealed record SettingsLabelText(SettingsLabel Label) : SettingsText;

/// Words from `SettingsLabel` that spell `%lld` for `Count`.
public sealed record SettingsCountText(SettingsLabel Label, int Count) : SettingsText;

/// How the palette arranges its rows, `PaletteLayout.Title`.
public sealed record SettingsPaletteLayoutText(PaletteLayout Layout) : SettingsText;

/// When a space after a provider's shortcut searches it, `SearchProviderSpaceTrigger.Title`.
[LocalizedSource(nameof(SearchProviderSpaceTrigger.Title))]
public sealed record SettingsProviderSpaceTriggerText(SearchProviderSpaceTrigger Trigger) : SettingsText;

/// What a person types for that choice, `SearchProviderSpaceTrigger.Example`.
[LocalizedSource(nameof(SearchProviderSpaceTrigger.Example))]
public sealed record SettingsProviderSpaceTriggerExampleText(SearchProviderSpaceTrigger Trigger) : SettingsText;

/// How much Crest blocks, `ContentBlockingLevel.Title`.
[LocalizedSource(nameof(ContentBlockingLevel.Title))]
public sealed record SettingsContentBlockingLevelText(ContentBlockingLevel Level) : SettingsText;

/// What a blocking level does, `ContentBlockingLevel.Summary`.
[LocalizedSource(nameof(ContentBlockingLevel.Summary))]
public sealed record SettingsContentBlockingLevelSummaryText(ContentBlockingLevel Level) : SettingsText;

/// What a background tab keeps doing, `BackgroundPageActivity.Title`.
public sealed record SettingsBackgroundPageActivityText(BackgroundPageActivity Activity) : SettingsText;

/// Words from `SettingsLabel` that spell two `%@` placeholders for `First` and `Second`.
public sealed record SettingsLabelPairText(SettingsLabel Label, string First, string Second) : SettingsText;

#endregion

#region Values

/// A number or a fraction shown as a percentage, in `Style`.
public sealed record SettingsNumberText(double Value, NumberTextStyle Style) : SettingsText;

#endregion
