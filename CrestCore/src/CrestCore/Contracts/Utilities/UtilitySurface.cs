namespace CrestCore.Contracts;

/// A utility list a Space shows: its archive, its history or its downloads.
/// Each surface carries its presentation, the filters it offers and how it
/// collects its entries. Matches the Mac's `BrowserUtilitySurface`. `All` is
/// append-only, since a surface travels as its index.
public sealed class UtilitySurface {
    #region Types

    /// Each platform presents a surface's rows with its own view, so the one
    /// pairing table keys on the kind.
    public enum Kinds { Archive, History, Downloads }

    #endregion

    #region Static Variables

    public static readonly UtilitySurface Archive = new(
        Kinds.Archive,
        name: "archive",
        title: "Archive",
        symbol: "archivebox",
        searchPrompt: "Search Archive…",
        emptyTitle: "No Archived Tabs",
        emptyDescription: "Closed and automatically cleaned tabs from this Space appear here.",
        noResultsFormat: "No archived tabs in this Space match “%@”.",
        filterLabel: "Filter Archive",
        filters: [UtilityFilter.Everything, .. UtilityFilter.Archive],
        collect: context => [.. context.Space.ArchivedTabs
            .Where(archived => archived.Tab.Surface != TabSurface.StartPage)
            .Select(UtilityEntry.FromArchive)]);

    public static readonly UtilitySurface History = new(
        Kinds.History,
        name: "history",
        title: "History",
        symbol: "clock.arrow.circlepath",
        searchPrompt: "Search History…",
        emptyTitle: "No History",
        emptyDescription: "Completed visits from this Space appear here and remain separate from every other Space.",
        noResultsFormat: "No history entries in this Space match “%@”.",
        filterLabel: "Filter History",
        filters: [UtilityFilter.Everything, .. UtilityFilter.History],
        collect: context => [.. context.Session.GroupHistory(context.Space).Select(UtilityEntry.FromHistory)],
        clearActionTitle: "Clear History",
        clearActionSymbol: "trash");

    public static readonly UtilitySurface Downloads = new(
        Kinds.Downloads,
        name: "downloads",
        title: "Downloads",
        symbol: "arrow.down.circle",
        searchPrompt: "Search Downloads…",
        emptyTitle: "No Downloads",
        emptyDescription: "Downloads from this Space appear here.",
        noResultsFormat: "No downloads in this Space match “%@”.",
        filterLabel: "Filter Downloads",
        filters: [UtilityFilter.Everything, .. UtilityFilter.Downloads],
        collect: context => [.. context.Downloads
            .Where(download => download.ProfileId == context.Space.ProfileId)
            .DistinctBy(download => download.Id)
            .Select(download => UtilityEntry.FromDownload(download, context.Platform))]);

    /// The surfaces, in the order the switcher offers them.
    public static IReadOnlyList<UtilitySurface> All { get; } = [Archive, History, Downloads];

    #endregion

    #region Variables

    private readonly Func<UtilityListContext, IReadOnlyList<UtilityEntry>> collect;

    public Kinds Kind { get; }
    public string Name { get; }

    [Localized]
    public string Title { get; }

    /// The SF Symbol for the surface.
    public string Symbol { get; }

    [Localized]
    public string SearchPrompt { get; }

    [Localized]
    public string EmptyTitle { get; }

    [Localized]
    public string EmptyDescription { get; }

    /// The no-results sentence with `%@` standing for the search text.
    [Localized]
    public string NoResultsFormat { get; }

    [Localized]
    public string FilterLabel { get; }

    /// The filters the surface's menu offers, `Everything` first.
    public IReadOnlyList<UtilityFilter> Filters { get; }

    /// The destructive action the filter menu appends, or null when it has none.
    [Localized]
    public string? ClearActionTitle { get; }

    /// The SF Symbol beside `ClearActionTitle`, or null when there is none.
    public string? ClearActionSymbol { get; }

    /// Whether the filter menu also offers to clear the Space's history.
    public bool ClearsHistory => ClearActionTitle is not null;

    #endregion

    #region Constructors

    private UtilitySurface(Kinds kind, string name, string title, string symbol, string searchPrompt, string emptyTitle,
        string emptyDescription, string noResultsFormat, string filterLabel, IReadOnlyList<UtilityFilter> filters,
        Func<UtilityListContext, IReadOnlyList<UtilityEntry>> collect, string? clearActionTitle = null,
        string? clearActionSymbol = null) {
        Kind = kind;
        Name = name;
        Title = title;
        Symbol = symbol;
        SearchPrompt = searchPrompt;
        EmptyTitle = emptyTitle;
        EmptyDescription = emptyDescription;
        NoResultsFormat = noResultsFormat;
        FilterLabel = filterLabel;
        Filters = filters;
        ClearActionTitle = clearActionTitle;
        ClearActionSymbol = clearActionSymbol;
        this.collect = collect;
    }

    #endregion

    #region Actions - Lookup

    public static UtilitySurface? Named(string? name) => All.FirstOrDefault(surface => surface.Name == name);

    #endregion

    #region Actions - Presentation

    /// `filter` when this surface offers it, and otherwise `UtilityFilter.Everything`.
    public UtilityFilter NormalizeFilter(UtilityFilter? filter) =>
        filter is not null && Filters.Contains(filter) ? filter : UtilityFilter.Everything;

    /// The entries this surface lists from `context`, before search and filters.
    internal IReadOnlyList<UtilityEntry> Collect(UtilityListContext context) => collect(context);

    /// The no-results description for a trimmed `query`.
    internal string FormatNoResults(string query) => NoResultsFormat.Replace("%@", query, StringComparison.Ordinal);

    #endregion
}
