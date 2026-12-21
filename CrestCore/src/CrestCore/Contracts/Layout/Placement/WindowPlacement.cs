namespace CrestCore.Contracts;

#region Types

/// What a window tells the core about itself before the core places its
/// layout: its size, the sidebar's kept width and how it shows, which hidden
/// edges the pointer reveals, and the measures of the device's appearance
/// that only the platform knows.
public sealed record WindowFacts(
    double Width,
    double Height,
    double SidebarWidth,
    bool SidebarShown,
    bool SidebarDocked,
    bool PageOnly,
    bool RevealsTop,
    bool RevealsBottom,
    bool RevealsSecondary,
    double ColumnGap,
    double PageFrame,
    double PageBesideSide,
    double CornerRadius);

/// What a component is handed to stand in: where it comes among its
/// neighbours, the edge and the form it stands in, its row, the columns it
/// stands on, its parent's frame, the frame it is given, and the radius a
/// chip or a field takes on this device.
public sealed record LayoutSlot(
    int Index,
    int Count,
    int Row,
    LayoutEdge Edge,
    LayoutForm Form,
    LayoutGrid Grid,
    LayoutFrame Parent,
    LayoutFrame Given,
    double ChipRadius) {
    public bool IsFirst => Index == 0;

    public bool IsLast => Index == Count - 1;
}

/// What a component shows as, beyond its frame: folded into its row's More
/// menu, hidden for want of anything to show, or showing without its titles.
public sealed record LayoutPlacementState(bool IsFolded, bool IsHidden, bool DropsTitles) {
    public static readonly LayoutPlacementState Shown = new(IsFolded: false, IsHidden: false, DropsTitles: false);
}

/// Where a component stands in the window and how: its frame in window
/// points, its corner radius and its state. A platform draws it into its
/// frame and never measures its neighbours.
public sealed record LayoutPlacement(
    Guid ComponentId,
    LayoutPieceKind Kind,
    LayoutForm Form,
    LayoutEdge Edge,
    LayoutFrame Frame,
    double CornerRadius,
    LayoutPlacementState State);

/// Where an edge of the window stands: its frame less the corners it gives
/// up, the form its pieces take, the columns they stand on, its rows as they
/// stand (a bar's one row in two where the window is too narrow for it, the
/// sidebar's without the pieces it gives the top bar), the pieces a top bar
/// holds in the window's corner for the sidebar that leads with them, the
/// pieces the sidebar gives the top bar whenever it hides, and whether it
/// hides until the pointer reveals it, with how far it then reaches into the
/// window.
public sealed record LayoutEdgePlacement(
    LayoutEdge Edge,
    LayoutForm Form,
    LayoutFrame Frame,
    LayoutGrid Grid,
    IReadOnlyList<LayoutRow> Rows,
    IReadOnlyList<LayoutPiece> Lead,
    IReadOnlyList<LayoutPiece> Lends,
    bool Hides,
    double Reach);

/// How wide a piece of a row stands as the platform measures it: its least,
/// its full, and whether it grows into whatever room the row leaves.
public sealed record LayoutMeasure(Guid ComponentId, double Least, double Full, bool Grows);

/// Where a piece stands along its row: how far from the row's start, how
/// wide, and whether it shows, folded into the row's More menu, or has
/// nothing to show and takes no room.
public sealed record LayoutRowSpot(Guid ComponentId, double X, double Width, LayoutPlacementState State);

/// Where a row's pieces stand along it, and where its More menu stands, from
/// the row's start, while anything is folded into it.
public sealed record LayoutRowPlacement(IReadOnlyList<LayoutRowSpot> Spots, double? MoreX);

/// Where a corner of the window stands and who owns it.
public sealed record LayoutCornerPlacement(LayoutCorner Corner, LayoutCornerOwner Owner, LayoutFrame Frame);

#endregion

/// Where everything in a window stands for its size: each edge, each corner,
/// each component and the page. The core places a window's layout in one
/// pass; every platform draws the same numbers.
public sealed record WindowPlacement(
    LayoutFrame Window,
    IReadOnlyList<LayoutEdgePlacement> Edges,
    IReadOnlyList<LayoutCornerPlacement> Corners,
    IReadOnlyList<LayoutPlacement> Components,
    LayoutFrame Page) {
    #region Actions - Lookup

    /// Where `edge` stands, or null where the window has nothing along it.
    public LayoutEdgePlacement? Edge(LayoutEdge edge) => Edges.FirstOrDefault(placed => placed.Edge == edge);

    /// Where the component `id` stands, or null where nothing places it.
    public LayoutPlacement? Placement(Guid id) => Components.FirstOrDefault(placed => placed.ComponentId == id);

    #endregion
}
