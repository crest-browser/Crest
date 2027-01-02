using CrestCore.Application;

namespace CrestCore.Contracts;

/// Another Space's tile `SpaceId` to receive the lift.
public sealed record SidebarSpaceTile(Guid SpaceId) : SidebarLandingPlace {
    #region Variables

    internal override Guid? OtherSpaceId => SpaceId;

    #endregion

    #region Actions - Dropping

    internal override SidebarDrop Drop(PlaceSidebarLift placement, NativeSessionAuthority workspace, SessionTurn turn) =>
        new DropOnSpace(placement.WorkspaceId, placement.WindowId, placement.SpaceId, placement.Selection, SpaceId);

    #endregion
}
