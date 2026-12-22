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

/// How wide each of a row's pieces stands across it.
public sealed record LayoutAcrossMeasures(IReadOnlyList<LayoutMeasure> Measures);

/// Where a piece stands along its row: how far from the row's start, how
/// wide, and whether it shows, folded into the row's More menu, or has
/// nothing to show and takes no room.
public sealed record LayoutRowSpot(Guid ComponentId, double X, double Width, LayoutPlacementState State);

/// Where a row's pieces stand along it, and where its More menu stands, from
/// the row's start, while anything is folded into it.
public sealed record LayoutRowPlacement(IReadOnlyList<LayoutRowSpot> Spots, double? MoreX);

/// How tall a block down a side stands as the platform measures it: while
/// its side has room, the least it shrinks to where its side runs short,
/// whether it grows into what its side leaves, and its share of that beside
/// the other blocks that grow.
public sealed record LayoutBlockMeasure(double Height, double Least, bool Grows, int Weight);

/// What placing the pieces down a side needs that only the platform knows:
/// the gap its columns stand apart, how far apart a list's tab rows stand,
/// how tall the shown Space's pinned grid stands and the room round it, how
/// tall the widget deck stands, how many pins and pinned extensions the
/// shown Space has, while an editor sizes one, the piece `StretchId` that
/// stands `StretchLength` long, and how many Spaces the window switches
/// between.
public sealed record LayoutColumnFacts(double ColumnGap, double TabRowPitch, double PinnedHeight, double TileInset,
    double WidgetsHeight, int PinCount, int ExtensionPins, Guid? StretchId, double StretchLength, int SpaceCount);

/// An item down a side over the columns it takes: the first of a wide
/// side's columns it stands over, counting from zero, and how many, how
/// tall it stands there, and whether it grows into what its line is given.
public sealed record LayoutColumnPlace(Guid ItemId, int First, int Columns, double Height, bool Grows);

/// Something down a side: a row, or a line of pieces standing side by side,
/// as tall as its tallest, growing where one of them does, no shorter than
/// the least any of them takes, a row's band across a wide side keeping the
/// room round its cells itself, and its share of what the side leaves
/// beside the other blocks that grow.
public sealed record LayoutColumnBlock(IReadOnlyList<LayoutColumnPlace> Places, bool IsRow, double Height, double Least,
    bool Grows, bool IsBand, int Weight);

/// The blocks down a side, in order.
public sealed record LayoutColumnBlocks(IReadOnlyList<LayoutColumnBlock> Blocks);

/// An item of a line down a side: the first of the side's columns it stands
/// over, counting from zero, and how many it takes.
public sealed record LayoutLinePlace(Guid ItemId, int First, int Columns);

/// A line down a side, and the share of what the side has left it takes
/// beside the other lines that grow.
public sealed record LayoutSideLine(IReadOnlyList<LayoutLinePlace> Places, int Weight);

/// The lines down a side, in order.
public sealed record LayoutSideLines(IReadOnlyList<LayoutSideLine> Lines);

/// How tall each block down a side stands, in order, and what is left of
/// the side that nothing grows into, which stands before the side's foot.
public sealed record LayoutColumnPlacement(IReadOnlyList<double> Heights, double Leftover);

/// How narrow a side may stand: the least a wide side draws at, every
/// row's pieces that never fold in view, and the least a person drags it to,
/// every piece of its widest row on its columns.
public sealed record LayoutSideMeasure(LayoutEdge Edge, double LeastWideWidth, double DragFloor);

/// How narrow a layout's page and sides may stand.
public sealed record LayoutMeasures(double PageFloor, IReadOnlyList<LayoutSideMeasure> Sides);

/// A run of columns or cells: how many there are, the room between two, and
/// how far one's start stands from the next.
public sealed record LayoutGridFacts(int Count, double Gap, double Pitch) {
    #region Actions - Measuring

    /// How far `columns` of them reach, from the first's start to the last's
    /// end.
    public double Span(int columns) => columns > 0 ? columns * Pitch - Gap : 0;

    #endregion
}

/// What a platform knows of where a piece stands that sizing it needs: how
/// it stands there, whether in a side, how wide it stands, in how many of a
/// bar's rows, the columns of the row it stands across or of the wide side it
/// stands down and the first of those it stands over, the most pins a Space
/// has here, how far one row of the pinned grid stands from the next and the
/// room between, the rows of the open tabs, and how the pinned grid fills
/// its rows.
public sealed record LayoutResizeFacts(
    LayoutForm Form, bool InSide, double Width, int Lines, LayoutGridFacts? Line, LayoutGridFacts? Across,
    int FirstColumn, int MostPins, double PinnedPitch, double PinnedGap, double TabRowPitch, LayoutPinRows PinRows);

/// How a piece sizes where it stands: the units it may take, or none where
/// it draws its own length; how far one unit's start stands from the next
/// along its run and the room between two; the room its plate keeps round
/// them; the fewest and most of a wide side's columns it may take, where it
/// takes some; the earliest and latest of them its leading edge may stand
/// at, its trailing edge kept, where that edge moves; whether its edge
/// follows its grabber, each row it crosses showing as it goes; and how many
/// pins it holds at its size, where it holds the pinned tabs.
public sealed record LayoutResizing(
    LayoutSpan? Span, double Pitch, double Gap, double Margin, int? LeastColumns, int? MostColumns,
    int? EarliestColumn, int? LatestColumn, bool FollowsGrabber, int? PinsHeld) {
    #region Actions - Measuring

    /// How long the piece stands along its run at `units`.
    public double Length(int units) => Margin + units * Pitch - Gap;

    /// How many units, a part of one included, a run `length` long holds.
    public double Units(double length) => (length - Margin + Gap) / Pitch;

    #endregion
}

/// How far one unit's start stands from the next along a piece's run, the
/// room between two, and the room its plate keeps round them.
public sealed record LayoutSteps(double Pitch, double Gap, double Margin);

/// What a platform knows of where a piece draws that sizing it needs: how
/// it stands there, and whether as a button the address field holds; the
/// columns it stands on; whether it takes both rows of a two-row bar;
/// whether the editor draws it; how far its pins reach along a bar, a row or
/// a rail, where it holds the pinned tabs; and the sizes the platform draws
/// a held button, a piece across both rows of a bar, the widget deck down a
/// side, and the open tabs' rows at; and how many Spaces the window
/// switches between.
public sealed record LayoutSizingFacts(
    LayoutForm Form, bool IsHeld, LayoutGridFacts Grid, bool SpansRows, bool InEditor, double? PinReach,
    double HeldWidth, double HeldHeight, double SpanningHeight, double WidgetsHeight, double TabRowPitch, int SpaceCount);

/// How a piece sizes where it draws: the width it stands at, or nothing
/// where its row decides; the width its units reach while its row has room,
/// and the least it narrows to; whether it takes the room its row or its
/// column leaves; and the height it stands at, or the height its units
/// reach while its side has room, and the least it shrinks to.
public sealed record LayoutPieceSizing(
    double? FixedWidth, double? UnitsWidth, double? LeastWidth, bool GrowsAcross, bool GrowsDown, double? FixedHeight,
    double? UnitsHeight, double? LeastHeight);

/// Where a corner of the window stands and who owns it.
public sealed record LayoutCornerPlacement(LayoutCorner Corner, LayoutCornerOwner Owner, LayoutFrame Frame);

#endregion

/// Where everything in a window stands for its size: each edge, each corner,
/// each component and the page; the component a page's prompts ask from,
/// `SiteRoute`, where any, and the Site Controls it holds at its end to ask
/// from, `AskingSiteControls`, where it is an address field that names
/// none; the window's side the Library's own sidebar slides in from,
/// `LibraryEdge`; the address field that turns into the Library's search
/// while the Library is open, `LibrarySearch`: one standing in the side
/// whose pages slide with the Space; and the button new files pile on,
/// `NewFilesCarrier`. The core places a window's layout
/// in one pass; every platform draws the same numbers.
public sealed record WindowPlacement(
    LayoutFrame Window,
    IReadOnlyList<LayoutEdgePlacement> Edges,
    IReadOnlyList<LayoutCornerPlacement> Corners,
    IReadOnlyList<LayoutPlacement> Components,
    LayoutFrame Page,
    Guid? SiteRoute,
    LayoutHeldButton? AskingSiteControls,
    LayoutEdge LibraryEdge,
    Guid? LibrarySearch,
    Guid? NewFilesCarrier) {
    #region Actions - Lookup

    /// Where `edge` stands, or null where the window has nothing along it.
    public LayoutEdgePlacement? Edge(LayoutEdge edge) => Edges.FirstOrDefault(placed => placed.Edge == edge);

    /// Where the component `id` stands, or null where nothing places it.
    public LayoutPlacement? Placement(Guid id) => Components.FirstOrDefault(placed => placed.ComponentId == id);

    #endregion
}
