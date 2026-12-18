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
                Column(LayoutPieceKind.AddressField), Column(LayoutPieceKind.PinnedTabs), Column(LayoutPieceKind.OpenTabs),
                Column(LayoutPieceKind.SoftwareUpdate), Column(LayoutPieceKind.NowPlaying), Row(Bar(LayoutPieceKind.Library), Bar(LayoutPieceKind.SpaceSwitcher), Bar(LayoutPieceKind.SpaceManager))
            ])
        ]);

    /// The address field across the top, the tabs in the sidebar.
    public static readonly LayoutPreset TopBar = new(name: "topBar", title: "Top Bar", note: "Address field across the top",
        symbol: "rectangle.topthird.inset.filled", regions: primary => [
            Side(primary, LayoutEdge.StandardSideWidth, [
                Row(Bar(LayoutPieceKind.WindowButtons), Bar(LayoutPieceKind.SidebarButton), Bar(LayoutPieceKind.FlexibleSpace)),
                Column(LayoutPieceKind.PinnedTabs), Column(LayoutPieceKind.OpenTabs),
                Column(LayoutPieceKind.SoftwareUpdate), Column(LayoutPieceKind.NowPlaying), Row(Bar(LayoutPieceKind.Library), Bar(LayoutPieceKind.SpaceSwitcher), Bar(LayoutPieceKind.SpaceManager))
            ]),
            new(LayoutEdge.Top, 1, false, [
                Row(Bar(LayoutPieceKind.Back), Bar(LayoutPieceKind.Forward), Bar(LayoutPieceKind.Reload), Bar(LayoutPieceKind.AddressField), Bar(LayoutPieceKind.PinnedExtensions), Bar(LayoutPieceKind.Share))
            ])
        ]);

    /// No sidebar: the tabs in a row along the top.
    public static readonly LayoutPreset TabStrip = new(name: "tabStrip", title: "Tab Strip", note: "No sidebar, tabs in a row",
        symbol: "rectangle.split.3x1", regions: _ => [
            new(LayoutEdge.Top, 2, false, [
                Row(Bar(LayoutPieceKind.WindowButtons), Bar(LayoutPieceKind.Back), Bar(LayoutPieceKind.Forward), Bar(LayoutPieceKind.Reload), Bar(LayoutPieceKind.AddressField),
                    Bar(LayoutPieceKind.PinnedExtensions), Bar(LayoutPieceKind.SoftwareUpdate), Bar(LayoutPieceKind.SpaceSwitcher, units: 4, grows: false),
                    Bar(LayoutPieceKind.Library)),
                Row(Bar(LayoutPieceKind.PinnedTabs, units: 4), Bar(LayoutPieceKind.OpenTabs))
            ])
        ]);

    /// A narrow rail of icons beside the page, the address field on top.
    public static readonly LayoutPreset Icons = new(name: "icons", title: "Icons", note: "A rail of icons",
        symbol: "sidebar.squares.left", regions: primary => [
            Side(primary, LayoutEdge.RailMinimumWidth, [Column(LayoutPieceKind.PinnedTabs, units: 3), Column(LayoutPieceKind.OpenTabs),
                Column(LayoutPieceKind.SoftwareUpdate), Column(LayoutPieceKind.NowPlaying), Column(LayoutPieceKind.SpaceSwitcher, units: 3)]),
            new(LayoutEdge.Top, 1, false, [
                Row(Bar(LayoutPieceKind.WindowButtons), Bar(LayoutPieceKind.Back), Bar(LayoutPieceKind.Forward), Bar(LayoutPieceKind.Reload), Bar(LayoutPieceKind.AddressField), Bar(LayoutPieceKind.Library))
            ])
        ]);

    /// The sidebar's tabs, and the buttons in a bar along the bottom.
    public static readonly LayoutPreset BottomBar = new(name: "bottomBar", title: "Bottom Bar",
        note: "Buttons along the bottom", symbol: "rectangle.bottomthird.inset.filled", regions: primary => [
            Side(primary, LayoutEdge.StandardSideWidth, [
                Row(Bar(LayoutPieceKind.WindowButtons), Bar(LayoutPieceKind.SidebarButton), Bar(LayoutPieceKind.FlexibleSpace), Bar(LayoutPieceKind.Back), Bar(LayoutPieceKind.Forward), Bar(LayoutPieceKind.Reload)),
                Column(LayoutPieceKind.AddressField), Column(LayoutPieceKind.PinnedTabs), Column(LayoutPieceKind.OpenTabs),
                Column(LayoutPieceKind.SoftwareUpdate), Column(LayoutPieceKind.NowPlaying)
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

    /// The preset's layout, its sidebar on `primary`, at `revision`, with a
    /// new identity for each of its items.
    internal DeviceLayout Layout(LayoutEdge primary, long revision) {
        var filled = regions(primary);
        return new(DeviceLayout.CurrentSchema, revision, IsCustomized: true, IsReadOnly: false, [
            .. LayoutEdge.All.Select(edge => filled.FirstOrDefault(region => region.Edge == edge)
                ?? new LayoutRegion(edge, 0, false, []))
        ], []);
    }

    private static LayoutRegion Side(LayoutEdge edge, double extent, IReadOnlyList<LayoutItem> items) => new(edge, extent, false, items);

    private static LayoutRow Row(params LayoutItem[] items) => new(Guid.NewGuid(), items);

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
