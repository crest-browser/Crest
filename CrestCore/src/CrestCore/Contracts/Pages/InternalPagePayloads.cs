namespace CrestCore.Contracts;

[PagePayload]
public sealed record DefaultBrowserStatusPage(DefaultBrowserDisplay Display, string? Detail, bool IsChecking);

[PagePayload]
public sealed record HomePageSnapshot(DefaultBrowserStatusPage Status, SearchProvider Default,
    IReadOnlyList<SearchProvider> DefaultChoices, ContentBlockingLevel Level, bool IsCustomized);

[PagePayload]
public sealed record GeneralPageSnapshot(DefaultBrowserStatusPage Status, double Border, double Radius, PaintedLook? Space, int Revision);

[PagePayload]
public sealed record AboutPageSnapshot(string Version, string Build, string Identifier, string Icon);

[PagePayload]
public sealed record AccentPageSnapshot(BrandColor Space, BrandColor? Custom);

[PagePayload]
public sealed record TidyPageSnapshot(bool Checked, bool Enabled, string Text);

[PagePayload]
public sealed record SearchPageSnapshot(Guid WorkspaceId, PalettePreferences Palette, SearchCatalogChanged Catalog);

[PagePayload]
public sealed record FiltersPageSnapshot(FilterLists Lists, BlockingSiteList Sites, bool Updating);

[PagePayload]
public sealed record ImportPageSnapshot(bool Working, bool Looked, bool Reading, string? Failure, bool CanRetry,
    IReadOnlyList<ImportPageSource> Sources);

public sealed record ImportPageSource(ImportSource Application, string Title, bool Selected, string? Detail);

[PagePayload]
public sealed record ImportPageSelection(int Index, ImportSource Application);

[PagePayload]
public sealed record ImportPagePreview(string Title, Guid? Shown);

[PagePayload]
public sealed record SpacePageDraft(Guid SpaceId, bool First, SpaceCustomization Customization, bool IncludesTiles);
