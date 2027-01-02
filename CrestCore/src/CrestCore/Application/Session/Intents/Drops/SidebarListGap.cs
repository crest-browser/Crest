using CrestCore.Application;

namespace CrestCore.Contracts;

/// A list gap before the published row `BeforeRowId` in `FolderId` (or the top
/// level of `Section` when `FolderId` is null), or at the list's end when
/// `BeforeRowId` is absent, in the Space `SpaceId`, or the lift's own when it
/// is null. A gap in another Space the window presents beside the lift's, as
/// the Space manager does, moves the lift there and leaves the window where
/// it is. Refused with `SelectionChanged` for a Space the window does not
/// present, and `InvalidFolderPlacement` when the list or row is gone.
public sealed record SidebarListGap(TabPlacement Section, Guid? FolderId, Guid? BeforeRowId, Guid? SpaceId = null)
    : SidebarLandingPlace {
    #region Variables

    internal override Guid? OtherSpaceId => SpaceId;

    #endregion

    #region Actions - Dropping

    internal override SidebarDrop Drop(PlaceSidebarLift placement, NativeSessionAuthority workspace, SessionTurn turn) {
        var destinationId = SpaceId ?? placement.SpaceId;
        var window = workspace.IssuingWindow(placement.WindowId);
        if (window is null || !window.Presents(turn.Basis, placement.SpaceId) || !window.Presents(turn.Basis, destinationId))
            throw new Rejected(new SelectionChanged());
        var space = workspace.Editable(turn.Basis, destinationId);
        var list = space.Sidebar.Lists.FirstOrDefault(candidate => candidate.Section == Section
            && candidate.FolderId == FolderId) ?? throw new Rejected(new InvalidFolderPlacement());
        Guid? beforeTab = null, beforeFolder = null;
        if (BeforeRowId is { } id) {
            var row = list.Rows.FirstOrDefault(candidate => candidate.Id == id)
                ?? throw new Rejected(new InvalidFolderPlacement());
            var lifted = placement.Selection.MemberTabIds.ToHashSet();
            beforeTab = row.Kind.OpensList
                ? null
                : row.Members.Cast<Guid?>().FirstOrDefault(member => !lifted.Contains(member!.Value)) ?? row.Members[0];
            beforeFolder = row.Kind.OpensList ? row.Id : null;
        }
        return destinationId == placement.SpaceId
            ? new DropIntoList(placement.WorkspaceId, placement.WindowId, placement.SpaceId, placement.Selection, Section,
                FolderId, beforeTab, beforeFolder)
            : new DropIntoSpaceList(placement.WorkspaceId, placement.WindowId, placement.SpaceId, placement.Selection,
                destinationId, Section, FolderId, beforeTab, beforeFolder);
    }

    #endregion
}
