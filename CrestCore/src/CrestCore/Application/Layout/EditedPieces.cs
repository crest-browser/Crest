using CrestCore.Contracts;

namespace CrestCore.Application;

/// Stands the pieces of a layout where its editor draws them, once the
/// window's edges and corners stand: down each side as its column shares it,
/// and along each row as it fits, every piece kept in reach. `drawing`,
/// `column` and `editor` say what the platform knows of how it draws them.
internal sealed class EditedPieces(LayoutDrawingFacts drawing, LayoutColumnFacts column, LayoutEditorFacts editor) {
    #region Types

    /// How a piece stands where an edge or a corner puts it: its form,
    /// whether in a side, the columns there, how many of a bar's rows it
    /// takes, whether it shares the bar with another row, and the first of a
    /// wide side's columns it stands over.
    private sealed record Place(LayoutForm Form, bool InSide, LayoutGridFacts Grid, int Lines = 1, bool SharesBar = false, int FirstColumn = 0);

    #endregion

    #region Variables

    private readonly List<StandingPiece> standing = [];

    /// Every piece stood so far, in order.
    public IReadOnlyList<StandingPiece> Standing => standing;

    #endregion

    #region Actions - Standing Down a Side

    /// Stands what `side` holds down `frame`, which its pieces lay out in,
    /// its first row on the line of the window's own buttons where the side
    /// `reachesTop`.
    public void StandSide(LayoutEdgePlacement side, LayoutFrame frame, bool reachesTop) {
        if (frame.IsEmpty) return;
        var inRail = side.Form.IsRail;
        IReadOnlyList<LayoutColumnBlock> Blocks(IReadOnlyList<LayoutItem> part) => new LayoutSideColumn(part, side.Grid.Count, inRail).Blocks(column).Blocks;
        var foot = Blocks(side.Parts.Foot);
        IReadOnlyList<LayoutColumnBlock> blocks = [.. Blocks(side.Parts.Head), .. Blocks(side.Parts.Body), .. foot];
        var items = side.Parts.Head.Concat(side.Parts.Body).Concat(side.Parts.Foot).ToList();
        var room = LayoutSideColumn.Room([.. blocks.Select(block => block.IsBand)], inRail, reachesTop, items.FirstOrDefault() is LayoutRow, editor.BlockGap);
        var share = new LayoutColumnShare([.. blocks.Select(block => new LayoutBlockMeasure(block.Height, block.Least, block.Grows, block.Weight))])
            .Share(frame.Height - room.Top - room.Bottom - room.Gaps.Sum());
        var y = frame.Y + room.Top;
        for (var index = 0; index < blocks.Count; index++) {
            if (index > 0) y += room.Gaps[index - 1];
            // With nothing growing, what is left stands before the foot.
            if (index == blocks.Count - foot.Count) y += share.Leftover;
            var band = new LayoutFrame(frame.X, y, frame.Width, share.Heights[index]);
            var startsWindow = index == 0 && reachesTop && !room.ClearsTitle;
            StandBlock(blocks[index], items, band, side, startsWindow ? TitleShift(band.Height) : 0, index == 0 ? side.HeadEndInset : 0);
            y += band.Height;
        }
    }

    /// Stands `block`, some of `items`, in `band`, the room its side gives it
    /// from edge to edge: a row across it, `shift` below its middle and
    /// `endInset` short of its end, a rail's cells in the middle of it, and a
    /// line's pieces each over its columns, as tall as the line where it
    /// grows there and as tall as itself otherwise.
    private void StandBlock(LayoutColumnBlock block, IReadOnlyList<LayoutItem> items, LayoutFrame band, LayoutEdgePlacement side, double shift,
        double endInset) {
        var held = block.Places.Select(place => (Place: place, Item: items.First(item => item.Id == place.ItemId))).ToList();
        if (side.Form.IsRail) {
            StandCells(held[0].Item, band, new(LayoutForm.Rail, InSide: true, side.Grid));
        } else if (held[0].Item is LayoutRow row) {
            var cells = band.Inset(leading: LayoutGrid.Inset, trailing: LayoutGrid.Inset + endInset);
            StandRow(row, cells with { Y = band.Y + (LayoutPieceKind.RowPoints - LayoutPieceKind.FieldPoints) / 2 + shift, Height = LayoutPieceKind.FieldPoints },
                new(LayoutForm.Row, InSide: true, side.Grid));
        } else {
            foreach (var (place, item) in held)
                if (item is LayoutPiece piece)
                    Stand(piece, new(LayoutForm.Column, InSide: true, side.Grid, FirstColumn: place.First), new(
                        band.X + LayoutGrid.Inset + place.First * side.Grid.Pitch, band.Y, side.Grid.Span(place.Columns),
                        place.Grows ? band.Height : Math.Min(band.Height, place.Height)));
        }
    }

    /// Stands `item` down a rail, in the middle of `band`: a piece as tall as
    /// the band, and a row's pieces each its cells, one above another.
    private void StandCells(LayoutItem item, LayoutFrame band, Place place) {
        var cell = band with { X = band.MidX - LayoutPieceKind.UnitPoints / 2, Width = LayoutPieceKind.UnitPoints };
        if (item is LayoutPiece alone) {
            Stand(alone, place, cell);
            return;
        }
        foreach (var piece in item.Pieces()) {
            cell = cell with { Height = Sizing(piece, place).FixedHeight ?? LayoutPieceKind.UnitPoints };
            Stand(piece, place, cell);
            cell = cell with { Y = cell.MaxY + LayoutPieceKind.GapPoints };
        }
    }

    #endregion

    #region Actions - Standing Across a Bar

    /// Stands what `bar` holds: its rows one above another, between the
    /// pieces that take both of them at its start and its end.
    public void StandBar(LayoutEdgePlacement bar) {
        var inner = bar.Frame.Inset(leading: LayoutGrid.Inset, trailing: LayoutGrid.Inset) with {
            Y = bar.Frame.Y + BarRowInset + (bar.Edge == LayoutEdge.Top ? TitleShift(LayoutEdge.UnitDepth) : 0),
            Height = drawing.SpanningHeight
        };
        var both = new Place(LayoutForm.Row, InSide: false, bar.Grid, LayoutEdge.MaximumBarRows);
        double Width(LayoutPiece piece) => piece.Component.AcrossMeasure(bar.Grid, both.Lines, column.PinCount, column.ExtensionPins).Full;
        var (start, end) = (inner.X, inner.MaxX);
        foreach (var piece in bar.Parts.Leading.OfType<LayoutPiece>()) {
            Stand(piece, both, inner with { X = start, Width = Width(piece) });
            start += Width(piece) + bar.Grid.Gap;
        }
        foreach (var piece in bar.Parts.Trailing.OfType<LayoutPiece>().Reverse()) {
            Stand(piece, both, inner with { X = end - Width(piece), Width = Width(piece) });
            end -= Width(piece) + bar.Grid.Gap;
        }
        var rows = bar.Parts.Body.OfType<LayoutRow>().ToList();
        for (var index = 0; index < rows.Count; index++)
            StandRow(rows[index], new(start, inner.Y + index * LayoutEdge.BarRowPitch, Math.Max(0, end - start), LayoutPieceKind.FieldPoints),
                new(LayoutForm.Row, InSide: false, bar.Grid, SharesBar: rows.Count > 1));
    }

    /// Stands what `corner` holds, where it is a corner of its own, on the
    /// bars' columns, `grid`: a row level with its bar's row nearest the
    /// window's edge.
    public void StandCorner(LayoutCornerPlacement corner, LayoutGridFacts grid) {
        if (corner.Row is not { } row) return;
        var y = corner.Corner.Bar == LayoutEdge.Top
            ? corner.Frame.Y + BarRowInset + TitleShift(LayoutEdge.UnitDepth)
            : corner.Frame.MaxY - BarRowInset - LayoutPieceKind.FieldPoints;
        var cells = corner.Frame.Inset(leading: LayoutGrid.Inset, trailing: LayoutGrid.Inset + corner.EndInset);
        StandRow(row, cells with { Y = y, Height = LayoutPieceKind.FieldPoints }, new(LayoutForm.Row, InSide: false, grid));
    }

    /// The room above and below a row's fields in the band of a bar's first
    /// row.
    private static double BarRowInset => (LayoutEdge.UnitDepth - LayoutPieceKind.FieldPoints) / 2;

    /// How far below the middle of a band `height` tall along the window's top
    /// its row stands, on the line of the window's own buttons.
    private double TitleShift(double height) => editor.TitleLine is { } line ? line - height / 2 : 0;

    #endregion

    #region Actions - Standing Along a Row

    /// Stands `row`'s pieces across `frame`, as the row fits: none folds into
    /// a menu, and a row that holds more than fits narrows every piece until
    /// it does. Each stands in the row's middle, as tall as it stands there.
    private void StandRow(LayoutRow row, LayoutFrame frame, Place place) {
        var pieces = row.Pieces().ToList();
        var entries = pieces.Select(piece => {
            var measure = piece.Component.AcrossMeasure(place.Grid, place.Lines, column.PinCount, column.ExtensionPins);
            return new LayoutRowFit.Entry(piece.Component, measure.Least, measure.Full, measure.Grows);
        }).ToList();
        var fit = new LayoutRowFit(entries, place.Grid.Gap, folds: false, more: 0, keepsInView: _ => false, keepsInReach: true);
        foreach (var (piece, spot) in pieces.Zip(fit.Fit(frame.Width).Spots)) {
            var height = Sizing(piece, place).FixedHeight ?? LayoutPieceKind.UnitPoints;
            Stand(piece, place, new(frame.X + spot.X, frame.MidY - height / 2, spot.Width, height), spot.IsFolded || spot.IsHidden);
        }
    }

    #endregion

    #region Actions - Sizing

    private void Stand(LayoutPiece piece, Place place, LayoutFrame frame, bool isFolded = false) {
        var resizing = piece.Component.Resizing(new(place.Form, place.InSide, frame.Width, place.Lines, place.Form.IsAcross ? place.Grid : null,
            place.Form == LayoutForm.Column ? place.Grid : null, place.FirstColumn, Math.Max(column.PinCount, editor.MostPins), column.PinCount,
            editor.PinnedPitch, editor.PinnedGap, column.TabRowPitch, editor.PinRows));
        standing.Add(new(piece.Id, frame, place.Form, Sizing(piece, place), resizing, isFolded));
    }

    private LayoutPieceSizing Sizing(LayoutPiece piece, Place place) => piece.Component.Sizing(new(place.Form, IsHeld: false, place.Grid,
        SpansRows: place.Lines > 1, place.SharesBar, place.InSide, InEditor: true, PinReach: null, drawing));

    #endregion
}
