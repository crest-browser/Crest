using CrestCore.Application;

namespace CrestCore.Contracts;

/// A Sub-Space's tabs and outline as they appear with the group's shared pins.
public sealed record SharedPinSidebar(Guid Id, IReadOnlyList<TabState> Tabs, SidebarOutline Sidebar);

/// The sidebars that read the workspace's shared pins, as the Mac reads them
/// through its Space model's pin source.
public sealed record SharedPinSidebars(Guid WorkspaceId) : Query<IReadOnlyList<SharedPinSidebar>> {
    #region Actions - Answering

    internal override IReadOnlyList<SharedPinSidebar> Answer(CrestApp app) {
        var session = app.Device.Workspace(WorkspaceId).Current;
        return [.. session.Spaces.Where(space => space.PinOwnerId is not null).Select(session.Viewed)
            .Select(space => new SharedPinSidebar(space.Id, space.Tabs, space.Sidebar))];
    }

    #endregion
}
