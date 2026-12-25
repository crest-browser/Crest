using CrestCore.Contracts;

namespace CrestCore.Application;

/// How large a piece stands in the wide touch window: as a person sized it, or
/// else as large as what it holds, which the platform measures as it draws it.
/// A group of buttons always says, by how many it divides its room into.
internal sealed record TouchPieceSize(LayoutPiece Piece) {
    #region Static Variables

    /// The cells a bar's row is counted in, a button each.
    private static readonly LayoutGridFacts BarCells =
        new(Count: LayoutPiece.MaximumUnits, TouchLayoutSizes.BarGap, TouchLayoutSizes.Button + TouchLayoutSizes.BarGap);

    #endregion

    #region Variables

    private TouchPieceWidths Widths => TouchLayoutPiece.Widths(Piece);

    private bool IsGroup => Piece.Actions?.IsGroup == true;

    /// Whether the layout says how large it stands. A lone button is always one.
    private bool IsSized => IsGroup || (Piece.IsSized && !Piece.Kind.IsControl);

    /// How many cells it takes along a row. A group takes one for each button,
    /// as it does down a rail, whatever its split: buttons over one another
    /// would be too small for a finger.
    private int Cells => IsGroup ? Piece.Component.RailCells : Piece.Component.ControlColumns ?? Math.Max(1, Piece.Units);

    /// The least it takes in a row down a side, or zero for room that counts
    /// for nothing there.
    public double LeastInSide => IsGroup ? Reach(Cells, TouchLayoutSizes.SideGap) : Widths.InSide;

    #endregion

    #region Actions - Sizing

    /// How wide it stands across a bar of the window `facts` describe. One
    /// with nothing to show there takes no room, however it is sized.
    public TouchPieceWidths.Across InBar(TouchWindowFacts facts) {
        var held = Widths.InBar(facts);
        if (Across(BarCells) is not { } sized || held is { Full: 0, Grows: false }) return held;
        return sized.Width is { } width ? new(sized.LeastWidth ?? width, width) : new(sized.LeastWidth ?? held.Least, sized.LeastWidth ?? held.Full, Grows: true);
    }

    /// How it stands across a row on `grid`, or null where nobody sized it.
    public TouchPieceSizing? Across(LayoutGridFacts grid) {
        if (!IsSized) return null;
        if (Piece.Grows && !IsGroup) return Sizing() with { LeastWidth = Widths.InSide, GrowsAcross = true };
        var width = grid.Span(Math.Min(Cells, grid.Count));
        return Sizing() with { Width = width, LeastWidth = IsGroup ? width : Math.Min(Widths.InSide, width) };
    }

    /// As `Across`, along a bar.
    public TouchPieceSizing? AcrossBar() => Across(BarCells);

    /// How tall it stands on a line of a wide side, or null where nobody sized
    /// it or it is as tall as its card.
    public TouchPieceSizing? DownSide() => Piece.Kind.Role.StandsAsCard ? null : Down(TouchLayoutSizes.LineGap, inRail: false);

    /// As `DownSide`, down a rail.
    public TouchPieceSizing? DownRail() => Down(TouchLayoutSizes.SideGap, inRail: true);

    /// How tall it stands, its rows `gap` apart. Pinned tabs count rows of
    /// tiles, as tall as the platform draws them.
    private TouchPieceSizing? Down(double gap, bool inRail) {
        if (!IsSized) return null;
        if (Piece.Component.GrowsDown(inRail)) return Sizing() with { GrowsDown = true };
        var rows = Cells;
        return Piece.Kind.Role.StandsAsPins ? Sizing() with { TileRows = rows } : Sizing() with { Height = Reach(rows, gap) };
    }

    private TouchPieceSizing Sizing() => new(Piece.Id, Width: null, LeastWidth: null, GrowsAcross: false, Height: null, TileRows: null, GrowsDown: false);

    /// How far `cells` buttons reach, `gap` apart.
    private static double Reach(int cells, double gap) => cells * TouchLayoutSizes.Button + (cells - 1) * gap;

    #endregion
}
