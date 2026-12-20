namespace CrestCore.Contracts;

/// A starting layout the editor offers, which replaces where every piece
/// stands and keeps each piece's options. A preset travels as its index in
/// `All`, so `All` is append-only.
public sealed class LayoutPreset {
    #region Static Variables

    /// Today's sidebar: everything in one side.
    public static readonly LayoutPreset Sidebar = new(name: "sidebar", title: "Sidebar", note: "Everything in the sidebar",
        symbol: "sidebar.left", regions: primary => [
            Side(primary, LayoutEdge.StandardSideWidth, [
                Row(Bar(LayoutPieceKind.WindowButtons), Bar(LayoutPieceKind.SidebarButton), Bar(LayoutPieceKind.FlexibleSpace), Bar(LayoutPieceKind.Back), Bar(LayoutPieceKind.Forward), Bar(LayoutPieceKind.Reload)),
                Column(LayoutPieceKind.AddressField), Column(LayoutPieceKind.PinnedExtensions), Column(LayoutPieceKind.PinnedTabs),
                Column(LayoutPieceKind.OpenTabs),
                Column(LayoutPieceKind.Widgets), Row(Bar(LayoutPieceKind.Library), Bar(LayoutPieceKind.SpaceSwitcher), Bar(LayoutPieceKind.SpaceManager))
            ])
        ]);

    /// The address field across the top, the tabs in the sidebar. The window
    /// buttons stay in the window's leading corner: at the head of a sidebar
    /// there, or else at the top bar's start.
    public static readonly LayoutPreset TopBar = new(name: "topBar", title: "Top Bar", note: "Address field across the top",
        symbol: "rectangle.topthird.inset.filled", regions: primary => [
            Side(primary, LayoutEdge.StandardSideWidth, [
                Row([.. HeadButtons(primary), Bar(LayoutPieceKind.SidebarButton), Bar(LayoutPieceKind.FlexibleSpace)]),
                Column(LayoutPieceKind.PinnedTabs), Column(LayoutPieceKind.OpenTabs),
                Column(LayoutPieceKind.Widgets), Row(Bar(LayoutPieceKind.Library), Bar(LayoutPieceKind.SpaceSwitcher), Bar(LayoutPieceKind.SpaceManager))
            ]),
            new(LayoutEdge.Top, 1, false, [
                Row([.. BarButtons(primary), Bar(LayoutPieceKind.Back), Bar(LayoutPieceKind.Forward), Bar(LayoutPieceKind.Reload), Bar(LayoutPieceKind.AddressField),
                    Bar(LayoutPieceKind.PinnedExtensions), Bar(LayoutPieceKind.Share)])
            ])
        ]);

    /// No sidebar: the tabs in a row along the top.
    public static readonly LayoutPreset TabStrip = new(name: "tabStrip", title: "Tab Strip", note: "No sidebar, tabs in a row",
        symbol: "rectangle.split.3x1", regions: _ => [
            new(LayoutEdge.Top, 2, false, [
                Row(Bar(LayoutPieceKind.WindowButtons), Bar(LayoutPieceKind.Back), Bar(LayoutPieceKind.Forward), Bar(LayoutPieceKind.Reload), Bar(LayoutPieceKind.AddressField),
                    Bar(LayoutPieceKind.PinnedExtensions), Bar(LayoutPieceKind.Widgets), Bar(LayoutPieceKind.SpaceSwitcher, units: 4, grows: false),
                    Bar(LayoutPieceKind.Library)),
                Row(Bar(LayoutPieceKind.PinnedTabs, units: 4), Bar(LayoutPieceKind.OpenTabs))
            ])
        ]);

    /// A narrow rail of icons beside the page, the address field on top.
    public static readonly LayoutPreset Icons = new(name: "icons", title: "Icons", note: "A rail of icons",
        symbol: "sidebar.squares.left", regions: primary => [
            Side(primary, LayoutEdge.RailMinimumWidth, [Column(LayoutPieceKind.PinnedTabs, units: 3), Column(LayoutPieceKind.OpenTabs),
                Column(LayoutPieceKind.Widgets), Column(LayoutPieceKind.SpaceSwitcher, units: 3)]),
            new(LayoutEdge.Top, 1, false, [
                Row(Bar(LayoutPieceKind.WindowButtons), Bar(LayoutPieceKind.SidebarButton), Bar(LayoutPieceKind.Back), Bar(LayoutPieceKind.Forward), Bar(LayoutPieceKind.Reload),
                    Bar(LayoutPieceKind.AddressField), Bar(LayoutPieceKind.PinnedExtensions), Bar(LayoutPieceKind.Library))
            ])
        ]);

    /// The sidebar's tabs, and the buttons in a bar along the bottom.
    public static readonly LayoutPreset BottomBar = new(name: "bottomBar", title: "Bottom Bar",
        note: "Buttons along the bottom", symbol: "rectangle.bottomthird.inset.filled", regions: primary => [
            Side(primary, LayoutEdge.StandardSideWidth, [
                Row(Bar(LayoutPieceKind.WindowButtons), Bar(LayoutPieceKind.SidebarButton), Bar(LayoutPieceKind.FlexibleSpace), Bar(LayoutPieceKind.Back), Bar(LayoutPieceKind.Forward), Bar(LayoutPieceKind.Reload)),
                Column(LayoutPieceKind.AddressField), Column(LayoutPieceKind.PinnedExtensions), Column(LayoutPieceKind.PinnedTabs),
                Column(LayoutPieceKind.OpenTabs),
                Column(LayoutPieceKind.Widgets)
            ]),
            new(LayoutEdge.Bottom, 1, false, [
                Row(Bar(LayoutPieceKind.FlexibleSpace), Bar(LayoutPieceKind.NewTab), Bar(LayoutPieceKind.Library), Bar(LayoutPieceKind.Downloads), Bar(LayoutPieceKind.Share),
                    Bar(LayoutPieceKind.SpaceSwitcher, units: 5, grows: false), Bar(LayoutPieceKind.FlexibleSpace))
            ])
        ]);

    /// Today's sidebar, which hides until the pointer reaches its edge.
    public static readonly LayoutPreset Minimal = new(name: "minimal", title: "Minimal",
        note: "The sidebar hides until you point at it", symbol: "rectangle.dashed", regions: primary =>
            [.. Sidebar.regions(primary).Select(region => region.Edge.IsSide ? region with { AutoHides = true } : region)]);

    public static IReadOnlyList<LayoutPreset> All { get; } = [Sidebar, TopBar, TabStrip, Icons, BottomBar, Minimal];

    #endregion

    #region Variables

    public string Name { get; }

    /// What the editor calls the preset.
    [Localized]
    public string Title { get; }

    /// What the preset does, in a few words.
    [Localized]
    public string Note { get; }

    /// The SF Symbol that stands for the preset.
    public string Symbol { get; }

    /// The regions the preset fills, given the side the person keeps the
    /// sidebar on. Regions it leaves out stay closed.
    private readonly Func<LayoutEdge, IReadOnlyList<LayoutRegion>> regions;

    #endregion

    #region Constructors

    private LayoutPreset(string name, string title, string note, string symbol,
        Func<LayoutEdge, IReadOnlyList<LayoutRegion>> regions) {
        Name = name;
        Title = title;
        Note = note;
        Symbol = symbol;
        this.regions = regions;
    }

    #endregion

    #region Actions - Laying out

    /// The preset's layout to replace `shown`, its sidebar on `primary`, at
    /// `revision`. Each piece and row takes the identity `shown` hands on to
    /// it, and any other a new one.
    internal DeviceLayout Layout(LayoutEdge primary, long revision, DeviceLayout shown) {
        var filled = regions(primary);
        var identities = new LayoutIdentities(shown);
        return new(DeviceLayout.CurrentSchema, revision, IsCustomized: true, IsReadOnly: false, [
            .. LayoutEdge.All.Select(edge => filled.FirstOrDefault(region => region.Edge == edge) is { } region
                ? region with { Items = [.. region.Items.Select(item => item.Identified(identities))] }
                : new LayoutRegion(edge, 0, false, []))
        ], []);
    }

    private static LayoutRegion Side(LayoutEdge edge, double extent, IReadOnlyList<LayoutItem> items) => new(edge, extent, false, items);

    private static LayoutRow Row(params LayoutItem[] items) => new(Guid.NewGuid(), items);

    /// The window buttons for the head of a side on `primary`, which holds
    /// them while it stands in their corner, at the leading edge.
    private static LayoutItem[] HeadButtons(LayoutEdge primary) =>
        primary == LayoutEdge.Leading ? [Bar(LayoutPieceKind.WindowButtons)] : [];

    /// The window buttons for the start of a top bar beside a side on
    /// `primary`, which holds them while the side stands away from their
    /// corner.
    private static LayoutItem[] BarButtons(LayoutEdge primary) =>
        primary == LayoutEdge.Leading ? [] : [Bar(LayoutPieceKind.WindowButtons)];

    /// A piece as it starts in a bar or a row.
    private static LayoutPiece Bar(LayoutPieceKind kind, int? units = null, bool? grows = null) => Placed(kind, false, units, grows);

    /// A piece as it starts down a side's column.
    private static LayoutPiece Column(LayoutPieceKind kind, int? units = null) => Placed(kind, true, units, null);

    private static LayoutPiece Placed(LayoutPieceKind kind, bool inSideColumn, int? units, bool? grows) {
        var piece = kind.Placed(Guid.NewGuid(), inSideColumn);
        return piece with { Units = units ?? piece.Units, Grows = grows ?? piece.Grows };
    }

    #endregion
}
