using CrestCore.Application;

namespace CrestCore.Contracts;

/// A step in the sidebar's picking mode. Only the Space this window still
/// shows, unlocked and with the same profile, can contribute rows.
public sealed record PickSidebarItems(Guid WorkspaceId, Guid WindowId, Guid SpaceId, Guid ProfileId,
    SidebarSelection Current, SidebarPick Pick) : Query<SidebarSelection> {
    #region Actions - Answering

    internal override SidebarSelection Answer(CrestApp app) {
        return MenuSpace.Shown(app, WorkspaceId, WindowId, SpaceId, ProfileId) is { } scope
            ? Pick.From(new SidebarPicks(scope.Space, Current)) : SidebarSelection.None;
    }

    #endregion
}
