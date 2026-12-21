using CrestCore.Contracts;

namespace CrestCore.Application;

/// The slots a run of rows stands in while a carry passes them, in columns
/// a stride apart across and lines a stride apart down, so a row moves from
/// the slot it stood in to the one the carried row leaves it.
internal sealed class CarrySlots {
    #region Variables

    private readonly int columns;
    private readonly double columnStride;
    private readonly double lineStride;

    #endregion

    #region Constructors

    private CarrySlots(int columns, double columnStride, double lineStride) {
        this.columns = columns;
        this.columnStride = columnStride;
        this.lineStride = lineStride;
    }

    #endregion

    #region Actions - Building

    /// Slots one under another, `stride` apart.
    internal static CarrySlots Down(double stride) => new(columns: 1, columnStride: 0, lineStride: stride);

    /// Slots side by side on one line, `stride` apart.
    internal static CarrySlots Across(double stride) => new(columns: int.MaxValue, columnStride: stride, lineStride: 0);

    /// Slots across lines as `ordered` stand: as many columns as its first
    /// line holds, and the nearest pitch between them across and down, or
    /// slots down `fallback` apart when there are none.
    internal static CarrySlots Measured(IReadOnlyList<LayoutFrame> ordered, double fallback) {
        if (ordered.Count == 0) return Down(fallback);
        var first = ordered[0];
        List<LayoutFrame> line = [.. ordered.Where(frame => frame.Y == first.Y)];
        return new(Math.Max(line.Count, 1), Stride([.. line.Select(frame => frame.X)], first.Width),
            Stride([.. ordered.Select(frame => frame.Y)], first.Height));
    }

    /// The smallest step between neighbouring `positions`, or `fallback`
    /// when none moves.
    private static double Stride(IReadOnlyList<double> positions, double fallback) {
        List<double> pitches = [.. positions.Zip(positions.Skip(1), (first, second) => Math.Abs(second - first))
            .Where(pitch => pitch > 0)];
        return pitches.Count == 0 ? fallback : pitches.Min();
    }

    #endregion

    #region Actions - Moving

    /// How far the candidate at `candidateIndex` moves while the carried row
    /// that stood in `draggedSlot` aims at `insertionIndex`.
    internal CarryPoint Displacement(int candidateIndex, int draggedSlot, int insertionIndex) {
        int current = candidateIndex < draggedSlot ? candidateIndex : candidateIndex + 1;
        int desired = candidateIndex < insertionIndex ? candidateIndex : candidateIndex + 1;
        if (current == desired) return new(0, 0);
        return new(((desired % columns) - (current % columns)) * columnStride,
            ((desired / columns) - (current / columns)) * lineStride);
    }

    #endregion
}
