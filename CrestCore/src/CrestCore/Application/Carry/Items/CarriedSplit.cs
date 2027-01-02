namespace CrestCore.Contracts;

/// A split shown as one row, lifted with its tabs `MemberTabIds`. It lands in
/// a list of tabs that holds splits, folds around any tab of another, and
/// joins its own Space's cards.
public sealed record CarriedSplit(Guid GroupId, IReadOnlyList<Guid> MemberTabIds) : CarriedItem {
    #region Variables

    internal override CarryRowId Row => new(SidebarRowKind.Split, GroupId);

    internal override IReadOnlyList<CarryRowId> Picks => [.. MemberTabIds.Select(id => new CarryRowId(SidebarRowKind.Tab, id))];

    internal override bool MorphsIntoTarget => false;

    #endregion

    #region Actions - Lifting

    internal override SidebarLiftSource? SourceIn(SpaceState space) {
        foreach (var list in space.Sidebar.Lists)
            if (list.Rows.Any(row => row.Id == GroupId && row.Kind.GroupsTabs && row.Members.SequenceEqual(MemberTabIds)))
                return new(space.ProfileId, this, new(list.Section, list.FolderId), null);
        return null;
    }

    #endregion

    #region Actions - Landing

    internal override bool AcceptedAloneBy(CarrySection section) => section.Tabs?.HoldsSplits ?? false;

    internal override bool FoldsAroundAlone(Guid tabId) => !MemberTabIds.Contains(tabId);

    internal override bool JoinsCardsAlone(bool sameSpace) => sameSpace;

    #endregion
}
