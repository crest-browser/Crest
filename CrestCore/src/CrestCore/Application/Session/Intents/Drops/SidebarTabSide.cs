using CrestCore.Application;

namespace CrestCore.Contracts;

/// A side of the open tab `TabId`, a row of its own or one of a split's: the
/// lift makes a split with it, or joins its split, as member `Index`, or after
/// the others when `Index` is null.
public sealed record SidebarTabSide(Guid TabId, int? Index) : SidebarLandingPlace {
    #region Actions - Dropping

    internal override SidebarDrop Drop(PlaceSidebarLift placement, NativeSessionAuthority workspace, SessionTurn turn) =>
        new DropIntoSplit(placement.WorkspaceId, placement.WindowId, placement.SpaceId, placement.Selection, TabId, Index);

    #endregion
}
