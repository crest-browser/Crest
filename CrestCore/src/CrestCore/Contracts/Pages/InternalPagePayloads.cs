namespace CrestCore.Contracts;

[PagePayload]
public sealed record DefaultBrowserStatusPage(DefaultBrowserDisplay Display, string? Detail, bool IsChecking);

[PagePayload]
public sealed record HomePageSnapshot(DefaultBrowserStatusPage Status, SearchProvider Default,
    IReadOnlyList<SearchProvider> DefaultChoices, ContentBlockingLevel Level, bool IsCustomized);

[PagePayload]
public sealed record FiltersPageSnapshot(FilterLists Lists, BlockingSiteList Sites, bool Updating);

[PagePayload]
public sealed record ImportPageSnapshot(bool Working, bool Looked, bool Reading, string? Failure,
    int SpaceCount, int TabCount, IReadOnlyList<ImportPageSource> Sources);

/// <summary>
/// A browser on the Bring Tabs page. <paramref name="Icon"/> is the browser's own app icon as a Base64 PNG, or null
/// where the host has none and the page draws the source's symbol.
/// </summary>
public sealed record ImportPageSource(ImportSource Application, string Title, bool Selected, string? Icon);

[PagePayload]
public sealed record ImportPageSelection(int Index, ImportSource Application);

[PagePayload]
public sealed record ImportPagePreview(string Title, Guid? Shown);

[PagePayload]
public sealed record SpacePageDraft(Guid SpaceId, bool First, SpaceCustomization Customization, bool IncludesTiles);
