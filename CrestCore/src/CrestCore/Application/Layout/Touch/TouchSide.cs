using CrestCore.Contracts;

namespace CrestCore.Application;

/// A side of the wide touch window: how wide it may stand for the rows of
/// buttons it holds, where its width settles as a person drags it, and how it
/// makes room for the window's own buttons.
internal sealed record TouchSide(LayoutRegion Region) {
    #region Variables

    /// The narrowest it stands as a wide side: wide enough for its widest row
    /// of buttons, at its head or its foot.
    public double LeastWidth =>
        Math.Min(Region.Items.OfType<LayoutRow>().Select(RowWidth).Append(TouchLayoutSizes.LeastSide).Max(), TouchLayoutSizes.MostSide);

    /// Its items in the parts it draws them in, each a line of its own: from
    /// the first of the Space's own pieces to the last pages with the Space,
    /// under its head and over its foot. A side with none is all head.
    private LayoutEdgeParts Parts {
        get {
            var items = Region.Items.ToList();
            var (first, last) = (items.FindIndex(IsSpacePiece), items.FindLastIndex(IsSpacePiece));
            return first < 0 ? new([], items, [], [], []) : new([], items[..first], items[first..(last + 1)], items[(last + 1)..], []);
        }
    }

    #endregion

    #region Actions - Sizing

    /// Where a side dragged to `width` settles: closed, a rail, or as wide as it
    /// was left. One that holds anything never closes.
    public double Settled(double width) {
        if (width < TouchLayoutSizes.SettlesClosed && Region.Items.Count == 0) return 0;
        if (width < TouchLayoutSizes.SettlesAsRail) return TouchLayoutSizes.Rail;
        return Math.Max(LeastWidth, Math.Min(Math.Round(width), TouchLayoutSizes.MostSide));
    }

    /// How wide it draws where a person keeps it `width` wide and the window has
    /// `room` for it, never under its least and no wider than `most`.
    public double Drawn(double width, double most, double room) => Region.IsRail
        ? TouchLayoutSizes.Rail : Math.Max(LeastWidth, Math.Min(Math.Min(width, most), room));

    /// As `Drawn`, but a rail where the window has no room for its least.
    public double GivingWay(double width, double most, double room) =>
        room < LeastWidth ? TouchLayoutSizes.Rail : Drawn(width, most, room);

    /// How wide `row` needs its side to be, each piece at its least. Room
    /// between buttons counts for nothing.
    private static double RowWidth(LayoutRow row) => TouchLayoutSizes.SideRowInsets + row.Pieces()
        .Select(piece => TouchLayoutPiece.Widths(piece).InSide).Where(width => width > 0).Sum(width => width + TouchLayoutSizes.SideGap);

    #endregion

    #region Actions - Placing

    /// How it stands `width` wide where it may be up to `most`, keeping clear of
    /// `buttons`, the window's own, where they are over it.
    public TouchSidePlacement Placed(double width, double most, LayoutFrame? buttons) {
        var isRail = LayoutEdge.IsRailWidth(width);
        var startsBeside = buttons is not null && !isRail && Region.Items.FirstOrDefault() is LayoutRow row
            && width >= RowWidth(row) + buttons.MaxX;
        return new(Region.Edge, isRail, width, isRail ? width : LeastWidth, isRail ? width : Math.Max(LeastWidth, most),
            HeadInset: buttons is not null && startsBeside ? buttons.MaxX : 0,
            TopInset: buttons is not null && !startsBeside ? buttons.MaxY : 0, Parts);
    }

    private static bool IsSpacePiece(LayoutItem item) => item.Pieces().Any(piece => piece.Kind.IsPerSpace);

    #endregion
}
