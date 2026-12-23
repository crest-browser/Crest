namespace CrestCore.Contracts;

#region Types

/// How many grid units a piece may take in one form, the size it takes when
/// placed, and whether it may grow into the room its region has left, which
/// it starts doing unless its component says otherwise. A side
/// counts units down its column and a bar or row counts them across; one unit
/// is a button's cell, `LayoutPieceKind.UnitPoints`, and pinned tabs count
/// rows of tiles down a wide side and tiles down a rail.
public sealed record LayoutSpan(int Minimum, int Standard, int Maximum, bool Grows) {
    #region Actions - Bounds

    /// Whether a piece may take `units` in this form.
    public bool Holds(int units) => units >= Minimum && units <= Maximum;

    #endregion
}

#endregion

/// A kind of piece the window's chrome is built from. Each kind says what it
/// is called and what it does, what it is to the window and what its button
/// runs, how it sizes in a side and in a bar, whether every layout must keep
/// it, what the editor says is true of it, and in which order a row that
/// runs out of room folds it into its overflow menu. A control is a fixed-size button that sits in a bar or in a
/// button row of a side. The device store spells a kind as its `Name`, so a
/// name never changes, and a kind travels as its index in `All`, so `All` is
/// append-only.
public sealed class LayoutPieceKind {
    #region Static Variables

    /// The window's close, minimize and zoom buttons. Every layout keeps them
    /// once, at the start of the window's top edge.
    public static readonly LayoutPieceKind WindowButtons = new(name: "windowButtons", title: "Window Buttons",
        symbol: "circle.grid.3x1",
        summary: "Close, minimize and zoom the window.",
        role: LayoutPieceRole.WindowControls,
        missing: LayoutProblem.MissingWindowButtons, controlUnits: 2, foldPriority: 0, hasRailForm: false, keepsWindowCorner: true);

    public static readonly LayoutPieceKind Back = new(name: "back", title: "Back",
        summary: "Goes back to the page before.",
        role: LayoutPieceRole.Command, command: LayoutCommand.GoBack,
        controlUnits: 1, foldPriority: 11);

    public static readonly LayoutPieceKind Forward = new(name: "forward", title: "Forward",
        summary: "Goes forward to the page after.",
        role: LayoutPieceRole.Command, command: LayoutCommand.GoForward,
        controlUnits: 1, foldPriority: 10);

    public static readonly LayoutPieceKind Reload = new(name: "reload", title: "Reload",
        summary: "Loads the page again, or stops it loading.",
        role: LayoutPieceRole.Command, command: LayoutCommand.ReloadOrStop,
        controlUnits: 1, foldPriority: 3);

    /// Docks and hides the side that holds the open tabs.
    public static readonly LayoutPieceKind SidebarButton = new(name: "sidebarButton", title: "Sidebar Button",
        summary: "Shows or hides the sidebar, as ⌘S does.",
        role: LayoutPieceRole.Command, command: LayoutCommand.ToggleSidebar, trailingSymbol: "sidebar.right",
        controlUnits: 1, foldPriority: 1, keepsWindowCorner: true);

    /// The site's controls: its permissions, identity and passwords. A layout
    /// without an address field keeps it, so a site can always ask.
    public static readonly LayoutPieceKind SiteControls = new(name: "siteControls", title: "Site Controls",
        symbol: "slider.horizontal.3",
        summary: "The site’s permissions, identity and passwords.",
        role: LayoutPieceRole.Command, command: LayoutCommand.ShowSiteControls,
        controlUnits: 1, foldPriority: 0);

    /// The address field, which opens the command palette in place.
    public static readonly LayoutPieceKind AddressField = new(name: "addressField", title: "Address Field",
        symbol: "magnifyingglass",
        summary: "Where the page’s address shows. Click it to search or go somewhere new.",
        role: LayoutPieceRole.AddressField,
        side: new(1, 1, 1, false), bar: new(5, 8, 16, true), sideColumns: 3, minimumWidth: 130, foldPriority: 0,
        holdsButtons: true);

    /// The Space's pinned tabs, which slide with their Space.
    public static readonly LayoutPieceKind PinnedTabs = new(name: "pinnedTabs", title: "Pinned Tabs", symbol: "pin",
        summary: "The tabs you pin in this Space, as tiles.",
        role: LayoutPieceRole.PinnedTiles,
        side: new(1, 2, 4, true), rail: new(1, 4, 12, false), bar: new(3, 5, 11, false), sideColumns: 2, minimumWidth: 80,
        foldPriority: 6, isPerSpace: true, spansBarRows: true, hidesWhenEmpty: true);

    /// The Space's open tabs, folders and Split Views: in a side, the Space's
    /// title and menu over its saved and open tabs, which the title folds
    /// away; in a bar, a strip of chips. Every layout keeps it once.
    public static readonly LayoutPieceKind OpenTabs = new(name: "openTabs", title: "Open Tabs", symbol: "list.bullet.rectangle",
        summary: "The Space’s open tabs, folders and Split Views.",
        role: LayoutPieceRole.TabList,
        missing: LayoutProblem.MissingOpenTabs, side: new(2, 4, 14, true), bar: new(5, 11, 40, true), sideColumns: 4, minimumWidth: 160,
        foldPriority: 0, isPerSpace: true);

    public static readonly LayoutPieceKind SpaceSwitcher = new(name: "spaceSwitcher", title: "Space Switcher",
        symbol: "square.stack",
        summary: "Every Space, to switch to in one click.",
        role: LayoutPieceRole.SpaceSwitcher,
        side: new(1, 1, 4, false), bar: new(3, 5, 16, true), sideColumns: 2, minimumWidth: 80, foldPriority: 5);

    /// The extensions the Space pinned, where the engine runs extensions,
    /// which slide with their Space: a cell each, as a button stands. Its
    /// size is the most it takes: rows of its columns down a wide side,
    /// cells down a rail, columns across a bar or a row.
    public static readonly LayoutPieceKind PinnedExtensions = new(name: "pinnedExtensions", title: "Pinned Extensions",
        symbol: "puzzlepiece.extension",
        summary: "The extensions you pin in this Space, a cell each.",
        role: LayoutPieceRole.PinnedCells,
        side: new(1, 2, 4, false), rail: new(1, 4, 12, false), bar: new(1, 6, 11, false), sideColumns: 1, minimumWidth: Span(1),
        foldPriority: 7, isPerSpace: true, spansBarRows: true, hidesWhenEmpty: true);

    public static readonly LayoutPieceKind NewTab = new(name: "newTab", title: "New Tab",
        summary: "Opens a new tab in this Space.",
        role: LayoutPieceRole.Command, command: LayoutCommand.OpenNewTab,
        controlUnits: 1, foldPriority: 2);

    /// Opens the Library: the Space's archive, history and downloads.
    public static readonly LayoutPieceKind Library = new(name: "library", title: "Library", symbol: "books.vertical",
        summary: "Opens the Library: this Space’s archive, history and downloads.",
        role: LayoutPieceRole.Command, command: LayoutCommand.ToggleLibrary,
        controlUnits: 1, foldPriority: 2);

    /// Lays every Space out over the window, as Show Spaces does.
    public static readonly LayoutPieceKind SpaceManager = new(name: "spaceManager", title: "Space Manager",
        summary: "Lays every Space out over the window.",
        role: LayoutPieceRole.Command, command: LayoutCommand.ShowSpaceManager,
        controlUnits: 1, foldPriority: 2);

    public static readonly LayoutPieceKind Downloads = new(name: "downloads", title: "Downloads",
        summary: "Opens your downloads in the Library. New files gather on it.",
        role: LayoutPieceRole.Command, command: LayoutCommand.ShowDownloads,
        controlUnits: 1, foldPriority: 2);

    /// Shares the shown page's cleaned link.
    public static readonly LayoutPieceKind Share = new(name: "share", title: "Share",
        summary: "Shares the page’s link, cleaned of trackers.",
        role: LayoutPieceRole.Command, command: LayoutCommand.SharePage,
        controlUnits: 1, foldPriority: 2);

    /// The widgets that show while they have something to show, such as a
    /// waiting update and what's playing in a tab, as one deck: newest in
    /// front, its dots stepping between them. Down a side it is the deck's
    /// card; across a bar, the front widget's field-tall capsule, which may
    /// be made wider; in a rail, a cell that opens its card. Every layout
    /// keeps it, as no one can turn the update's card off, so a waiting
    /// update always has somewhere to show.
    public static readonly LayoutPieceKind Widgets = new(name: "widgets", title: "Widgets", symbol: "rectangle.stack",
        summary: "What’s playing, a waiting update and other widgets, as one deck.",
        role: LayoutPieceRole.WidgetDeck,
        missing: LayoutProblem.MissingWidgets, side: new(1, 1, 1, false), bar: new(4, 5, 8, false), sideColumns: 4, minimumWidth: 120,
        foldPriority: 8, isConditional: true, spansBarRows: true, hidesWhenEmpty: true);

    /// Empty room that pushes pieces apart, drawn only while editing. It is
    /// also somewhere to drag the window by.
    public static readonly LayoutPieceKind FlexibleSpace = new(name: "flexibleSpace", title: "Flexible Space",
        symbol: "arrow.left.and.right",
        summary: "Empty room that pushes pieces apart, seen only while editing. You can drag the window by it.",
        role: LayoutPieceRole.EmptyRoom,
        allowsMany: true, side: new(1, 1, 6, true), bar: new(1, 1, 8, true), sideColumns: 1, minimumWidth: 0, foldPriority: 0);

    /// The shown Space as a field, the address field's shape, that grows
    /// into a list of every Space under its profile to pick from: one row
    /// across a side's row, a bar or a side's column, and a crest in a cell
    /// down a rail or under three columns. A layout may keep it beside the
    /// Space Switcher or instead of it.
    public static readonly LayoutPieceKind SpaceSelector = new(name: "spaceSelector", title: "Space Selector",
        symbol: "chevron.up.chevron.down",
        summary: "The shown Space. Click it for a list of every Space to pick from.",
        role: LayoutPieceRole.SpaceSelector,
        side: new(1, 1, 1, false), rail: new(1, 1, 1, false), bar: new(1, 5, 8, true), sideColumns: 1, minimumWidth: Span(1),
        foldPriority: 5);

    /// Copies the page's address as a link, cleaned of what tracks a person.
    public static readonly LayoutPieceKind CopyLink = new(name: "copyLink", title: "Copy Link",
        summary: "Copies the page’s link, cleaned of trackers.",
        role: LayoutPieceRole.Command, command: LayoutCommand.CopyLink,
        controlUnits: 1, foldPriority: 2);

    /// Opens the shown Space's Library on its archive of closed tabs, or
    /// closes it.
    public static readonly LayoutPieceKind Archive = new(name: "archive", title: "Archive",
        summary: "Opens this Space’s archive of closed tabs.",
        role: LayoutPieceRole.Command, command: LayoutCommand.ShowArchive,
        controlUnits: 1, foldPriority: 2);

    /// Opens the shown Space's Library on its history, or closes it.
    public static readonly LayoutPieceKind History = new(name: "history", title: "History",
        summary: "Opens this Space’s history.",
        role: LayoutPieceRole.Command, command: LayoutCommand.ShowHistory,
        controlUnits: 1, foldPriority: 2);

    /// Opens the list of every extension the shown Space has, where the
    /// engine runs extensions: each runs, pins and holds its menu there, with
    /// Manage Extensions at its foot.
    public static readonly LayoutPieceKind Extensions = new(name: "extensions", title: "Extensions",
        symbol: "puzzlepiece.extension",
        summary: "Lists this Space’s extensions, to run, pin and manage them.",
        role: LayoutPieceRole.Command, command: LayoutCommand.ListExtensions,
        controlUnits: 1, foldPriority: 2);

    /// Back, Forward and Reload close together as one piece, each of which
    /// it may leave out. A layout may stand them on their own instead.
    public static readonly LayoutPieceKind Navigation = new(name: "navigation", title: "Navigation",
        symbol: "chevron.left.chevron.right",
        summary: "Back, Forward and Reload, close together.",
        role: LayoutPieceRole.Navigation,
        controlUnits: 2, foldPriority: 11, gathers: [Back, Forward, Reload]);

    public static IReadOnlyList<LayoutPieceKind> All { get; } = [
        WindowButtons, Back, Forward, Reload, SidebarButton, SiteControls, AddressField, PinnedTabs, OpenTabs, SpaceSwitcher,
        PinnedExtensions, NewTab, Library, SpaceManager, Downloads, Share, Widgets, FlexibleSpace, SpaceSelector, CopyLink,
        Archive, History, Extensions, Navigation
    ];

    /// One grid unit, in points: a button's cell, as today's sidebar draws
    /// its buttons.
    public const double UnitPoints = 30;

    /// The room between two grid units side by side, in points, as today's
    /// sidebar sets its buttons apart.
    public const double GapPoints = 1;

    /// A row of chrome, in points: as tall as the window's title bar, its
    /// cells on the window buttons' line.
    public const double RowPoints = 48;

    /// How tall a field stands in its row, in points: the address field and
    /// the Space switcher's capsule.
    public const double FieldPoints = 36;

    /// The room from a wide side's full-width pieces to its edges, in
    /// points. The room between them down the side follows the person's
    /// sidebar spacing, as today's sidebar does.
    public const double SideInsetPoints = 8;

    #endregion

    #region Variables

    public string Name { get; }

    /// What the piece is called in the editor's gallery and its menus.
    [Localized]
    public string Title { get; }

    /// The SF Symbol that stands for the piece, and the icon a rail draws:
    /// for a button the menu bar runs too, that command's.
    public string Symbol { get; }

    /// What the piece is and does, which the editor shows under its name.
    [Localized]
    public string Summary { get; }

    /// Whether every layout keeps exactly one.
    public bool IsRequired => Missing is not null;

    /// The rule a layout without the piece breaks, or null for a piece a
    /// layout may leave out.
    internal LayoutProblem? Missing { get; }

    /// Whether a layout may hold more than one.
    public bool AllowsMany { get; }

    /// How many grid units a control takes across its row, or null for a
    /// piece that sizes in units of its own: one square cell for a button,
    /// two for the window's buttons and at the most for the page's own
    /// buttons together. A control sits in a bar or a button row
    /// only.
    public int? ControlUnits { get; }

    /// How the piece sizes on its own in a wide side's column, or null when it
    /// goes in a row there.
    public LayoutSpan? Side { get; }

    /// How the piece sizes on its own down a rail: as down a wide side, but
    /// for the pinned tabs, which count rows of tiles across a wide side and
    /// tiles down a rail.
    public LayoutSpan? Rail { get; }

    /// How the piece sizes in a bar or a row, or null for a control.
    public LayoutSpan? Bar { get; }

    /// The fewest of a wide side's columns the piece narrows to, so that
    /// another stands beside it, or zero for a piece that always takes the
    /// side's whole width.
    public int SideColumns { get; }

    /// The narrowest the piece draws in a bar or row, in points, before its
    /// row folds it away.
    public double MinimumWidth { get; }

    /// The order a full row folds pieces into its overflow menu: lower folds
    /// first, and zero last of all.
    public int FoldPriority { get; }

    /// Whether the piece has a form for a rail, which draws it as an icon.
    public bool HasRailForm { get; }

    /// Whether the piece shows the shown Space's own content, which slides
    /// with the Space when it changes.
    public bool IsPerSpace { get; }

    /// Whether the piece shows only while it has something to show, such as
    /// media playing.
    public bool IsConditional { get; }

    /// Whether the piece holds buttons at its ends, as the address field does.
    public bool HoldsButtons { get; }

    /// The kinds of button the piece gathers into one, in the order it
    /// stands them, each of which it may leave out; none for any other.
    public IReadOnlyList<LayoutPieceKind> Gathers { get; }

    /// Whether the piece takes no room while it has nothing to show, as the
    /// Space's pins while it has none and the widgets while none has
    /// anything to show. The editor draws where it goes all the same.
    public bool HidesWhenEmpty { get; }

    /// Whether the piece has a form that takes both rows of a two-row bar:
    /// the widgets' card, and the pins' cells in two rows, as they may stand
    /// in more than one row down a side.
    public bool SpansBarRows { get; }

    /// Whether the piece keeps its place in the window's corner as the
    /// sidebar that leads with it comes and goes, as the window's buttons and
    /// the sidebar's own button do: a top bar holds it there while the
    /// sidebar hides.
    public bool KeepsWindowCorner { get; }

    /// What the piece is to the window, which says how it stands among the
    /// others and how each platform draws it.
    public LayoutPieceRole Role { get; }

    /// What the piece's button does, for a piece that is a button; nil for
    /// any other.
    public LayoutCommand? Command { get; }

    /// The SF Symbol the piece draws instead beside a side on the window's
    /// right, where it points at that side, or nil to draw `Symbol` there.
    public string? TrailingSymbol { get; }

    /// Whether a row's More menu does what the piece does once the row folds
    /// it away.
    public bool OffersMenuRow => Role.OffersMenuRow && (Command?.WorksFromMenu ?? true);

    /// Whether a piece that holds buttons may hold this one: a one-cell
    /// button.
    public bool FitsInField => ControlUnits == 1;

    /// Whether a row of buttons down a side takes the piece: a button, or
    /// one that stands a row tall there.
    public bool SharesRows => IsControl || (Side is { Minimum: 1 } && !Role.StandsAsCard && !Role.StandsAsPins);

    /// Whether the piece is a fixed-size control.
    internal bool IsControl => ControlUnits is not null;

    /// What is true of the piece wherever it stands, which the editor lists
    /// under its settings.
    public IReadOnlyList<LayoutPieceTrait> Traits => [.. LayoutPieceTrait.All.Where(trait => trait.Describes(this))];

    #endregion

    #region Constructors

    private LayoutPieceKind(string name, string title, string summary, LayoutPieceRole role, string? symbol = null,
        LayoutCommand? command = null, string? trailingSymbol = null, LayoutProblem? missing = null, bool allowsMany = false,
        int? controlUnits = null, LayoutSpan? side = null, LayoutSpan? rail = null, LayoutSpan? bar = null, int sideColumns = 0,
        double? minimumWidth = null, int foldPriority = 0, bool hasRailForm = true, bool isPerSpace = false,
        bool isConditional = false, bool holdsButtons = false, bool spansBarRows = false, bool hidesWhenEmpty = false,
        bool keepsWindowCorner = false, IReadOnlyList<LayoutPieceKind>? gathers = null) {
        // A button runs a command; nothing else does.
        if (role == LayoutPieceRole.Command != command is not null)
            throw new InvalidOperationException($"{name}: a button names its command, and only a button does.");
        // A button the menu bar runs too draws the menu bar's symbol; every
        // other piece names its own.
        if (symbol is null == command?.Shortcut is null)
            throw new InvalidOperationException($"{name}: a piece names its symbol unless it runs a menu bar command.");
        Name = name;
        Title = title;
        Symbol = command?.Shortcut?.Symbol ?? symbol!;
        Summary = summary;
        Role = role;
        Command = command;
        TrailingSymbol = trailingSymbol;
        Missing = missing;
        AllowsMany = allowsMany;
        ControlUnits = controlUnits;
        Side = side;
        Rail = rail ?? side;
        Bar = bar;
        SideColumns = sideColumns;
        MinimumWidth = minimumWidth ?? (controlUnits is { } units ? Span(units) : 0);
        FoldPriority = foldPriority;
        HasRailForm = hasRailForm;
        IsPerSpace = isPerSpace;
        SpansBarRows = spansBarRows;
        IsConditional = isConditional;
        HoldsButtons = holdsButtons;
        HidesWhenEmpty = hidesWhenEmpty;
        KeepsWindowCorner = keepsWindowCorner;
        Gathers = gathers ?? [];
    }

    #endregion

    #region Actions - Lookup

    /// How far `units` grid units reach, with the gaps between them.
    public static double Span(int units) => units * UnitPoints + Math.Max(0, units - 1) * GapPoints;

    public static LayoutPieceKind? Named(string? name) => All.FirstOrDefault(kind => kind.Name == name);

    #endregion

    #region Actions - Placing

    /// A new piece of this kind, sized as it starts in a side's column when
    /// `inSideColumn`, or in a bar or row otherwise.
    public LayoutPiece Placed(Guid id, bool inSideColumn) {
        var span = (inSideColumn ? Side : Bar) ?? Bar ?? Side;
        var piece = new LayoutPiece(id, this, span?.Standard ?? 1, Grows: false);
        return span is null ? piece : piece with { Grows = piece.Component.StartsGrowing(span) };
    }

    #endregion
}
