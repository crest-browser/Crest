using CrestCore.Contracts;

namespace CrestCore.Application;

#region Types

/// A place a group opens for what is dragged over it: before the button at
/// `Index`, the group divided as `Split` says. `X` and `Y` are the middle of
/// the room it opens there, in a square one point wide.
internal sealed record LayoutGroupSpot(int Index, LayoutSplit Split, double X, double Y) {
    /// How far the spot's middle stands from the point at `x` and `y`.
    public double Distance(double x, double y) => Math.Sqrt(Math.Pow(X - x, 2) + Math.Pow(Y - y, 2));
}

#endregion

/// The places a button or a group of them offers for `joining` where `form`
/// draws it, in one line where only one fits: each of them one the place can
/// draw. The group's own buttons keep to where they stand. One gives up half
/// its room, or where they stand one after another the rest part, and only the
/// fourth, which makes two by two, may take any quarter. A group that is full
/// offers none.
internal sealed class LayoutGroupSpots(LayoutActions held, LayoutActions joining, LayoutForm form, bool oneLine) {
    #region Static Variables

    /// How much nearer another spot has to stand than the one aimed at before
    /// the aim moves there, so a pointer at a border doesn't hunt.
    private const double Hold = 0.05;

    #endregion

    #region Variables

    private readonly int total = held.Cells.Count + joining.Cells.Count;

    /// How the group stands now.
    private readonly LayoutCellArrangement standing =
        LayoutCellArrangement.InRun(held.Cells.Count, form, oneLine) ?? held.Arrangement;

    #endregion

    #region Actions - Offering

    /// Every spot, once for each place it opens, or for each side of the
    /// others where several buttons are dragged into more than a run. Where
    /// two ways open the same one, the way that keeps the dragged as they
    /// stood, then the one that moves the others least, and then the group's
    /// own split before another.
    public IReadOnlyList<LayoutGroupSpot> All() {
        if (joining.Cells.Count == 0 || total > LayoutActions.MaximumCells) return [];
        if (held.Cells.Count == 0) return [new(0, joining.IsGroup ? joining.Split : held.Split, 0.5, 0.5)];
        var bySide = joining.Cells.Count > 1 && LayoutCellArrangement.InRun(total, form, oneLine) is null;
        double Place(double at) => bySide ? Math.Sign(Math.Round(at - 0.5, 3)) : Math.Round(at, 3);
        return [.. Ways().GroupBy(way => (Place(way.Spot.X), Place(way.Spot.Y)))
            .Select(ways => ways.OrderByDescending(way => way.Keeps).ThenBy(way => way.Travel).First().Spot)];
    }

    /// The spot nearest the point at `x` and `y`, from the group's leading
    /// top corner in parts of its width and height, or the one `aimed` at
    /// before while no other is clearly nearer; null where there is none.
    public LayoutGroupSpot? Nearest(double x, double y, LayoutGroupTarget? aimed) {
        var spots = All();
        var nearest = spots.MinBy(spot => spot.Distance(x, y));
        var last = spots.FirstOrDefault(spot => spot.Index == aimed?.Index && spot.Split == aimed.Split);
        return last is not null && nearest is not null && last.Distance(x, y) <= nearest.Distance(x, y) + Hold ? last : nearest;
    }

    /// Each way the dragged may stand among the others, whether it `Keeps`
    /// them side by side or over one another as they stood, and how far the
    /// others move for it.
    private IEnumerable<(LayoutGroupSpot Spot, bool Keeps, double Travel)> Ways() {
        static (int Across, int Down) Standing(IEnumerable<LayoutFrame> parts) =>
            (parts.Select(part => part.X).Distinct().Count(), parts.Select(part => part.Y).Distinct().Count());
        foreach (var (split, grown) in Grown())
            for (var index = 0; index <= held.Cells.Count; index++)
                if (Opens(grown, index)) {
                    var room = grown.Parts.Skip(index).Take(joining.Cells.Count).ToList();
                    yield return (new(index, split, room.Average(part => part.MidX), room.Average(part => part.MidY)),
                        Standing(room) == Standing(joining.Parts), grown.Travel(standing, index, joining.Cells.Count));
                }
    }

    /// How as many buttons as there would be stand here, by the split that
    /// arranges them so.
    private IEnumerable<(LayoutSplit Split, LayoutCellArrangement As)> Grown() =>
        LayoutCellArrangement.InRun(total, form, oneLine) is { } run
            ? [(held.Split.First(split => split.Arrangement(total).StandsAs(run)) ?? held.Split, run)]
            : held.Split.BeforeOthers().Select(split => (split, split.Arrangement(total)));

    /// Whether `grown` opens a spot at `index`: along the run the group stands
    /// in, out of the room of one of its buttons, or in any quarter of two by
    /// two, what is dragged standing together wherever it can.
    private bool Opens(LayoutCellArrangement grown, int index) {
        var count = joining.Cells.Count;
        if (grown.Continues(standing)) return true;
        if (!grown.StandsTogether(index, count)) return false;
        return total == LayoutActions.MaximumCells ? grown.IsStacked
            : grown.Divides(standing, index, count) && grown.Moves(standing, index, count) == 1;
    }

    #endregion
}
