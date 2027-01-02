using CrestCore.Contracts;

namespace CrestCore.Application;

/// Fits a row's pieces along the room it has. Room that holds nothing goes
/// first, the last first; then pieces fold away in their own order, those
/// the row's More menu offers before those it drops, from the row's end, and
/// whatever the window keeps in view never folds. A piece that folded comes
/// back once a wider one that folded after it leaves it room. What is left
/// narrows, each
/// piece giving up room in proportion to what it may give, one that shows
/// either whole or as a button only once the others can give no more, or else
/// those that grow share the spare room by weight.
internal sealed class LayoutRowFit {
    #region Types

    /// A piece of the row with the widths it stands at.
    public sealed record Entry(LayoutComponent Component, double Least, double Full, bool Grows, double Whole = 0) {
        /// Whether it has anything to show: room it takes or grows into.
        public bool Shows => Full > 0 || Grows;

        /// Whether it stands whole or as a button, and nothing between.
        public bool Steps => Whole > Least && (Grows || Whole <= Full + Tolerance);

        /// It while it stands whole, which it narrows to and no further. One
        /// that grows starts from there.
        public Entry StandingWhole => !Steps ? this
            : Grows ? this with { Least = Whole, Full = Whole }
            : this with { Least = Math.Min(Whole, Full) };

        /// It as a button, which takes a button's room and leaves the rest,
        /// however it grows while whole.
        public Entry AsButton => this with { Full = Least, Grows = false, Whole = 0 };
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
    private readonly IReadOnlyList<Guid> hiddenButtons;

    #endregion

    #region Constructors

    /// A fit of `entries`, `gap` apart, that folds pieces away where `folds`
    /// into a More menu `more` wide, never those `keepsInView` keeps, and
    /// where `keepsInReach`, as the layout editor keeps every piece in
    /// reach, narrows a row that holds more than fits even at every piece's
    /// least until it fits.
    public LayoutRowFit(IReadOnlyList<Entry> entries, double gap, bool folds, double more, Func<LayoutPiece, bool> keepsInView,
        bool keepsInReach = false, IReadOnlyList<Guid>? hiddenButtons = null) {
        this.entries = entries;
        this.gap = gap;
        this.folds = folds;
        this.more = more;
        this.keepsInView = keepsInView;
        this.keepsInReach = keepsInReach;
        this.hiddenButtons = hiddenButtons ?? [];
    }

    #endregion

    #region Actions - Fitting

    /// Where each piece stands along `width`, and the widths between which
    /// the same pieces fold.
    public LayoutRowPlacement Fit(double width) {
        var shown = new List<int>(entries.Count);
        for (var i = 0; i < entries.Count; i++)
            if (entries[i].Shows) shown.Add(i);

        var countInMore = 0;
        var (least, most) = (0.0, double.PositiveInfinity);
        bool Fits() {
            var needsMore = countInMore > 0;
            var needed = Minimum(entries, shown) + (needsMore ? more : 0)
                + Math.Max(0, shown.Count + (needsMore ? 1 : 0) - 1) * gap;
            var fits = needed <= width + Tolerance;
            if (fits) least = Math.Max(0, needed - Tolerance);
            else most = Math.Min(most, needed - Tolerance);
            return fits;
        }

        // Most rows already fit. Only look up priorities and build menu
        // entries when the row still runs short after it gives up empty room.
        var fits = false;
        for (var i = shown.Count - 1; i >= 0; i--) {
            if (!entries[shown[i]].Component.Squeeze.VanishesFirst) continue;
            fits = Fits();
            if (fits) break;
            shown.RemoveAt(i);
        }
        // A width is a boundary only if another piece can actually give
        // way. Testing after the final fold would split one stable range.
        Dictionary<int, LayoutPiece?>? folded = null;
        if (folds && !fits && shown.Exists(index => !keepsInView(entries[index].Component.Piece)) && !Fits()) {
            var order = FoldOrder(shown);
            folded = [];
            var count = 0;
            foreach (var index in order) {
                shown.Remove(index);
                var item = entries[index].Component.InMore(hiddenButtons);
                folded.Add(index, item);
                if (item is not null) countInMore++;
                count++;
                if (count < order.Length && Fits()) break;
            }
            // The last fold made room. Try bringing back earlier pieces in
            // reverse order, remembering what each contributed to the menu.
            for (var i = count - 2; i >= 0; i--) {
                var index = order[i];
                var hasItem = folded[index] is not null;
                shown.Add(index);
                if (hasItem) countInMore--;
                if (Fits()) {
                    folded.Remove(index);
                } else {
                    shown.RemoveAt(shown.Count - 1);
                    if (hasItem) countInMore++;
                }
            }
        }

        var widths = Widths(shown, width - (countInMore > 0 ? more + gap : 0));
        if (keepsInReach) Keep(widths, shown, width - Math.Max(0, shown.Count - 1) * gap);
        var spots = new LayoutRowSpot[entries.Count];
        var menu = new LayoutPiece[countInMore];
        var next = 0;
        var x = 0.0;
        for (var index = 0; index < entries.Count; index++) {
            var id = entries[index].Component.Piece.Id;
            if (widths[index] is { } standing) {
                spots[index] = new(id, x, standing, IsFolded: false, IsHidden: false);
                x += standing + gap;
            } else if (folded is not null && folded.TryGetValue(index, out var item)) {
                spots[index] = new(id, x, 0, IsFolded: true, IsHidden: false);
                if (item is not null) menu[next++] = item;
            } else {
                spots[index] = new(id, x, 0, IsFolded: false, IsHidden: true);
            }
        }
        return new(spots, countInMore > 0 ? x : null, new(least, most, LeastSidebar: 0, MostSidebar: double.PositiveInfinity), menu);
    }

    private static double Minimum(IReadOnlyList<Entry> standing, List<int> shown) {
        var minimum = 0.0;
        foreach (var index in shown) minimum += standing[index].Least;
        return minimum;
    }

    /// How wide each of the `shown` pieces stands along `width`: those that
    /// keep their width at it, given up in proportion to what each may give
    /// where the row runs short, and those that grow at their least and a
    /// share of the spare room by weight.
    private double?[] Widths(List<int> shown, double width) {
        var standing = Stepped(shown, width);
        double fixedWidth = 0, growersLeast = 0, slack = 0;
        var weights = 0;
        foreach (var index in shown) {
            var entry = standing[index];
            if (entry.Grows) {
                growersLeast += entry.Least;
                weights += Math.Max(1, entry.Component.Weight);
            } else {
                fixedWidth += entry.Full;
            }
            slack += entry.Full - entry.Least;
        }
        var gaps = Math.Max(0, shown.Count - 1) * gap;
        var spare = Math.Max(0, width - fixedWidth - gaps - growersLeast);
        var shortfall = Math.Max(0, fixedWidth + gaps + growersLeast - width);
        var giving = slack > 0 ? Math.Min(1, shortfall / slack) : 0;
        var widths = new double?[entries.Count];
        foreach (var index in shown) {
            var entry = standing[index];
            widths[index] = entry.Grows
                ? entry.Least + spare * Math.Max(1, entry.Component.Weight) / weights
                : entry.Full - (entry.Full - entry.Least) * giving;
        }
        return widths;
    }

    /// The row's pieces as they stand along `width`: those that step stay
    /// whole while the rest can narrow enough for them, and past that become
    /// buttons, the widest first, until the row fits.
    private IReadOnlyList<Entry> Stepped(List<int> shown, double width) {
        List<int>? steps = null;
        foreach (var index in shown)
            if (entries[index].Steps) (steps ??= []).Add(index);
        if (steps is null) return entries;

        var standing = entries.ToArray();
        foreach (var index in steps) standing[index] = entries[index].StandingWhole;
        var gaps = Math.Max(0, shown.Count - 1) * gap;
        foreach (var index in steps.OrderByDescending(index => entries[index].Whole)) {
            if (Minimum(standing, shown) + gaps <= width + Tolerance) break;
            standing[index] = entries[index].AsButton;
        }
        return standing;
    }

    /// Keeps `widths` within `room` where the row holds more than fits even
    /// at every piece's least: each piece that isn't a control gives way to
    /// a cell, in proportion to what it may give, then every piece evenly but
    /// those that keep their width.
    private void Keep(double?[] widths, List<int> shown, double room) {
        double Width(int index) => widths[index].GetValueOrDefault();
        var over = shown.Sum(Width) - room;
        if (over <= Tolerance) return;
        double Gives(int index) => entries[index].Component.Kind.IsControl ? 0 : Math.Max(0, Width(index) - LayoutPieceKind.UnitPoints);
        var total = shown.Sum(Gives);
        if (total > 0) {
            var ratio = Math.Min(1, over / total);
            foreach (var index in shown) widths[index] -= Gives(index) * ratio;
            over -= total * ratio;
        }
        if (over <= Tolerance) return;
        var narrowing = shown.Where(index => !entries[index].Component.Squeeze.KeepsWidth).ToList();
        var flexible = narrowing.Sum(Width);
        var kept = shown.Sum(Width) - flexible;
        var scale = Math.Max(0, room - kept) / Math.Max(1, flexible);
        foreach (var index in narrowing) widths[index] *= scale;
    }

    /// The order the row folds its pieces in: their own order, then those
    /// its More menu offers, then the rest, each from the row's end.
    private int[] FoldOrder(List<int> shown) =>
        [.. shown.Where(index => !keepsInView(entries[index].Component.Piece))
            .OrderBy(index => Rank(entries[index].Component))
            .ThenByDescending(index => index)];

    private static int Rank(LayoutComponent component) {
        var priority = component.FoldPriority;
        return priority > 0 ? priority : component.OffersMenuRow ? int.MaxValue - 1 : int.MaxValue;
    }

    #endregion
}
