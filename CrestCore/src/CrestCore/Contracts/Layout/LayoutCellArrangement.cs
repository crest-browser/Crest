namespace CrestCore.Contracts;

#region Types

/// Where one cell lies in its arrangement, over `Columns` of its columns from
/// the first at `Column` and `Rows` of its rows from the first at `Row`.
internal sealed record LayoutCellSpot(int Column, int Row, int Columns = 1, int Rows = 1);

#endregion

/// How the buttons of a group share its room: evenly over `across` columns and
/// `down` rows of cells, each button on its own spot. Columns count from the
/// leading edge, so they mirror where reading goes right to left. The group
/// itself takes from `LeastColumns` to `MostColumns` of its row's columns.
internal sealed class LayoutCellArrangement {
    #region Static Variables

    /// One button in all of it.
    public static readonly LayoutCellArrangement Whole = new(across: 1, down: 1, spots: [new(0, 0)]);

    /// Two side by side, in one of a row's columns or in two.
    public static readonly LayoutCellArrangement LeftAndRight = new(across: 2, down: 1, spots: [new(0, 0), new(1, 0)], mostColumns: 2);

    /// One over the other.
    public static readonly LayoutCellArrangement TopAndBottom = new(across: 1, down: 2, spots: [new(0, 0), new(0, 1)]);

    /// A tall one first, with two after it, one over the other.
    public static readonly LayoutCellArrangement LargeFirst =
        new(across: 2, down: 2, spots: [new(0, 0, Rows: 2), new(1, 0), new(1, 1)], leastColumns: 2, mostColumns: 2);

    /// A wide one over two side by side.
    public static readonly LayoutCellArrangement LargeOnTop =
        new(across: 2, down: 2, spots: [new(0, 0, Columns: 2), new(0, 1), new(1, 1)], leastColumns: 2, mostColumns: 2);

    /// Three side by side.
    public static readonly LayoutCellArrangement ThreeAcross =
        new(across: 3, down: 1, spots: [new(0, 0), new(1, 0), new(2, 0)], leastColumns: 2, mostColumns: 2);

    /// Two over two.
    public static readonly LayoutCellArrangement TwoByTwo =
        new(across: 2, down: 2, spots: [new(0, 0), new(1, 0), new(0, 1), new(1, 1)], leastColumns: 2, mostColumns: 2);

    #endregion

    #region Variables

    /// The fewest of its row's columns the group takes, which it starts at.
    public int LeastColumns { get; }

    /// The most of its row's columns a person widens the group to.
    public int MostColumns { get; }

    /// Whether any button stands over another.
    public bool IsStacked => down > 1;

    private readonly int across;
    private readonly int down;
    private readonly IReadOnlyList<LayoutCellSpot> spots;

    #endregion

    #region Constructors

    private LayoutCellArrangement(int across, int down, IReadOnlyList<LayoutCellSpot> spots, int leastColumns = 1, int mostColumns = 1) {
        this.across = across;
        this.down = down;
        this.spots = spots;
        LeastColumns = leastColumns;
        MostColumns = mostColumns;
    }

    #endregion

    #region Actions - Making

    /// `count` buttons side by side, as where only one row of them fits.
    public static LayoutCellArrangement InLine(int count) => new(count, down: 1, [.. Enumerable.Range(0, count).Select(at => new LayoutCellSpot(at, 0))]);

    /// `count` buttons one over another, as down a rail.
    public static LayoutCellArrangement InStack(int count) => new(across: 1, count, [.. Enumerable.Range(0, count).Select(at => new LayoutCellSpot(0, at))]);

    #endregion

    #region Actions - Placing

    /// Where each button stands in `room`, in reading order, `gap` from the
    /// next.
    public IReadOnlyList<LayoutFrame> Frames(LayoutFrame room, double gap) {
        var width = (room.Width - (across - 1) * gap) / across;
        var height = (room.Height - (down - 1) * gap) / down;
        return [.. spots.Select(spot => new LayoutFrame(room.X + spot.Column * (width + gap), room.Y + spot.Row * (height + gap),
            spot.Columns * (width + gap) - gap, spot.Rows * (height + gap) - gap))];
    }

    /// Where each button takes a press while they stand in `frames`, `gap`
    /// apart: halfway to the next button, and to the edge of `reach` on a side
    /// where there is none.
    public IReadOnlyList<LayoutFrame> Presses(IReadOnlyList<LayoutFrame> frames, LayoutFrame reach, double gap) =>
        [.. spots.Zip(frames, (spot, frame) => {
            var left = spot.Column == 0 ? reach.X : frame.X - gap / 2;
            var top = spot.Row == 0 ? reach.Y : frame.Y - gap / 2;
            var right = spot.Column + spot.Columns == across ? reach.X + reach.Width : frame.X + frame.Width + gap / 2;
            var bottom = spot.Row + spot.Rows == down ? reach.Y + reach.Height : frame.Y + frame.Height + gap / 2;
            return new LayoutFrame(left, top, right - left, bottom - top);
        })];

    #endregion
}
