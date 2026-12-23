namespace CrestCore.Contracts;

/// What one button of the window's chrome runs. A null `Command` is one a
/// later build added: the button keeps its place, and the device store keeps
/// what it runs. One that `Hides` leaves its row while its command can't run,
/// rather than dimming. A button keeps its identity as it joins a group,
/// moves within it and leaves it.
public sealed record LayoutActionCell(Guid Id, BrowserCommand? Command, bool Hides) {
    #region Variables

    /// Whether it is the Site Controls, which a page's prompts ask from.
    internal bool IsSiteControls => Command?.Button?.View.AsksForSite == true;

    #endregion

    #region Actions - Checking

    /// Whether the button may leave its row: any but the site's, which a
    /// page's prompts ask from.
    internal static bool MayHide(BrowserCommand? command) => command?.Button?.View.MayHide != false;

    #endregion
}

/// The buttons a piece of actions holds, in reading order, and how they
/// divide it. A plain button is a group of one.
public sealed record LayoutActions(LayoutSplit Split, IReadOnlyList<LayoutActionCell> Cells) {
    #region Static Variables

    /// The most buttons a piece holds.
    internal const int MaximumCells = 4;

    /// How tall buttons that stand over one another stand across a row,
    /// together: taller than one alone, and no taller than the row.
    internal const double StackPoints = 44;

    /// How tall they stand across a side's row, whose band leaves no room
    /// before what is under it: as tall as its fields, so there is room for an
    /// editor's ring even where the row stands low, on the line of the
    /// window's buttons.
    internal const double SideStackPoints = LayoutPieceKind.FieldPoints;

    #endregion

    #region Variables

    /// Whether there is more than one button.
    internal bool IsGroup => Cells.Count > 1;

    /// How the split arranges as many buttons as there are.
    internal LayoutCellArrangement Arrangement => Split.Arrangement(Cells.Count);

    #endregion

    #region Actions - Making

    /// `cell` alone, as a plain button.
    internal static LayoutActions Alone(LayoutActionCell cell) => new(LayoutSplit.Columns, [cell]);

    #endregion

    #region Actions - Editing

    /// The buttons with `joining` after them, or null where that is more than
    /// a piece holds.
    internal LayoutActions? Joined(LayoutActions joining) =>
        Cells.Count + joining.Cells.Count > MaximumCells ? null : this with { Cells = [.. Cells, .. joining.Cells] };

    /// The buttons `keeps` keeps. One left alone is a plain button, and none
    /// is no piece at all.
    internal LayoutActions? Keeping(Func<LayoutActionCell, bool> keeps) {
        var kept = Cells.Where(keeps).ToList();
        if (kept.Count == Cells.Count) return this;
        return kept.Count == 0 ? null : kept.Count == 1 ? Alone(kept[0]) : this with { Cells = kept };
    }

    /// The buttons with `id` at `index` among the others, held to their ends.
    internal LayoutActions Reordering(Guid id, int index) {
        if (Cells.FirstOrDefault(cell => cell.Id == id) is not { } moved) return this;
        var cells = Cells.Where(cell => cell.Id != id).ToList();
        cells.Insert(Math.Clamp(index, 0, cells.Count), moved);
        return this with { Cells = cells };
    }

    /// The buttons, each whose identity is among `taken` given the first one
    /// named from it that isn't.
    internal LayoutActions Freed(IReadOnlySet<Guid> taken) {
        Guid Free(Guid id) {
            while (taken.Contains(id)) id = LayoutFixedIds.Cell(id);
            return id;
        }
        return this with { Cells = [.. Cells.Select(cell => cell with { Id = Free(cell.Id) })] };
    }

    /// The buttons with those `chosen` leaving their row while their command
    /// can't run when `hides`, each where it may.
    internal LayoutActions Hiding(Func<LayoutActionCell, bool> chosen, bool hides) =>
        (this with { Cells = [.. Cells.Select(cell => chosen(cell) ? cell with { Hides = hides } : cell)] }).Fitted();

    #endregion

    #region Actions - Offering

    /// The splits a person may choose for as many buttons as there are.
    internal IEnumerable<LayoutSplitOffer> SplitOffers() =>
        LayoutSplit.All.Where(split => split.IsOffered(Cells.Count)).Select(split => {
            var arrangement = split.Arrangement(Cells.Count);
            return new LayoutSplitOffer(split, arrangement.Frames(new(0, 0, 1, 1), gap: 0), arrangement == Arrangement);
        });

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

    public bool Equals(LayoutActions? other) => other is not null && Split == other.Split && Cells.SequenceEqual(other.Cells);

    public override int GetHashCode() => HashCode.Combine(Split, Cells.Count, Cells.FirstOrDefault());

    #endregion
}
