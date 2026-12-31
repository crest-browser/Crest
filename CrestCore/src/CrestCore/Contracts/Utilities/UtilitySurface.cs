using CrestCore.Application;

namespace CrestCore.Contracts;

/// A utility list a Space shows: its archive, its history, its downloads, or
/// its Library, which lists all three on one timeline. Each surface carries
/// its presentation, the filters it offers and how it collects its entries.
/// `All` is append-only, since a surface travels as its index.
public sealed class UtilitySurface {
    #region Static Variables

    public static readonly UtilitySurface Archive = new(
        name: "archive",
        command: BrowserCommand.ShowArchive,
        searchPrompt: "Search Archive…",
        spaceSearchPromptFormat: "Search %@ Archive",
        libraryViewRank: 2,
        emptyTitle: "No Archived Tabs",
        emptyDescription: "Closed and automatically cleaned tabs from this Space appear here.",
        noResultsFormat: "No archived tabs in this Space match “%@”.",
        filterLabel: "Filter Archive",
        fields: [LibraryField.Website, LibraryField.Date, LibraryField.Title, LibraryField.Address, LibraryField.Reason],
        filters: [UtilityFilter.Everything, .. UtilityFilter.Archive],
        collect: context => UtilityEntry.FromArchive(context.Space));

    public static readonly UtilitySurface History = new(
        name: "history",
        command: BrowserCommand.ShowHistory,
        searchPrompt: "Search History…",
        spaceSearchPromptFormat: "Search %@ History",
        libraryViewRank: 1,
        emptyTitle: "No History",
        emptyDescription: "Completed visits from this Space appear here and remain separate from every other Space.",
        noResultsFormat: "No history entries in this Space match “%@”.",
        filterLabel: "Filter History",
        fields: [LibraryField.Website, LibraryField.Date, LibraryField.Title, LibraryField.Address, LibraryField.Visits],
        filters: [UtilityFilter.Everything, .. UtilityFilter.Recent],
        collect: context => [.. context.Session.GroupHistory(context.Space).Select(UtilityEntry.FromHistory)]);

    public static readonly UtilitySurface Downloads = new(
        name: "downloads",
        command: BrowserCommand.ShowDownloads,
        badgeSymbol: "arrow.down",
        searchPrompt: "Search Downloads…",
        spaceSearchPromptFormat: "Search %@ Downloads",
        libraryViewRank: 3,
        emptyTitle: "No Downloads",
        emptyDescription: "Downloads from this Space appear here.",
        noResultsFormat: "No downloads in this Space match “%@”.",
        filterLabel: "Filter Downloads",
        fields: [LibraryField.Website, LibraryField.Date, LibraryField.Title, LibraryField.Status, LibraryField.FileType],
        filters: [UtilityFilter.Everything, .. UtilityFilter.Downloads],
        collect: context => [.. context.Downloads
            .Where(download => download.ProfileId == context.Space.ProfileId)
            .DistinctBy(download => download.Id)
            .Select(download => UtilityEntry.FromDownload(download, context.Platform))]);

    /// Everything the Space keeps on one timeline: its archive, its history
    /// and its downloads. A page closed into the archive is listed once, as
    /// the archived tab that brings it back, rather than again as a visit to
    /// the same address.
    public static readonly UtilitySurface Library = new(
        name: "library",
        command: BrowserCommand.ToggleLibrary,
        searchPrompt: "Search Library…",
        spaceSearchPromptFormat: "Search %@ Library",
        libraryViewTitle: "All",
        libraryViewRank: 0,
        emptyTitle: "Nothing Here Yet",
        emptyDescription: "Pages you visit, tabs you close and files you download in this Space appear here.",
        noResultsFormat: "Nothing in this Space matches “%@”.",
        filterLabel: "Filter Library",
        fields: LibraryField.All,
        filters: [UtilityFilter.Everything, .. UtilityFilter.Recent],
        collect: null);

    /// Every surface, in the order it travels.
    public static IReadOnlyList<UtilitySurface> All { get; } = [Archive, History, Downloads, Library];

    /// The lists the Library button's menu opens on their own, in its order.
    internal static IReadOnlyList<UtilitySurface> Lists { get; } = [.. All.Where(surface => !surface.GathersLists)];

    /// The Library and then its lists, in the order its picker offers them.
    internal static IReadOnlyList<UtilitySurface> Views { get; } = [.. All.OrderBy(surface => surface.LibraryViewRank)];

    #endregion

    #region Variables

    /// A list collects its own entries. The Library gathers the lists instead.
    private readonly Func<UtilityListContext, IReadOnlyList<UtilityEntry>>? collect;

    public string Name { get; }

    /// The command that opens this view, or puts it away while it shows.
    public BrowserCommand Command { get; }

    /// The window marks the Library and the list it shows as open.
    public IReadOnlyList<CommandSwitch> Switches =>
        [.. Views.Where(view => view.Includes(this)).Select(view => view.Command.Turns).OfType<CommandSwitch>()];

    [Localized]
    public string Title => Command.ShortTitle ?? Command.Title;

    /// The SF Symbol for the surface.
    public string Symbol => Command.Symbol;

    /// The mark on a Library record. For downloads the disc supplies the circle.
    public string BadgeSymbol { get; }

    [Localized]
    public string SearchPrompt { get; }

    /// The prompt of a search that names the Space it searches beside that
    /// Space's crest, with `%@` standing for the Space's name.
    [Localized]
    public string SpaceSearchPromptFormat { get; }

    /// What the Library's view picker calls the surface: "All" for the
    /// Library itself, beside its lists.
    [Localized]
    public string LibraryViewTitle { get; }

    /// Where the Library's view picker offers the surface, the Library first
    /// and then its lists.
    public int LibraryViewRank { get; }

    [Localized]
    public string EmptyTitle { get; }

    [Localized]
    public string EmptyDescription { get; }

    /// The no-results sentence with `%@` standing for the search text.
    [Localized]
    public string NoResultsFormat { get; }

    [Localized]
    public string FilterLabel { get; }

    /// The filters the surface offers, `Everything` first.
    public IReadOnlyList<UtilityFilter> Filters { get; }

    /// Whether the surface gathers the Space's other lists onto one timeline.
    public bool GathersLists => collect is null;

    /// The other lists whose entries this surface shows.
    public IReadOnlyList<UtilitySurface> Sources => GathersLists ? Lists : [];

    public IReadOnlyList<LibraryField> Fields { get; }

    #endregion

    #region Constructors

    private UtilitySurface(string name, BrowserCommand command, string searchPrompt,
        string spaceSearchPromptFormat, int libraryViewRank, string emptyTitle, string emptyDescription,
        string noResultsFormat, string filterLabel, IReadOnlyList<UtilityFilter> filters,
        IReadOnlyList<LibraryField> fields, Func<UtilityListContext, IReadOnlyList<UtilityEntry>>? collect,
        string? libraryViewTitle = null, string? badgeSymbol = null) {
        Name = name;
        Command = command;
        BadgeSymbol = badgeSymbol ?? Symbol;
        SearchPrompt = searchPrompt;
        SpaceSearchPromptFormat = spaceSearchPromptFormat;
        LibraryViewTitle = libraryViewTitle ?? Title;
        LibraryViewRank = libraryViewRank;
        EmptyTitle = emptyTitle;
        EmptyDescription = emptyDescription;
        NoResultsFormat = noResultsFormat;
        FilterLabel = filterLabel;
        Filters = filters;
        Fields = fields;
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

    internal bool Includes(UtilitySurface source) => this == source || Sources.Contains(source);

    /// The entries this surface lists from `context`, before search and filters.
    internal IReadOnlyList<UtilityEntry> Collect(UtilityListContext context) =>
        collect?.Invoke(context) ?? [.. Sources.SelectMany(source => source.Collect(context))];

    #endregion

    #region Actions - Menus

    /// The row of the Library button's menu in `scope`'s Space that opens
    /// this surface on its own, by its title.
    internal MenuRow LibraryMenuRow(MenuSpace scope) => LibraryMenuRow(scope, new MenuUtilitySurfaceTitle(this));

    /// The same row, called what the Library's picker calls this view.
    internal MenuRow LibraryViewRow(MenuSpace scope) => LibraryMenuRow(scope, new MenuLibraryViewTitle(this));

    private MenuActionRow LibraryMenuRow(MenuSpace scope, MenuTitle title) => new(title, new SymbolMenuIcon(Symbol),
        new LibraryListMenuChoice(scope.WorkspaceId, scope.Space.Id, this));

    /// Asks the platform to open this surface on its own.
    internal void Present(CommandTurn turn) => turn.Request(new PresentUtility(this));

    #endregion
}
