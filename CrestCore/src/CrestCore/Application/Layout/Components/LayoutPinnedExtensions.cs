using CrestCore.Contracts;

namespace CrestCore.Application;

/// The extensions the Space pinned, a cell each, which leave the row with
/// nothing in their place where it runs out of room. Its size is the most
/// cells it takes: a Space with fewer pins takes only theirs, unless the
/// piece keeps its room, and one with more has the rest behind a button in
/// the last cell.
internal sealed class LayoutPinnedExtensions(LayoutPiece piece) : LayoutComponent(piece) {
    #region Variables

    public override bool MayKeepRoom => true;

    #endregion

    #region Actions - Sizing

    protected override bool CountsCells => true;

    #endregion

    #region Actions - Standing Its Pins

    /// How it stands `pins` of them in `form`: down a wide side in rows of
    /// `columns` cells, across a bar in `lines` of its rows, and down a rail
    /// one above another. A Space that pins none takes no room.
    internal LayoutPinnedCells Fit(LayoutForm form, int columns, int lines, int pins) {
        if (pins <= 0) return new(0, 0);
        var perUnit = form.IsRail ? 1 : form.IsAcross ? lines : columns;
        var most = Math.Max(1, Piece.Units) * Math.Max(1, perUnit);
        return new(pins <= most ? pins : most - 1, Piece.KeepsRoom ? most : Math.Min(pins, most));
    }

    #endregion

    #region Actions - Standing Down a Side

    /// As tall as its whole size, as an editor stands it: down a rail its
    /// cells one above the other, and down a wide side its rows of cells,
    /// the columns' gap apart.
    protected override double StandingHeight(bool inRail, int columns, LayoutColumnFacts facts) {
        var units = Math.Max(1, Piece.Units);
        return inRail ? LayoutPieceKind.Span(units) : units * LayoutPieceKind.UnitPoints + (units - 1) * facts.ColumnGap;
    }

    #endregion

    #region Actions - Reaching Along Its Line

    /// How far `cells` pinned extensions reach as they measure themselves:
    /// nowhere for none; across a bar or a row, over the columns they take
    /// in its lines; down a rail, a cell each.
    public override double Reach(LayoutForm form, LayoutGridFacts grid, int lines, int cells) {
        var taken = Fit(form, columns: 1, lines, cells).Cells;
        if (taken == 0) return 0;
        var rows = Math.Max(1, lines);
        return form.IsAcross ? grid.Span((taken + rows - 1) / rows) : LayoutPieceKind.Span(taken);
    }

    #endregion

    #region Actions - Resizing

    /// Down a wide side, its rows of cells.
    protected override LayoutSpan? FormSpan(LayoutResizeFacts facts) =>
        facts.Form == LayoutForm.Column ? Kind.Side : base.FormSpan(facts);

    /// Down a wide side, its rows of cells stand the columns' spacing apart.
    protected override LayoutSteps? ColumnSteps(LayoutResizeFacts facts) =>
        facts.Across is { } across ? new(LayoutPieceKind.UnitPoints + across.Gap, across.Gap, 0) : null;

    #endregion
}
