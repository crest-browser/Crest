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
        collect: (context, text, entries) => entries.AddRange(UtilityEntry.FromArchive(context.Space, text, context.ArchiveLimit)),
        websites: context => UtilityEntry.ArchivedPages(context.Space).Select(entry => UtilityEntry.HostOf(entry.Tab.Url)));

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
        collect: UtilityEntry.CollectHistory,
        websites: context => context.History.Select(entry => UtilityEntry.HostOf(entry.Url)));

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
        collect: UtilityEntry.CollectDownloads,
        websites: context => context.Downloads.Select(download => download.SourceHost));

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
        collect: null,
        websites: null);

    /// Every surface, in the order it travels.
    public static IReadOnlyList<UtilitySurface> All { get; } = [Archive, History, Downloads, Library];

    /// The lists the Library button's menu opens on their own, in its order.
    internal static IReadOnlyList<UtilitySurface> Lists { get; } = [.. All.Where(surface => !surface.GathersLists)];

    /// The Library and then its lists, in the order its picker offers them.
    internal static IReadOnlyList<UtilitySurface> Views { get; } = [.. All.OrderBy(surface => surface.LibraryViewRank)];

    #endregion

    #region Variables

    /// A list collects its own entries. The Library gathers the lists instead.
    private readonly Action<UtilityListContext, string, List<UtilityEntry>>? collect;
    private readonly Func<UtilityListContext, IEnumerable<string?>>? websites;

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

    /// Whether the surface gathers the Space's other lists onto one timeline.
    public bool GathersLists => collect is null;

    /// The other lists whose entries this surface shows.
    private IReadOnlyList<UtilitySurface> Sources => GathersLists ? Lists : [];

    /// Changes to these sources can change this view and its filter choices.
    public bool ReadsArchive => Includes(Archive);
    public bool ReadsHistory => Includes(History);
    public bool ReadsDownloads => Includes(Downloads);

    internal IReadOnlyList<LibraryField> Fields { get; }

    /// The fields common to all views together, then the view's other fields.
    public IReadOnlyList<IReadOnlyList<LibraryField>> FieldGroups { get; }

    #endregion

    #region Constructors

    private UtilitySurface(string name, BrowserCommand command, string searchPrompt,
        string spaceSearchPromptFormat, int libraryViewRank, string emptyTitle, string emptyDescription,
        string noResultsFormat, string filterLabel, IReadOnlyList<LibraryField> fields,
        Action<UtilityListContext, string, List<UtilityEntry>>? collect,
        Func<UtilityListContext, IEnumerable<string?>>? websites, string? libraryViewTitle = null, string? badgeSymbol = null) {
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
        Fields = fields;
        FieldGroups = [.. fields.GroupBy(field => field.SuggestsHosts || field.OffersRange).Select(group => group.ToArray())];
        this.collect = collect;
        this.websites = websites;
    }

    #endregion

    #region Actions - Lookup

    public static UtilitySurface? Named(string? name) => All.FirstOrDefault(surface => surface.Name == name);

    #endregion

    #region Actions - Presentation

    internal bool Includes(UtilitySurface source) => this == source || Sources.Contains(source);

    /// Each source adds its text matches directly to one list owned by the query.
    internal void Collect(UtilityListContext context, string text, List<UtilityEntry> entries) {
        if (GathersLists && text.Length == 0) {
            int archive = Math.Min(context.Space.ArchivedTabs.Count, context.ArchiveLimit ?? int.MaxValue);
            entries.EnsureCapacity(archive + context.History.Count + context.Downloads.Count);
        }
        collect?.Invoke(context, text, entries);
        foreach (var source in Sources) source.Collect(context, text, entries);
    }

    /// The hosts the list's entries name, even when another filter hides them.
    internal IEnumerable<string?> Websites(UtilityListContext context) =>
        websites?.Invoke(context) ?? Sources.SelectMany(source => source.Websites(context));

    #endregion

    #region Actions - Menus

    /// The row of the Library button's menu in `scope`'s Space that opens
    /// this surface on its own, by its title.
    internal MenuRow LibraryMenuRow(MenuSpace scope) => LibraryMenuRow(scope, new MenuUtilitySurfaceTitle(this));

    /// The same row, called what the Library's picker calls this view.
    internal MenuRow LibraryViewRow(MenuSpace scope) => LibraryMenuRow(scope, new MenuLibraryViewTitle(this));

    private MenuActionRow LibraryMenuRow(MenuSpace scope, MenuTitle title) => new(title, new SymbolMenuIcon(Symbol),
        new LibraryListMenuChoice(scope.WorkspaceId, scope.Space.Id, this));

    /// The switches that light a button also decide what pressing it does.
    /// Every view lights the whole Library. Only History lights History.
    internal void Toggle(CommandTurn turn) =>
        turn.Request(new SetLibraryView(this, IsOpen: Command.Turns is not { } button || turn.Place.IsOn(button) != true));

    /// Asks the platform to open this surface on its own.
    internal void Present(CommandTurn turn) => turn.Request(new SetLibraryView(this, IsOpen: true, RevealsSidebar: true));

    #endregion
}
