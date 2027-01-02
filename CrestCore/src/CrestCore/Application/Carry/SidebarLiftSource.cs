namespace CrestCore.Contracts;

/// The row a lift takes, with the Space profile and list it came from.
/// A single tab of a split remembers which split held it.
public sealed record SidebarLiftSource(Guid ProfileId, CarriedItem Item, CarryTabsSection Section, Guid? ParentSplitId) {
    #region Actions - Lifting

    /// A selected row inside another one lifts that root, even when the
    /// person pressed a tab inside a selected folder or split.
    internal SidebarLiftSource? Root(SpaceState space, IReadOnlySet<CarryRowId> rows) {
        if (rows.Contains(Item.Row)) return this;
        if (ParentSplitId is { } split && rows.Contains(new(SidebarRowKind.Split, split))) {
            var members = space.Sidebar.Lists.SelectMany(list => list.Rows).First(row => row.Id == split).Members;
            return this with { Item = new CarriedSplit(split, members), ParentSplitId = null };
        }
        if (Section.FolderId is not { } parent) return null;
        var around = space.FolderTree.Holding([parent]);
        var root = rows.FirstOrDefault(row => row.Kind.OpensList && around.Contains(row.Id));
        return root is null ? null : new CarriedFolder(root.Id).SourceIn(space);
    }

    #endregion
}
