namespace CrestCore.Contracts;

/// What a utility list shows when `Sections` is empty: the SF Symbol, title and
/// description for either no search results, no filtered items, or an empty list.
/// Matches the Mac's `BrowserUtilityListEmptyPresentation`.
public sealed record UtilityEmptyState(string Symbol, string Title, string Description);

/// One row of a utility list, carrying its resolved presentation and the
/// underlying record for its surface.
public sealed record UtilityListRow(
    UtilitySurface Surface,
    Guid Id,
    DateTimeOffset Date,
    string Title,
    string Subtitle,
    string? SubtitleSymbol,
    StatusTone? SubtitleTone,
    string AccessibilityLabel,
    string? TrailingSymbol,
    ArchivedTabState? ArchivedTab,
    HistoryEntryState? HistoryEntry,
    DownloadRowPresentation? Download);

/// One time-grouped section of rows in a utility list.
public sealed record UtilityListSection(
    string Id,
    UtilityTimeSection TimeSection,
    string Title,
    int? Count,
    DateTimeOffset? MonthDate,
    DateTimeOffset SortDate,
    IReadOnlyList<UtilityListRow> Rows);

/// The core's answer for a Space's utility list: the resolved surface and
/// normalized filter, the time-grouped rows newest first, and the empty-state
/// presentation when no rows match.
public sealed record UtilityListAnswer(
    UtilitySurface Surface,
    UtilityFilter Filter,
    IReadOnlyList<UtilityListSection> Sections,
    UtilityEmptyState? EmptyState) {
    #region Variables

    [Localized]
    public string NoResultsTitle => "No Results";

    [Localized]
    public string NoFilteredItemsDescription => "No items match the selected filter.";

    [Localized]
    public string ClearSearchLabel => "Clear";

    #endregion
}
