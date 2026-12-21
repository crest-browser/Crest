using CrestCore.Contracts;

namespace CrestCore.Application;

/// How narrow a layout's page and sides may stand, on columns `gap` apart:
/// wide enough for what each row keeps in view, its More button where
/// anything folds into it, and a side's own corners beside it.
internal sealed class LayoutMeasuring(DeviceLayout layout, double gap) {
    #region Actions - Measuring

    /// What the layout's widths come to.
    public LayoutMeasures Measures() =>
        new(PageFloor, [.. layout.Regions.Where(region => region.Edge.IsSide)
            .Select(region => new LayoutSideMeasure(region.Edge, LeastWideWidth(region), DragFloor(region)))]);

    /// The narrowest the page may stand: wide enough for the widest bar
    /// row's least columns.
    public double PageFloor {
        get {
            var rows = new[] { LayoutEdge.Top, LayoutEdge.Bottom }.SelectMany(edge => layout.Region(edge).Items.OfType<LayoutRow>());
            var columns = rows.Select(LeastColumns).DefaultIfEmpty(0).Max();
            return Math.Max(WindowLayoutPass.MinimumPageWidth, LayoutGrid.Standard(gap).Span(columns) + 2 * LayoutGrid.Inset);
        }
    }

    /// The narrowest a wide side stands: wide enough for the columns its
    /// widest row, and any corner of its own beside it, needs; narrower, it
    /// draws as a rail.
    public double LeastWideWidth(LayoutRegion region) {
        var rows = region.Items.OfType<LayoutRow>()
            .Concat(layout.Corners.Where(corner => corner.Owner.HoldsPieces && corner.Corner.Side == region.Edge)
                .Select(corner => new LayoutRow(Guid.Empty, corner.Items)));
        var columns = rows.Select(LeastColumns).DefaultIfEmpty(0).Max();
        return Math.Max(2 * LayoutGrid.Inset, LayoutGrid.Floor(columns, gap));
    }

    /// The narrowest a person drags a wide side: as narrow as keeps every
    /// piece of its widest row on its columns, room that holds nothing
    /// aside.
    public double DragFloor(LayoutRegion region) {
        var columns = region.Items.OfType<LayoutRow>()
            .Select(row => row.Pieces().Where(piece => !piece.Kind.Role.IsEmptyRoom).Sum(piece => piece.Component.LeastColumns(gap)))
            .DefaultIfEmpty(0).Max();
        return Math.Max(LeastWideWidth(region), LayoutGrid.Floor(columns, gap));
    }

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
