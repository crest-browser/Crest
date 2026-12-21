using CrestCore.Contracts;

namespace CrestCore.Application;

/// Fits a row's pieces along the room it has. Room that holds nothing goes
/// first, the last first; then pieces fold away in their kinds' order, those
/// the row's More menu offers before those it drops, from the row's end, and
/// whatever the window keeps in view never folds. What is left narrows, each
/// piece giving up room in proportion to what it may give, or else those
/// that grow share the spare room by weight.
internal sealed class LayoutRowFit {
    #region Types

    /// A piece of the row with the widths it stands at.
    public sealed record Entry(LayoutComponent Component, double Least, double Full, bool Grows) {
        /// Whether it has anything to show: room it takes or grows into.
        public bool Shows => Full > 0 || Grows;
    }

    #endregion

    #region Static Variables

    /// How far past the room the row may run before anything gives way,
    /// for rounding.
    private const double Tolerance = 0.5;

    #endregion

    #region Variables

    private readonly IReadOnlyList<Entry> entries;
    private readonly double gap;
    private readonly bool folds;
    private readonly double more;
    private readonly Func<LayoutPiece, bool> keepsInView;
    private readonly bool keepsInReach;

    #endregion

    #region Constructors

    /// A fit of `entries`, `gap` apart, that folds pieces away where `folds`
    /// into a More menu `more` wide, never those `keepsInView` keeps, and
    /// where `keepsInReach`, as the layout editor keeps every piece in
    /// reach, narrows a row that holds more than fits even at every piece's
    /// least until it fits.
    public LayoutRowFit(IReadOnlyList<Entry> entries, double gap, bool folds, double more, Func<LayoutPiece, bool> keepsInView,
        bool keepsInReach = false) {
        this.entries = entries;
        this.gap = gap;
        this.folds = folds;
        this.more = more;
        this.keepsInView = keepsInView;
        this.keepsInReach = keepsInReach;
    }

    #endregion

    #region Actions - Fitting

    /// Where each piece stands along `width`.
    public LayoutRowPlacement Fit(double width) {
        var shown = Enumerable.Range(0, entries.Count).Where(index => entries[index].Shows).ToList();
        var showsMore = false;
        double LeastNeeded() => shown.Sum(index => entries[index].Least) + (showsMore ? more : 0)
            + Math.Max(0, shown.Count + (showsMore ? 1 : 0) - 1) * gap;
        foreach (var index in shown.Where(index => entries[index].Component.Squeeze.VanishesFirst).Reverse().ToList()) {
            if (LeastNeeded() <= width + Tolerance) break;
            shown.Remove(index);
        }
        var folded = new HashSet<int>();
        foreach (var index in folds ? FoldOrder() : []) {
            if (LeastNeeded() <= width + Tolerance) break;
            if (!shown.Remove(index)) continue;
            folded.Add(index);
            showsMore |= entries[index].Component.Kind.OffersMenuRow;
        }
        var widths = Widths(shown, width - (showsMore ? more + gap : 0));
        if (keepsInReach) Keep(widths, width - Math.Max(0, shown.Count - 1) * gap);
        var spots = new List<LayoutRowSpot>();
        var x = 0.0;
        for (var index = 0; index < entries.Count; index++) {
            var id = entries[index].Component.Piece.Id;
            if (widths.TryGetValue(index, out var standing)) {
                spots.Add(new(id, x, standing, LayoutPlacementState.Shown));
                x += standing + gap;
            } else {
                var isFolded = folded.Contains(index);
                spots.Add(new(id, x, 0, new LayoutPlacementState(IsFolded: isFolded, IsHidden: !isFolded, DropsTitles: false)));
            }
        }
        return new(spots, showsMore ? x : null);
    }

    /// How wide each of the `shown` pieces stands along `width`: those that
    /// keep their width at it, given up in proportion to what each may give
    /// where the row runs short, and those that grow at their least and a
    /// share of the spare room by weight.
    private Dictionary<int, double> Widths(IReadOnlyList<int> shown, double width) {
        var growers = shown.Where(index => entries[index].Grows).ToList();
        var fixedWidth = shown.Where(index => !entries[index].Grows).Sum(index => entries[index].Full);
        var growersLeast = growers.Sum(index => entries[index].Least);
        var gaps = Math.Max(0, shown.Count - 1) * gap;
        var spare = Math.Max(0, width - fixedWidth - gaps - growersLeast);
        var weights = growers.Sum(index => Math.Max(1, entries[index].Component.Weight));
        var shortfall = Math.Max(0, fixedWidth + gaps + growersLeast - width);
        var slack = shown.Sum(index => entries[index].Full - entries[index].Least);
        var giving = slack > 0 ? Math.Min(1, shortfall / slack) : 0;
        return shown.ToDictionary(index => index, index => {
            var entry = entries[index];
            return entry.Grows
                ? entry.Least + spare * Math.Max(1, entry.Component.Weight) / weights
                : entry.Full - (entry.Full - entry.Least) * giving;
        });
    }

    /// Keeps `widths` within `room` where the row holds more than fits even
    /// at every piece's least: each piece that isn't a control gives way to
    /// a cell, in proportion to what it may give, then every piece evenly.
    private void Keep(Dictionary<int, double> widths, double room) {
        var over = widths.Values.Sum() - room;
        if (over <= Tolerance) return;
        var gives = widths.ToDictionary(pair => pair.Key, pair =>
            entries[pair.Key].Component.Kind.ControlUnits is null ? Math.Max(0, pair.Value - LayoutPieceKind.UnitPoints) : 0);
        var total = gives.Values.Sum();
        if (total > 0) {
            var ratio = Math.Min(1, over / total);
            foreach (var index in gives.Keys) widths[index] -= gives[index] * ratio;
            over -= total * ratio;
        }
        if (over <= Tolerance) return;
        var scale = Math.Max(0, room) / Math.Max(1, widths.Values.Sum());
        foreach (var index in widths.Keys.ToList()) widths[index] *= scale;
    }

    /// The order the row folds its pieces in: their kinds' order, then those
    /// its More menu offers, then the rest, each from the row's end.
    private IEnumerable<int> FoldOrder() =>
        Enumerable.Range(0, entries.Count)
            .Where(index => entries[index].Shows && !keepsInView(entries[index].Component.Piece))
            .OrderBy(index => Rank(entries[index].Component.Kind))
            .ThenByDescending(index => index);

    private static int Rank(LayoutPieceKind kind) =>
        kind.FoldPriority > 0 ? kind.FoldPriority : kind.OffersMenuRow ? int.MaxValue - 1 : int.MaxValue;

    #endregion
}
