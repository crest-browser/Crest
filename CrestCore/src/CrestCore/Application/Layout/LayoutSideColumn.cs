using CrestCore.Contracts;

namespace CrestCore.Application;

/// The items down a side in blocks: rows, and lines of pieces, those
/// narrower than a wide side standing side by side over its columns, each
/// as tall as its components stand.
internal sealed class LayoutSideColumn(IReadOnlyList<LayoutItem> items, double width, bool inRail, LayoutColumnFacts facts) {
    #region Types

    private sealed record Place(LayoutItem Item, int First, int Columns);

    #endregion

    #region Variables

    /// How many columns the side holds.
    private int Columns => LayoutGrid.Across(width, facts.ColumnGap).Count;

    #endregion

    #region Actions - Placing

    /// The blocks down the side, in order. A line is as tall as its tallest
    /// piece, grows where one of them does, and shrinks no shorter than the
    /// least any of them takes.
    public LayoutColumnBlocks Blocks() => new([.. Lines().Select(Block)]);

    private LayoutColumnBlock Block(IReadOnlyList<Place> line) {
        if (line[0].Item is LayoutRow row) {
            var count = Math.Max(1, row.Pieces().Count());
            var height = inRail ? LayoutPieceKind.Span(count) : LayoutPieceKind.RowPoints;
            return new([new(row.Id, line[0].First, line[0].Columns, height, Grows: false)], IsRow: true, height, height, Grows: false,
                IsBand: !inRail, Weight: 1);
        }
        var placed = line.Select(place => (place, component: (place.Item as LayoutPiece)?.Component)).ToList();
        var places = placed.Select(entry => new LayoutColumnPlace(entry.place.Item.Id, entry.place.First, entry.place.Columns,
            entry.component?.ColumnHeight(inRail, entry.place.Columns, facts) ?? 0, entry.component?.GrowsDown(inRail) ?? false)).ToList();
        var tallest = places.Select(place => place.Height).DefaultIfEmpty(0).Max();
        var least = placed.Zip(places, (entry, place) => entry.component?.LeastColumnHeight(place.Height, inRail, facts.TabRowPitch) ?? 0)
            .DefaultIfEmpty(tallest).Max();
        var components = placed.Select(entry => entry.component).OfType<LayoutComponent>().ToList();
        var weight = components.Where(component => component.GrowsDown(inRail: false)).Select(component => component.Weight)
            .DefaultIfEmpty(1).Max();
        return new(places, IsRow: false, tallest, least, components.Any(component => component.GrowsDown(inRail)), IsBand: false,
            weight);
    }

    /// The items in lines: each alone down a rail; across a wide side, the
    /// pieces narrower than it beside one another over its columns, each
    /// taking the columns it asks for, a piece asking for none the rest of
    /// its line, and anything else a line of its own.
    private List<IReadOnlyList<Place>> Lines() {
        var columns = Columns;
        if (inRail) return [.. items.Select(item => (IReadOnlyList<Place>)[new Place(item, 0, columns)])];
        List<IReadOnlyList<Place>> lines = [];
        List<Place> open = [];
        var used = 0;
        void Close() {
            if (open.Count == 0) return;
            lines.Add(open);
            open = [];
            used = 0;
        }
        foreach (var item in items) {
            if (item is not LayoutPiece piece || piece.Kind.SideColumns <= 0) {
                Close();
                lines.Add([new Place(item, 0, columns)]);
                continue;
            }
            var least = Math.Min(columns, piece.Component.LeastSideColumns);
            if (piece.Breadth <= 0) {
                if (columns - used < least) Close();
                open.Add(new Place(item, used, columns - used));
                Close();
                continue;
            }
            var taken = Math.Min(columns, Math.Max(least, piece.Breadth));
            if (used + taken > columns) Close();
            open.Add(new Place(item, used, taken));
            used += taken;
            if (used >= columns) Close();
        }
        Close();
        return lines;
    }

    #endregion
}
