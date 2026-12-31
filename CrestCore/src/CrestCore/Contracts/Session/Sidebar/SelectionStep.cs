using CrestCore.Application;

namespace CrestCore.Contracts;

/// One thing a person does to a sidebar's selection, which takes the
/// selection on itself. `shown` is the tab the window shows.
[ContractUnion]
public abstract record SelectionStep {
    #region Abstract Methods

    /// `current`, which holds only listed rows, after this step.
    internal abstract SidebarSelection From(SidebarSelection current, SelectableRows rows, CarryRowId? shown);

    #endregion
}

/// Keeps the picks the sidebar still lists, and nothing else changes.
public sealed record KeepListedRows : SelectionStep {
    internal override SidebarSelection From(SidebarSelection current, SelectableRows rows, CarryRowId? shown) => current;
}

/// A click on `Row`: alone it takes the row in place of the picks, with
/// `Toggles` it adds the row or lets it go, and with `Extends` it takes every
/// row from the anchor to it, beside the picks when it `Toggles` too.
public sealed record PickRow(CarryRowId Row, bool Toggles, bool Extends) : SelectionStep {
    internal override SidebarSelection From(SidebarSelection current, SelectableRows rows, CarryRowId? shown) =>
        rows.Place(Row) is { } target ? rows.Picking(current, target, Toggles, Extends, shown) : current;
}

/// An arrow key, Home or End: to the row before or after `Row`, or the one in
/// focus when null, or to the first or last row with `ToEdge`, taking the
/// rows between with `Extends`.
public sealed record StepRow(CarryRowId? Row, bool Backwards, bool ToEdge, bool Extends) : SelectionStep {
    internal override SidebarSelection From(SidebarSelection current, SelectableRows rows, CarryRowId? shown) {
        if (rows.Count == 0) return current;
        int at = rows.Place(Row ?? current.Focus ?? current.Anchor) ?? 0;
        int last = rows.Count - 1;
        int target = ToEdge ? (Backwards ? 0 : last) : Math.Clamp(at + (Backwards ? -1 : 1), 0, last);
        return rows.Picking(current, target, toggles: false, Extends, Row ?? shown) with { IsEngaged = true };
    }
}

/// Takes every listed row, or only the tabs in the given sections.
public sealed record PickEveryRow(IReadOnlyList<TabPlacement>? Sections = null) : SelectionStep {
    internal override SidebarSelection From(SidebarSelection current, SelectableRows rows, CarryRowId? shown) => rows.All(Sections);
}

/// The items a move or copy left selected. They can arrive before their
/// new rows do, so no old outline should trim or regroup them.
public sealed record ReselectRows(IReadOnlyList<CarryRowId> Items) : SelectionStep {
    internal override SidebarSelection From(SidebarSelection current, SelectableRows rows, CarryRowId? shown) =>
        Items.Count == 0 ? SidebarSelection.None : new(Items, Items[0], Items[^1], IsEngaged: true, RangeBase: null);
}

/// Lets `Rows` go, as pinned tabs a drag leaves behind, moving the anchor and
/// the focus that stood on one to `Next`.
public sealed record LetRowsGo(IReadOnlyList<CarryRowId> Rows, CarryRowId? Next) : SelectionStep {
    internal override SidebarSelection From(SidebarSelection current, SelectableRows rows, CarryRowId? shown) {
        CarryRowId? Moved(CarryRowId? end) => end is not null && Rows.Contains(end) ? Next : end;
        return current with {
            Picked = [.. current.Picked.Except(Rows)],
            Anchor = Moved(current.Anchor),
            Focus = Moved(current.Focus),
            RangeBase = null,
        };
    }
}
