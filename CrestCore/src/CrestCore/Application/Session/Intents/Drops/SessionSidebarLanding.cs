using CrestCore.Contracts;
using CrestCore.Domain;

namespace CrestCore.Application;

/// What the window should settle over after a sidebar move. Resolve the rows
/// only when the edit is published, never for the checks made as it aims.
internal sealed record SessionSidebarLanding(PlaceSidebarLift Placement, IReadOnlyList<ResolvedSelection.Root> Roots,
    SessionState Next) {
    #region Actions - Publishing

    internal SidebarLiftPlaced Placed(Guid workspaceId, SessionTabEvents events) {
        var destination = Placement.Destination;
        var space = Next.Viewed(Next.KnownSpace(destination.OtherSpaceId ?? Placement.SpaceId));
        var copied = events.Copies.ToDictionary(copy => copy.Source, copy => copy.Copy);
        var lead = Placement.Source?.Item.Row.Id;
        var rows = new HashSet<CarryRowId>();
        var picks = new List<CarryRowId>();
        var tabs = space.Tabs.ToDictionary(tab => tab.Id);
        foreach (var root in Roots) {
            var id = root.IsFolder ? events.MovedFolders?.GetValueOrDefault(root.Id, root.Id) ?? root.Id
                : copied.GetValueOrDefault(root.Id, root.Id);
            var pick = new CarryRowId(root.Kind, id);
            if (space.Id == Placement.SpaceId) picks.Add(pick);
            var row = !root.IsFolder && tabs.TryGetValue(id, out var tab) && tab.SplitGroupId is { } split
                && tab.Placement.HoldsSplits ? new CarryRowId(SidebarRowKind.Split, split) : pick;
            if (lead == root.Id) lead = row.Id;
            rows.Add(row);
        }
        if (destination.NewFolder(space) is { } folder) {
            rows = [new(SidebarRowKind.Folder, folder)];
            lead = folder;
        }
        return new(workspaceId, Placement.WindowId, space.Id, space.ProfileId, [.. rows], picks, lead);
    }

    #endregion
}
