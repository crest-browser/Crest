namespace CrestCore.Contracts;

/// What one click takes in a sidebar: a tab, a folder, or every tab of a split.
public sealed record SelectableRow(IReadOnlyList<CarryRowId> Items, TabPlacement Section);

/// The rows a person picked in a window's sidebar, which the window keeps and
/// the core steps on. A range grows from `Anchor`, over the picks
/// `RangeBase` held when it began, and the arrow keys move on from `Focus`. A
/// plain click only marks its row for a later range, so the picks show and
/// take actions once the selection `IsEngaged`.
public sealed record SidebarSelection(IReadOnlyList<CarryRowId> Picked, CarryRowId? Anchor, CarryRowId? Focus, bool IsEngaged,
    IReadOnlyList<CarryRowId>? RangeBase) {
    #region Static Variables

    internal static readonly SidebarSelection None = new([], null, null, false, null);

    #endregion

    #region Actions - Lifting

    /// A drag lets go of mixed pins even if the lift is later cancelled.
    /// Move only the endpoints the pins held and end any range in progress.
    internal SidebarSelection Releasing(IReadOnlyList<Guid> pins, SelectedTabs remaining) {
        var released = pins.ToHashSet();
        var next = remaining.Members.FirstOrDefault() is { } tab ? new CarryRowId(SidebarRowKind.Tab, tab.Id) : null;
        bool Leaves(CarryRowId? row) => row?.Kind == SidebarRowKind.Tab && released.Contains(row.Id);
        return this with {
            Picked = [.. Picked.Where(row => !Leaves(row))],
            Anchor = Leaves(Anchor) ? next : Anchor,
            Focus = Leaves(Focus) ? next : Focus,
            RangeBase = null
        };
    }

    /// A move can arrive before the new outline. Use the roots the edit
    /// actually placed, never the positions from the old projection.
    internal static SidebarSelection Landed(IReadOnlyList<CarryRowId> items) =>
        items.Count == 0 ? None : new(items, items[0], items[^1], IsEngaged: true, RangeBase: null);

    #endregion
}
