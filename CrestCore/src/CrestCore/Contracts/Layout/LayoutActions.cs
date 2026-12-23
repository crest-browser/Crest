namespace CrestCore.Contracts;

/// What one button of the window's chrome runs. A null `Command` is one a
/// later build added: the button keeps its place, and the device store keeps
/// what it runs. One that `Hides` leaves its row while its command can't run,
/// rather than dimming.
public sealed record LayoutActionCell(Guid Id, BrowserCommand? Command, bool Hides) {
    #region Actions - Checking

    /// Whether the button may leave its row: any but the site's, which a
    /// page's prompts ask from.
    internal static bool MayHide(BrowserCommand? command) => command?.Button?.View.AsksForSite != true;

    #endregion
}

/// The buttons a piece of actions holds, in reading order.
public sealed record LayoutActions(IReadOnlyList<LayoutActionCell> Cells) {
    #region Static Variables

    /// The most buttons a piece holds.
    internal const int MaximumCells = 1;

    #endregion

    #region Actions - Checking

    /// The first rule the buttons break, counting each into `identities`, or
    /// null: there is one, no more than a piece holds, each runs a command
    /// that may stand in a layout, and the site's never hides.
    internal LayoutProblem? Problem(HashSet<Guid> identities) {
        if (Cells.Count is < 1 or > MaximumCells) return LayoutProblem.NoForm;
        foreach (var cell in Cells) {
            if (!identities.Add(cell.Id)) return LayoutProblem.RepeatedIdentity;
            if (cell.Command is { Button: null } || (cell.Hides && !LayoutActionCell.MayHide(cell.Command))) return LayoutProblem.NoForm;
        }
        return null;
    }

    /// The buttons as they may stand: the site's always showing.
    internal LayoutActions Fitted() =>
        this with { Cells = [.. Cells.Select(cell => cell with { Hides = cell.Hides && LayoutActionCell.MayHide(cell.Command) })] };

    /// The buttons with no identities.
    internal LayoutActions Anonymous() => this with { Cells = [.. Cells.Select(cell => cell with { Id = Guid.Empty })] };

    #endregion

    #region Actions - Equality

    public bool Equals(LayoutActions? other) => other is not null && Cells.SequenceEqual(other.Cells);

    public override int GetHashCode() => HashCode.Combine(Cells.Count, Cells.FirstOrDefault());

    #endregion
}
