namespace CrestCore.Contracts;

/// How the rows make room while a carry holds a measured row: the row it
/// lifted from `SourceFrame` and the rows it hides; the room `Gap` opens,
/// `GapHeight` tall; whether the lifted row's room closes in its column,
/// which a tile's does not; the tile layouts that grow or shrink; the frames a
/// lifted selection leaves; and the height of the rows a selection carries.
public sealed record CarryLayout(CarryRowId SourceId, LayoutFrame SourceFrame, IReadOnlyList<CarryRowId> HiddenIds,
    CarryGap? Gap, bool ClosesSource, IReadOnlyList<CarryGrid> Grids, IReadOnlyList<LayoutFrame> RemovedFrames,
    double? BatchHeight, double GapHeight) {
    #region Static Variables

    /// How near two edges must come to count as meeting.
    private const double EdgeTolerance = 0.5;

    #endregion

    #region Variables

    /// Where the open room stands once the rows around it settle, or null
    /// while it opens none.
    [Resolved]
    public LayoutFrame? GapFrame => Gap is { } gap ? new(gap.Frame.X, Resting(gap.Frame.Y, gap.Frame), gap.Frame.Width, GapHeight) : null;

    #endregion

    #region Actions - Sizing

    /// The layout with the lifted row at `source`, its room `rowHeight` tall
    /// when the row is a tile, as tall as the row otherwise, or as tall as the
    /// selection it carries.
    internal CarryLayout Holding(LayoutFrame source, double rowHeight) =>
        this with { SourceFrame = source, GapHeight = BatchHeight ?? (ClosesSource ? source.Height : rowHeight) };

    #endregion

    #region Actions - Projecting

    /// Whether the carry hides the row `id`.
    internal bool Hides(CarryRowId id) => HiddenIds.Contains(id);

    /// Where `row` stands once the rows make room, or null where the carry
    /// hides it. A tile stands where the tile layout places it.
    internal LayoutFrame? Frame(CarryRow row) {
        if (!row.Arrangement.GivesWayDown) return row.Frame;
        if (Hides(row.Key)) return null;
        return Projected(row.Frame, containsGap: row.Key.Kind.OpensList && Gap?.ContainingFolders.Contains(row.Key.Id) == true);
    }

    /// Whether a list `section` at `frame` holds the open room: it is the
    /// room's list, it stands in a folder around it, or it reaches over it.
    internal bool HoldsGap(CarrySection section, LayoutFrame frame) =>
        Gap is { } gap && (section == gap.Section
            || (section.ParentFolderId is { } parent && gap.ContainingFolders.Contains(parent))
            || (frame.Y < gap.Frame.Y && frame.MaxY >= gap.Frame.Y));

    /// Where `frame` stands once the rows above it settle, taller by the open
    /// room where it holds it, or below the room where it stands under it.
    internal LayoutFrame Projected(LayoutFrame frame, bool containsGap) {
        double top = Resting(frame.Y, frame);
        LayoutFrame result = new(frame.X, top, frame.Width, Math.Max(0, Resting(frame.MaxY, frame) - top));
        if (Gap is not { } gap || GapFrame is not { } room || !SharesColumn(frame, gap.Frame)) return result;
        if (containsGap) return result with { Height = result.Height + GapHeight };
        return result.Y >= room.Y - EdgeTolerance ? result with { Y = result.Y + GapHeight } : result;
    }

    /// Where a point at `y` in the column of `frame` settles: up by the rows
    /// the carry lifted above it, and down or up by the tile layouts above it
    /// that grow or shrink.
    private double Resting(double y, LayoutFrame frame) {
        double result = y;
        if (SharesColumn(frame, SourceFrame)) {
            IReadOnlyList<LayoutFrame> intervals = RemovedFrames.Count > 0 ? RemovedFrames : ClosesSource ? [SourceFrame] : [];
            result -= intervals.Sum(interval => Math.Min(interval.Height, Math.Max(0, y - interval.Y)));
        }
        foreach (var grid in Grids)
            if (SharesColumn(frame, grid.Frame) && y >= grid.Frame.MaxY - EdgeTolerance) result += grid.HeightDelta;
        return result;
    }

    private static bool SharesColumn(LayoutFrame frame, LayoutFrame other) => frame.MaxX > other.X && frame.X < other.MaxX;

    #endregion
}
