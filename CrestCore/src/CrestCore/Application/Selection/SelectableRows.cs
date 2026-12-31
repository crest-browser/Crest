using CrestCore.Contracts;

namespace CrestCore.Application;

/// The rows a sidebar lists, in the order it shows them, and how a selection
/// steps over them. A split is taken and let go whole.
internal sealed class SelectableRows(IReadOnlyList<SelectableRow> rows) {
    #region Variables

    private readonly Dictionary<CarryRowId, int> places = Positions(rows);

    internal int Count => rows.Count;

    #endregion

    #region Actions - Reading

    private static Dictionary<CarryRowId, int> Positions(IReadOnlyList<SelectableRow> rows) {
        var result = new Dictionary<CarryRowId, int>(rows.Count);
        for (int i = 0; i < rows.Count; i++) {
            var items = rows[i].Items;
            for (int j = 0; j < items.Count; j++) result.TryAdd(items[j], i);
        }
        return result;
    }

    /// Where the row that holds `item` stands, or null while it isn't listed.
    internal int? Place(CarryRowId? item) => item is not null && places.TryGetValue(item, out int at) ? at : null;

    /// The rows between two positions, including both ends.
    internal IEnumerable<CarryRowId> Between(int first, int last) =>
        rows.Take(Math.Max(first, last) + 1).Skip(Math.Min(first, last)).SelectMany(taken => taken.Items);

    /// `selection` with only what is still listed, and never part of a row
    /// that changed under it.
    internal SidebarSelection Keeping(SidebarSelection selection) => selection with {
        Picked = Whole(selection.Picked),
        Anchor = Place(selection.Anchor) is null ? null : selection.Anchor,
        Focus = Place(selection.Focus) is null ? null : selection.Focus,
        RangeBase = selection.RangeBase is { } kept ? Whole(kept) : null,
    };

    private IReadOnlyList<CarryRowId> Whole(IReadOnlyList<CarryRowId> items) {
        if (items.Count == 0) return [];
        var held = items.ToHashSet();
        var whole = new List<CarryRowId>(items.Count);
        foreach (var row in rows) {
            var members = row.Items;
            if (members.Count == 1) {
                if (held.Contains(members[0])) whole.Add(members[0]);
            } else if (members.All(held.Contains)) {
                whole.AddRange(members);
            }
        }
        return whole;
    }

    #endregion

    #region Actions - Picking

    /// A section command picks its tabs, never their folders. A split is
    /// one stop for the anchor and the focus, including at the far end.
    internal SidebarSelection All(IReadOnlyList<TabPlacement>? sections) {
        IReadOnlyList<SelectableRow> taken = sections is null ? rows
            : [.. rows.Where(row => !row.Items[0].Kind.OpensList && sections.Contains(row.Section))];
        return new([.. taken.SelectMany(row => row.Items)], taken.FirstOrDefault()?.Items[0],
            taken.LastOrDefault()?.Items[0], IsEngaged: true, RangeBase: null);
    }

    /// `current` after a click on the row at `target`. A range with no anchor,
    /// as right after a tab was opened, grows from the `shown` tab.
    internal SidebarSelection Picking(SidebarSelection current, int target, bool toggles, bool extends, CarryRowId? shown) {
        if ((toggles || extends) && MarksAwayFrom(shown, current)) current = SidebarSelection.None;
        var row = rows[target].Items;
        if (extends) {
            // A new anchor starts a new range, never one over a base an earlier anchor left.
            if (current.Anchor is null && Place(shown) is { } from)
                current = current with { Anchor = rows[from].Items[0], RangeBase = null };
            if (Place(current.Anchor) is { } anchor) {
                var kept = current.RangeBase ?? (toggles ? current.Picked : []);
                return new([.. kept.Union(Between(anchor, target))], current.Anchor, row[0], IsEngaged: true, kept);
            }
        }
        IEnumerable<CarryRowId> picked = !toggles ? row : row.All(current.Picked.Contains) ? current.Picked.Except(row) : current.Picked.Union(row);
        return new([.. picked], row[0], row[0], IsEngaged: toggles || extends, RangeBase: null);
    }

    /// Whether `current` is only the mark a plain click left on a tab that no
    /// longer shows, as after a move by keys or a menu: the mark was seen only
    /// while its tab showed, so nothing grows from it.
    private bool MarksAwayFrom(CarryRowId? shown, SidebarSelection current) =>
        !current.IsEngaged && shown is not null && current.Anchor is { Kind.OpensList: false } anchor && Place(anchor) != Place(shown);

    #endregion
}
