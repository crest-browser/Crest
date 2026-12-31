using CrestCore.Application;

namespace CrestCore.Contracts;

/// A gesture on the circles of a sidebar that picks whole folders and
/// splits. Unlike a pointer selection, each press adds or removes a row.
[ContractUnion]
public abstract record SidebarPick {
    #region Abstract Methods

    internal abstract SidebarSelection From(SidebarPicks picks);

    #endregion
}

/// The menu's Select always adds the row. A tap lets it go if already picked.
public sealed record PickSidebarRow(CarryRowId Row, bool Toggles) : SidebarPick {
    internal override SidebarSelection From(SidebarPicks picks) => picks.Pressing(Row, Toggles);
}

/// Extend from the last press, or sweep from the row where a drag began.
/// The window supplies the order and picks it captured at the start.
public sealed record PickSidebarRange(IReadOnlyList<SelectableRow> Rows, CarryRowId To, CarryRowId? SweepStart) : SidebarPick {
    internal override SidebarSelection From(SidebarPicks picks) => picks.Range(new SelectableRows(Rows), To, SweepStart);
}

/// The rows a drag landed, including what each folder and split holds now.
public sealed record PickLandedRows(IReadOnlyList<CarryRowId> Items) : SidebarPick {
    internal override SidebarSelection From(SidebarPicks picks) => picks.Landed(Items);
}

/// A picked folder takes a row that came into it after the last press.
public sealed record IncludePickedContents : SidebarPick {
    internal override SidebarSelection From(SidebarPicks picks) => picks.IncludingContents();
}

/// Add all open tabs, or let every pick go once all open tabs are picked.
public sealed record ToggleOpenTabPicks : SidebarPick {
    internal override SidebarSelection From(SidebarPicks picks) => picks.ToggleOpenTabs();
}
