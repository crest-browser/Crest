namespace CrestCore.Contracts;

/// How this device lays out its bar on a phone, or in a window as narrow as
/// one: the edge it stands on, the row of pieces with the address among them,
/// the piece at each end of the address, and the column of buttons beside it
/// on a folding phone. It is device-local and never synced.
///
/// `Row` and `Column` hold what the person put there, whatever the screen has
/// room for: `FitBar` answers what shows. Until the person customizes it, it
/// is Crest's own. `IsReadOnly` marks one a later build wrote, which this
/// build shows as Crest's own and never changes. `Revision` counts the
/// changes, so an edit begun on an older one is refused.
public sealed record BarLayout(BarEdge Edge, IReadOnlyList<BarPiece> Row, BarPiece? Lead, BarPiece? Trail,
    IReadOnlyList<BarPiece> Column, bool IsCustomized, bool IsReadOnly, long Revision) {
    #region Static Variables

    /// The most buttons the column shows.
    internal const int MaximumInColumn = 6;

    #endregion

    #region Variables

    /// The piece a new button stands before: Tabs where it follows the
    /// address, or null for the row's end.
    internal BarPiece? NewcomersPlace =>
        Row.SkipWhile(piece => piece != BarPiece.Address).FirstOrDefault(piece => piece == BarPiece.Tabs);

    #endregion

    #region Actions - Settling

    /// The bar of a device whose person arranged none, at `revision`: Crest's
    /// own, at the bottom.
    internal static BarLayout Untouched(long revision) =>
        BarPreset.Crest.Layout(BarEdge.Bottom, revision) with { IsCustomized = false };

    /// This bar with every piece standing once, where it first stands in the
    /// row, at the address's ends or in the column, and the address in the
    /// row only, first where the row had none.
    internal BarLayout Settled() {
        HashSet<BarPiece> standing = [];
        List<BarPiece> row = [.. Row.Where(standing.Add)];
        if (standing.Add(BarPiece.Address)) row.Insert(0, BarPiece.Address);
        return this with {
            Row = row,
            Lead = Lead is { } lead && standing.Add(lead) ? lead : null,
            Trail = Trail is { } trail && standing.Add(trail) ? trail : null,
            Column = [.. Column.Where(standing.Add)]
        };
    }

    #endregion

    #region Actions - Placing

    /// Whether `piece` stands anywhere in the bar or its column.
    internal bool Holds(BarPiece piece) => Row.Contains(piece) || Lead == piece || Trail == piece || Column.Contains(piece);

    /// This bar with `other` where `piece` stands, or with nothing there.
    internal BarLayout Replacing(BarPiece piece, BarPiece? other) {
        List<BarPiece> Replaced(IReadOnlyList<BarPiece> pieces) =>
            [.. pieces.Select(standing => standing == piece ? other : standing).OfType<BarPiece>()];
        return this with {
            Row = Replaced(Row),
            Lead = Lead == piece ? other : Lead,
            Trail = Trail == piece ? other : Trail,
            Column = Replaced(Column)
        };
    }

    /// This bar without `piece`.
    internal BarLayout Without(BarPiece piece) => Replacing(piece, null);

    /// This bar with `piece` taken from wherever it stands and put in the row
    /// before `before`, or at the end where the row doesn't hold that.
    internal BarLayout PuttingInRow(BarPiece piece, BarPiece? before) {
        var bar = Without(piece);
        return bar with { Row = Putting(piece, before, bar.Row) };
    }

    /// The same, in the column.
    internal BarLayout PuttingInColumn(BarPiece piece, BarPiece? before) {
        var bar = Without(piece);
        return bar with { Column = Putting(piece, before, bar.Column) };
    }

    private static List<BarPiece> Putting(BarPiece piece, BarPiece? before, IReadOnlyList<BarPiece> pieces) =>
        [.. pieces.TakeWhile(standing => standing != before), piece, .. pieces.SkipWhile(standing => standing != before)];

    #endregion

    #region Actions - Equality

    /// Whether `other` stands the same pieces in the same places, whichever
    /// edge either is on. The column counts only where `countsColumn`, since
    /// most screens have none.
    internal bool ArrangesAlike(BarLayout other, bool countsColumn) =>
        Row.SequenceEqual(other.Row) && Lead == other.Lead && Trail == other.Trail && (!countsColumn || Column.SequenceEqual(other.Column));

    public bool Equals(BarLayout? other) =>
        other is not null && Edge == other.Edge && ArrangesAlike(other, countsColumn: true) && IsCustomized == other.IsCustomized
        && IsReadOnly == other.IsReadOnly && Revision == other.Revision;

    public override int GetHashCode() => HashCode.Combine(Edge, Row.Count, Lead, Trail, Column.Count, IsCustomized, IsReadOnly, Revision);

    #endregion
}
