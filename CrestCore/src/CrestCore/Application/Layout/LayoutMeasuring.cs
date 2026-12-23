using CrestCore.Contracts;

namespace CrestCore.Application;

/// How narrow a layout's page and sides may stand, on columns `gap` apart:
/// wide enough for what each row keeps in view, its More button where
/// anything folds into it, a side's own corners beside it, and the
/// `buttonsWidth` the window's own buttons take at its top right corner.
internal sealed class LayoutMeasuring(DeviceLayout layout, double gap, double buttonsWidth) {
    #region Actions - Measuring

    /// What the layout's widths come to.
    public LayoutMeasures Measures() =>
        new(PageFloor, [.. layout.Regions.Where(region => region.Edge.IsSide)
            .Select(region => new LayoutSideMeasure(region.Edge, LeastWideWidth(region), DragFloor(region)))]);

    /// The narrowest the page may stand: wide enough for the widest bar
    /// row's least columns, beside the window's own buttons where they stand
    /// over the top bar.
    public double PageFloor {
        get {
            double Floor(LayoutEdge edge, double beside) {
                var rows = layout.Region(edge).Items.OfType<LayoutRow>();
                var columns = rows.Select(LeastColumns).DefaultIfEmpty(0).Max();
                return columns == 0 ? 0 : LayoutGrid.Standard(gap).Span(columns) + 2 * LayoutGrid.Inset + beside;
            }
            return Math.Max(LayoutMeasures.LeastPageWidth, Math.Max(Floor(LayoutEdge.Top, ButtonsStandOnSide ? 0 : buttonsWidth), Floor(LayoutEdge.Bottom, 0)));
        }
    }

    /// Whether a side holds the window's top right corner, so the window's
    /// own buttons stand over it rather than over the page.
    private bool ButtonsStandOnSide {
        get {
            var side = layout.Region(LayoutCorner.TopTrailing.Side);
            var owner = layout.Corner(LayoutCorner.TopTrailing).Owner;
            return side.IsOpen && !side.IsRail && (owner.HoldsPieces || (!owner.TakesFromSide && side.Items.FirstOrDefault() is LayoutRow));
        }
    }

    /// The narrowest a wide side stands: wide enough for the columns its
    /// widest row, and any corner of its own beside it, needs, with the
    /// window's own buttons where they stand over one; narrower, it draws as
    /// a rail.
    public double LeastWideWidth(LayoutRegion region) {
        var rows = region.Items.OfType<LayoutRow>().Select(row => LeastColumns(row) + ButtonColumns(region, row))
            .Concat(layout.Corners.Where(corner => corner.Owner.HoldsPieces && corner.Corner.Side == region.Edge)
                .Select(corner => LeastColumns(new LayoutRow(Guid.Empty, corner.Items)) + ButtonColumns(corner)));
        return Math.Max(2 * LayoutGrid.Inset, LayoutGrid.Floor(rows.DefaultIfEmpty(0).Max(), gap));
    }

    /// The narrowest a person drags a wide side: as narrow as keeps every
    /// piece of its widest row on its columns, room that holds nothing
    /// aside. Beside the window's own buttons, what no longer fits folds into
    /// the row's More menu instead.
    public double DragFloor(LayoutRegion region) {
        var columns = region.Items.OfType<LayoutRow>()
            .Select(row => row.Pieces().Where(piece => !piece.Kind.Role.IsEmptyRoom).Sum(piece => piece.Component.LeastColumns(gap)))
            .DefaultIfEmpty(0).Max();
        return Math.Max(LeastWideWidth(region), LayoutGrid.Floor(columns, gap));
    }

    /// The columns the window's own buttons take of `row` in `region`: some
    /// for the first row of a side that holds the window's top right corner.
    private int ButtonColumns(LayoutRegion region, LayoutRow row) =>
        region.Edge == LayoutCorner.TopTrailing.Side && row == region.Items[0] && !layout.Corner(LayoutCorner.TopTrailing).Owner.TakesFromSide
            ? ButtonColumnCount : 0;

    /// The columns the window's own buttons take of `corner`.
    private int ButtonColumns(LayoutCornerRegion corner) => corner.Corner == LayoutCorner.TopTrailing ? ButtonColumnCount : 0;

    private int ButtonColumnCount => buttonsWidth > 0 ? LayoutGrid.Columns(reaching: buttonsWidth, gap) : 0;

    /// The fewest columns `row` takes: those of what it keeps in view, and a
    /// column for its More menu where anything folds into it.
    public int LeastColumns(LayoutRow row) {
        var components = row.Pieces().Select(LayoutComponent.Of).ToList();
        var kept = components.Where(component => layout.KeepsInView(component.Piece));
        var foldsIntoMenu = components.Any(component => !layout.KeepsInView(component.Piece) && component.Squeeze.OffersMenuRow);
        return kept.Sum(component => component.LeastColumns(gap)) + (foldsIntoMenu ? 1 : 0);
    }

    #endregion
}
