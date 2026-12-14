using CrestCore.Application;
using CrestCore.Domain;

namespace CrestCore.Contracts;

/// Drops the lift into one list of the Space `DestinationSpaceId`, which the
/// window presents beside the Space it was lifted in, as the Space manager
/// does: the inside of `FolderId`, or the top level of `Section`, before the
/// tab `BeforeTabId` or the folder `BeforeFolderId`, or at its end. The lift
/// moves there as `FileTabsInSpace` moves it, and the window stays where it
/// is. Refused with `PinsOneTabAtATime` for a lift of more than one tab that
/// is not only pinned tabs dropped among the pinned tabs.
public sealed record DropIntoSpaceList(Guid WorkspaceId, Guid WindowId, Guid SpaceId, TabSelection Selection,
    Guid DestinationSpaceId, TabPlacement Section, Guid? FolderId, Guid? BeforeTabId, Guid? BeforeFolderId)
    : SidebarDrop(WorkspaceId, WindowId, SpaceId, Selection) {
    #region Variables

    internal override Guid? CarriedToSpaceId => DestinationSpaceId;

    #endregion

    #region Actions - Session

    internal override SessionIntent Committed(NativeSessionAuthority.Lift lift, IIdSource ids) {
        if (lift.Alone is null && !Section.HoldsFolders && !lift.PinsOnly) throw new Rejected(new PinsOneTabAtATime());
        return new FileTabsInSpace(WorkspaceId, WindowId, SpaceId, Selection, DestinationSpaceId, Section, FolderId,
            BeforeTabId, BeforeFolderId) { CarriedByLift = true };
    }

    #endregion
}
