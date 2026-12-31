using CrestCore.Contracts;
using CrestCore.Domain;

namespace CrestCore.Application;

/// Picking by tapping takes whole splits and folders. Picking a group's
/// last tab takes the group too, and letting one go lets its parents go.
internal sealed class SidebarPicks(SpaceState space, SidebarSelection current) {
    #region Variables

    private readonly FolderTree tree = space.FolderTree;
    private readonly HashSet<CarryRowId> picked = [.. current.Picked];

    #endregion

    #region Actions - Picking

    internal SidebarSelection Pressing(CarryRowId row, bool toggles) {
        var whole = Whole([row]);
        if (whole.Count == 0) return current;
        return Change(whole, toggles && whole.IsSubsetOf(picked)) with { Anchor = row };
    }

    internal SidebarSelection Range(SelectableRows rows, CarryRowId to, CarryRowId? sweepStart) {
        if (rows.Place(to) is not { } end) return SidebarSelection.None;
        int start = rows.Place(sweepStart ?? current.Anchor) ?? end;
        var first = sweepStart is null ? null : Whole([sweepStart]);
        if (first is { Count: 0 }) return SidebarSelection.None;
        return Change(Whole(rows.Between(start, end)), removes: first?.IsSubsetOf(picked) == true);
    }

    /// Touch selection takes the entire split or folder as it stands after the move.
    internal static SidebarSelection Landed(SpaceState space, IReadOnlyList<CarryRowId> items, bool picking) {
        var landed = SidebarSelection.Landed(items);
        if (!picking || !landed.IsEngaged) return landed;
        var picks = new SidebarPicks(space, landed with { Picked = [] });
        return picks.Change(picks.Whole(items), removes: false);
    }

    internal SidebarSelection IncludingContents() {
        picked.UnionWith(Whole(picked));
        return Selection();
    }

    internal SidebarSelection ToggleOpenTabs() {
        var open = OpenTabs(space).Select(tab => Tab(tab.Id)).ToHashSet();
        if (open.Count == 0 || !open.IsSubsetOf(picked)) return Change(open, removes: false);
        picked.Clear();
        return Selection();
    }

    internal static bool AllOpenTabsPicked(SpaceState space, IReadOnlyList<Guid> tabIds) {
        var open = OpenTabs(space).Select(tab => tab.Id).ToHashSet();
        return open.Count > 0 && open.IsSubsetOf(tabIds);
    }

    #endregion

    #region Actions - Membership

    private static IEnumerable<TabState> OpenTabs(SpaceState space) =>
        space.Tabs.Where(tab => tab.Placement == TabPlacement.Current && !tab.IsStartPage);

    private static CarryRowId Tab(Guid id) => new(SidebarRowKind.Tab, id);

    private static CarryRowId Folder(Guid id) => new(SidebarRowKind.Folder, id);

    /// A folder takes every nested folder, even an empty one. A split takes
    /// every member in the displayed row.
    private HashSet<CarryRowId> Whole(IEnumerable<CarryRowId> items) {
        HashSet<Guid> tabs = [], requested = [], folders = [];
        foreach (var item in items) (item.Kind.OpensList ? requested : tabs).Add(item.Id);
        foreach (var folder in space.Folders)
            if (requested.Contains(folder.Id) && !folders.Contains(folder.Id)) folders.UnionWith(tree.Subtree(folder.Id));
        var whole = folders.Select(Folder).ToHashSet();
        foreach (var list in space.Sidebar.Lists) {
            bool inside = list.FolderId is { } parent && folders.Contains(parent);
            foreach (var row in list.Rows)
                if (!row.Kind.OpensList && (inside || tabs.Overlaps(row.Members)))
                    whole.UnionWith(row.Members.Select(Tab));
        }
        return whole;
    }

    private SidebarSelection Change(HashSet<CarryRowId> items, bool removes) {
        if (removes) {
            var parents = space.Tabs.Where(tab => tab.FolderId is not null && items.Contains(Tab(tab.Id))).Select(tab => tab.FolderId)
                .Concat(space.Folders.Where(folder => items.Contains(Folder(folder.Id))).Select(folder => folder.ParentId));
            picked.ExceptWith(items);
            picked.ExceptWith(tree.Holding(parents).Select(Folder));
        } else {
            picked.UnionWith(items);
            var open = OpenTabs(space).Where(tab => tab.FolderId is not null);
            var full = tree.Holding(open);
            full.ExceptWith(tree.Holding(open.Where(tab => !picked.Contains(Tab(tab.Id)))));
            picked.UnionWith(full.Select(Folder));
        }
        return Selection();
    }

    private SidebarSelection Selection() => current with { Picked = [.. picked], RangeBase = null };

    #endregion
}
