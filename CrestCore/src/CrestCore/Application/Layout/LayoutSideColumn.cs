using CrestCore.Contracts;

namespace CrestCore.Application;

/// The items down a side `columns` columns across, in lines, those narrower
/// than a wide side standing side by side over its columns, and in blocks:
/// rows, and lines of pieces, each as tall as its components stand.
internal sealed class LayoutSideColumn(IReadOnlyList<LayoutItem> items, int columns, bool inRail) {
    #region Types

    private sealed record Place(LayoutItem Item, int First, int Columns);

    #endregion

    #region Actions - Lining

    /// The items in lines, each with the share of what the side has left
    /// that it takes beside the other lines that grow.
    public LayoutSideLines Lines() => new([.. Placed().Select(line => new LayoutSideLine(
        [.. line.Select(place => new LayoutLinePlace(place.Item.Id, place.First, place.Columns))], Weight(line), IsBand(line)))]);

    /// The share of what a wide side has left that `line` takes beside the
    /// other lines that grow: the largest of those of its pieces that grow.
    private static int Weight(IReadOnlyList<Place> line) =>
        line.Select(place => (place.Item as LayoutPiece)?.Component).OfType<LayoutComponent>()
            .Where(component => component.GrowsDown(inRail: false)).Select(component => component.Weight).DefaultIfEmpty(1).Max();

    /// Whether `line` is a row's band, across a wide side.
    private bool IsBand(IReadOnlyList<Place> line) => !inRail && line[0].Item is LayoutRow;

    #endregion

    #region Actions - Placing

    /// The blocks down the side, in order, where `facts` say how its pieces
    /// stand. A line is as tall as its tallest piece, grows where one of
    /// them does, and shrinks no shorter than the least any of them takes.
    public LayoutColumnBlocks Blocks(LayoutColumnFacts facts) => new([.. Placed().Select(line => Block(line, facts))]);

    private LayoutColumnBlock Block(IReadOnlyList<Place> line, LayoutColumnFacts facts) {
        if (line[0].Item is LayoutRow row) {
            var count = Math.Max(1, row.Pieces().Count());
            var height = inRail ? LayoutPieceKind.Span(count) : LayoutPieceKind.RowPoints;
            return new([new(row.Id, line[0].First, line[0].Columns, height, Grows: false)], IsRow: true, height, height, Grows: false,
                IsBand(line), Weight: 1);
        }
        var placed = line.Select(place => (place, component: (place.Item as LayoutPiece)?.Component)).ToList();
        var places = placed.Select(entry => new LayoutColumnPlace(entry.place.Item.Id, entry.place.First, entry.place.Columns,
            entry.component?.ColumnHeight(inRail, entry.place.Columns, facts) ?? 0, entry.component?.GrowsDown(inRail) ?? false)).ToList();
        var tallest = places.Select(place => place.Height).DefaultIfEmpty(0).Max();
        var least = placed.Zip(places, (entry, place) => entry.component?.LeastColumnHeight(place.Height, inRail, facts.TabRowPitch) ?? 0)
            .DefaultIfEmpty(tallest).Max();
        var components = placed.Select(entry => entry.component).OfType<LayoutComponent>().ToList();
        return new(places, IsRow: false, tallest, least, components.Any(component => component.GrowsDown(inRail)), IsBand: false,
            Weight(line));
    }

    /// The room round the blocks down a side. A row's band keeps the room
    /// round its cells itself, as the Space's pages do; every other block
    /// stands `gap` from what it meets. A side under the window's title bar
    /// that doesn't start with a row of buttons, or is a rail, leaves that
    /// row's band empty, so the window moves by it.
    internal static LayoutSideRoom Room(IReadOnlyList<bool> bands, bool inRail, bool reachesTop, bool startsWithRow, double gap) {
        var clearsTitle = reachesTop && (inRail || !startsWithRow);
        var top = clearsTitle ? LayoutPieceKind.RowPoints : bands.FirstOrDefault() ? 0 : gap;
        var between = bands.Zip(bands.Skip(1), (above, below) => above || below ? 0 : gap);
        return new(top, [.. between], bands.LastOrDefault() ? 0 : gap, clearsTitle);
    }

    /// The items in lines: each alone down a rail; across a wide side, the
    /// pieces narrower than it beside one another over its columns, each
    /// after the columns it leaves empty before it and taking the columns
    /// it asks for, a piece asking for none the rest of its line, and
    /// anything else a line of its own.
    private List<IReadOnlyList<Place>> Placed() {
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
            var lead = Math.Min(piece.Lead, columns - least);
            if (piece.Breadth <= 0) {
                if (columns - used - lead < least) Close();
                open.Add(new Place(item, used + lead, columns - used - lead));
                Close();
                continue;
            }
            var taken = Math.Min(columns - lead, Math.Max(least, piece.Breadth));
            if (used + lead + taken > columns) Close();
            open.Add(new Place(item, used + lead, taken));
            used += lead + taken;
            if (used >= columns) Close();
        }
        Close();
        return lines;
    }

    #endregion
}
