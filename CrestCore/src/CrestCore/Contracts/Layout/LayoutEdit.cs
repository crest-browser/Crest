namespace CrestCore.Contracts;

#region Types

/// What an editor knows of the person's pinned tabs that a layout edit
/// needs: how many tiles a row of the grid asks for, and how narrow a tile
/// and its spacing stand, at the person's sizes.
public sealed record LayoutPinRows(int Requested, double MinimumTileWidth, double TileSpacing, double TileInset) {
    #region Actions - Counting

    /// How many pinned tiles a row of the grid holds down a wide side
    /// `sideWidth` wide.
    public int PerRow(double sideWidth) {
        var width = Math.Max(0, sideWidth - 2 * LayoutPieceKind.SideInsetPoints - 2 * TileInset);
        var fitting = Math.Max(1, (int)((width + TileSpacing) / (MinimumTileWidth + TileSpacing)));
        return Math.Max(1, Math.Min(Requested, fitting));
    }

    #endregion
}

/// What a layout edit needs of the device beyond the layout: the gap the
/// person's columns stand apart and their pinned tiles' rows.
public sealed record LayoutEditFacts(double ColumnGap, LayoutPinRows PinRows) {
    #region Actions - Counting

    /// How many columns a side `width` wide holds: one down a rail.
    public int Columns(double width) => LayoutEdge.IsRailWidth(width) ? 1 : LayoutGrid.Across(width, ColumnGap).Count;

    #endregion
}

/// Where a piece lands, as it sizes itself there: alone down a side's
/// column or in a row, down a rail, holding `Cells` where its size counts
/// them, beside a side `SideWidth` wide where it lands down one.
internal sealed record LayoutLanding(bool InSideColumn, bool InRail, int? Cells, double? SideWidth);

/// A layout as an edit leaves it, and the first rule it breaks, or none
/// where the device may keep it.
public sealed record LayoutEdited(DeviceLayout Layout, LayoutProblem? Problem);

#endregion

/// One change an editor makes to a layout: a whole new candidate, which the
/// core then checks. Each edit makes its change itself.
[ContractUnion]
public abstract record LayoutEdit {
    #region Abstract Methods

    /// `layout` with this edit made, where `facts` say what the device
    /// knows and `check` finds the first rule a candidate breaks.
    internal abstract DeviceLayout Applied(DeviceLayout layout, LayoutEditFacts facts, Func<DeviceLayout, LayoutProblem?> check);

    #endregion
}

/// `Piece` taken from wherever it stands and put at `Target`, sized as it
/// starts there.
public sealed record MoveLayoutPiece(LayoutPiece Piece, LayoutTarget Target) : LayoutEdit {
    internal override DeviceLayout Applied(DeviceLayout layout, LayoutEditFacts facts, Func<DeviceLayout, LayoutProblem?> check) =>
        layout.Moving(Piece, Target, facts);
}

/// A new piece of `Kind`, identified `Id`, where it first fits: the end of
/// the top bar's last row, the sidebar's first row and column, then every
/// other edge. The layout stays as it was where it fits nowhere.
public sealed record AddLayoutPiece(LayoutPieceKind Kind, Guid Id) : LayoutEdit {
    internal override DeviceLayout Applied(DeviceLayout layout, LayoutEditFacts facts, Func<DeviceLayout, LayoutProblem?> check) {
        // No size a place allows, so wherever it lands it starts at that
        // place's standard size.
        var piece = new LayoutPiece(Id, Kind, Units: 0, Grows: false);
        return layout.Places(piece).Select(target => layout.Moving(piece, target, facts))
            .FirstOrDefault(candidate => check(candidate) is null) ?? layout;
    }
}

/// The piece `Id` taken out of the layout; one the address field holds
/// comes out of the field.
public sealed record RemoveLayoutPiece(Guid Id) : LayoutEdit {
    internal override DeviceLayout Applied(DeviceLayout layout, LayoutEditFacts facts, Func<DeviceLayout, LayoutProblem?> check) =>
        layout.Removing(Id).Layout;
}

/// `Piece` sized as it now is, where it stood: its units, whether it grows,
/// its breadth, its weight and the buttons it holds.
public sealed record ResizeLayoutPiece(LayoutPiece Piece) : LayoutEdit {
    internal override DeviceLayout Applied(DeviceLayout layout, LayoutEditFacts facts, Func<DeviceLayout, LayoutProblem?> check) =>
        layout.Resizing(Piece);
}

/// `Piece` and `Other` given the shares `Weight` and `OtherWeight` of the
/// room they grow into side by side.
public sealed record ShareLayoutRoom(LayoutPiece Piece, int Weight, LayoutPiece Other, int OtherWeight) : LayoutEdit {
    internal override DeviceLayout Applied(DeviceLayout layout, LayoutEditFacts facts, Func<DeviceLayout, LayoutProblem?> check) =>
        layout.Resizing(Piece with { Weight = Weight }).Resizing(Other with { Weight = OtherWeight });
}

/// The edge along `Edge`, closed, opened `Extent` deep: a side `Extent`
/// wide, or a bar one row tall, holding nothing yet, as room to drop pieces
/// in.
public sealed record OpenLayoutEdge(LayoutEdge Edge, double Extent) : LayoutEdit {
    internal override DeviceLayout Applied(DeviceLayout layout, LayoutEditFacts facts, Func<DeviceLayout, LayoutProblem?> check) =>
        layout.Opening(Edge, Extent);
}

/// The layout turned round: each side on the window's other side, its
/// corners with it.
public sealed record MirrorLayout : LayoutEdit {
    internal override DeviceLayout Applied(DeviceLayout layout, LayoutEditFacts facts, Func<DeviceLayout, LayoutProblem?> check) =>
        layout.Mirrored();
}

/// The side along `Edge` `Extent` wide: turned from a wide side to a rail
/// or back, its pieces keep what they hold.
public sealed record SetLayoutSideWidth(LayoutEdge Edge, double Extent) : LayoutEdit {
    internal override DeviceLayout Applied(DeviceLayout layout, LayoutEditFacts facts, Func<DeviceLayout, LayoutProblem?> check) =>
        layout.SettingWidth(Edge, Extent, facts);
}

/// The bar along `Edge` `Rows` rows tall, or closed at none: each new last
/// row holding nothing yet, and only rows of nothing or Flexible Spaces
/// going, the last first.
public sealed record SetLayoutBarRows(LayoutEdge Edge, int Rows) : LayoutEdit {
    internal override DeviceLayout Applied(DeviceLayout layout, LayoutEditFacts facts, Func<DeviceLayout, LayoutProblem?> check) =>
        layout.SettingRows(Edge, Rows);
}

/// The piece `Id` in a two-row bar taking both its rows when `Spans`, or
/// its own row again.
public sealed record SpanLayoutBarRows(Guid Id, bool Spans) : LayoutEdit {
    internal override DeviceLayout Applied(DeviceLayout layout, LayoutEditFacts facts, Func<DeviceLayout, LayoutProblem?> check) =>
        layout.SpanningRows(Id, Spans);
}

/// The edge along `Edge` hiding until the pointer reaches it, or shown.
public sealed record SetLayoutEdgeAutoHides(LayoutEdge Edge, bool AutoHides) : LayoutEdit {
    internal override DeviceLayout Applied(DeviceLayout layout, LayoutEditFacts facts, Func<DeviceLayout, LayoutProblem?> check) =>
        layout.Revising(Edge, region => region with { AutoHides = AutoHides });
}

/// The edge along `Edge` hiding with the sidebar, or staying when it hides.
public sealed record SetLayoutEdgeHidesWithSidebar(LayoutEdge Edge, bool HidesWithSidebar) : LayoutEdit {
    internal override DeviceLayout Applied(DeviceLayout layout, LayoutEditFacts facts, Func<DeviceLayout, LayoutProblem?> check) =>
        layout.Revising(Edge, region => region with { HidesWithSidebar = HidesWithSidebar });
}

/// The corner `Corner` given to `Owner`; what a corner of its own held goes
/// to whichever of its side and its bar now holds the corner.
public sealed record GiveLayoutCorner(LayoutCorner Corner, LayoutCornerOwner Owner) : LayoutEdit {
    internal override DeviceLayout Applied(DeviceLayout layout, LayoutEditFacts facts, Func<DeviceLayout, LayoutProblem?> check) =>
        layout.Giving(Corner, Owner);
}
