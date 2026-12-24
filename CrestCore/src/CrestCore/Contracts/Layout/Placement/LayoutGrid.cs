namespace CrestCore.Contracts;

/// The columns a width holds, which every piece across a side or a bar stands
/// on: as many as fit at about the designed column's width, `Inset` in from
/// each end and `Gap` apart. A bar carries the sidebar's columns across the
/// page, so a piece is as wide in a bar as in the side.
public sealed record LayoutGrid(int Count, double Column, double Gap) {
    #region Static Variables

    /// How far the columns stand in from each end.
    public const double Inset = 8;

    /// The gap between columns at the standard spacing.
    public const double DesignedGap = 8;

    /// The narrowest gap the tightest spacing leaves.
    public const double LeastGap = 2;

    /// How many columns the standard side holds.
    public const int StandardCount = 6;

    /// How many columns the narrowest sidebar holds: the window's buttons,
    /// the sidebar's own, and the group of back, forward and reload.
    public const int LeastSidebarCount = 5;

    /// A column's width in the standard side at the standard spacing.
    public const double DesignedColumn =
        (LayoutEdge.StandardSideWidth - 2 * Inset - (StandardCount - 1) * DesignedGap) / StandardCount;

    #endregion

    #region Variables

    /// From one column's start to the next one's.
    public double Pitch => Column + Gap;

    /// The columns as a piece that stands on them is sized by them.
    internal LayoutGridFacts Facts => new(Count, Gap, Pitch);

    #endregion

    #region Actions - Making

    /// The columns `width` holds, `gap` apart.
    public static LayoutGrid Across(double width, double gap) {
        var usable = Math.Max(0, width - 2 * Inset);
        var count = Math.Max(1, (int)Math.Round((usable + gap) / (DesignedColumn + gap), MidpointRounding.AwayFromZero));
        return new(count, Math.Max(0, (usable - (count - 1) * gap) / count), gap);
    }

    /// The standard side's columns, `gap` apart.
    public static LayoutGrid Standard(double gap) => Across(LayoutEdge.StandardSideWidth, gap);

    #endregion

    #region Actions - Measuring

    /// How wide `columns` columns stand, with the gaps between them.
    public double Span(int columns) => columns <= 0 ? 0 : columns * Column + (columns - 1) * Gap;

    /// The fewest designed columns that reach `width`.
    public static int Columns(double reaching, double gap) =>
        Math.Max(1, (int)Math.Ceiling((reaching + gap - 0.5) / (DesignedColumn + gap)));

    /// The narrowest width that still holds `columns` columns.
    public static double Floor(int columns, double gap) =>
        columns <= 0 ? 0 : Math.Ceiling(Reach(columns - 0.5, gap));

    /// The width that holds `columns` designed columns exactly.
    public static double Width(int columns, double gap) => Math.Ceiling(Reach(columns, gap));

    /// How wide `columns` designed columns stand, part of one counted as that
    /// much of it. A width turns from one count of columns to the next
    /// halfway between them.
    internal static double Reach(double columns, double gap) => 2 * Inset + columns * (DesignedColumn + gap) - gap;

    /// The widths a side settles at with its columns `gap` apart, as a bar
    /// settles at a whole number of rows: a rail one unit deep, then a wide
    /// side at each count of columns from two that a wide side may hold.
    public static IReadOnlyList<double> SideWidths(double gap) => [
        LayoutEdge.RailMinimumWidth,
        .. Enumerable.Range(2, LayoutPiece.MaximumBreadth * 2).Select(columns => Width(columns, gap))
            .TakeWhile(width => width <= LayoutEdge.WideMaximumWidth).Where(width => width >= LayoutEdge.WideMinimumWidth)
    ];

    /// The width a side settles at nearest `width`, its columns `gap` apart,
    /// or closed short of half a rail, where only a side that holds nothing
    /// may stand.
    public static double SettledSideWidth(double width, double gap) =>
        !(width >= LayoutEdge.RailMinimumWidth / 2) ? 0 : SideWidths(gap).MinBy(settled => Math.Abs(settled - width));

    #endregion
}
