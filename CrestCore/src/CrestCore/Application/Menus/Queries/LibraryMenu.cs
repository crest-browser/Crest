using CrestCore.Application;

namespace CrestCore.Contracts;

/// The menu of the Library button of the Space `SpaceId`, as the Mac's
/// `BrowserSidebarLibraryButton` offers it: each of the Library's lists, which
/// opens it on its own. A locked Space answers no rows.
public sealed record LibraryMenu(Guid WorkspaceId, Guid WindowId, Guid SpaceId) : Query<MenuAnswer> {
    #region Actions - Answering

    internal override MenuAnswer Answer(CrestApp app) {
        if (MenuSpace.Unlocked(app, WorkspaceId, WindowId, SpaceId) is not { } scope) return new([]);
        return new MenuBuilder()
            .Add(UtilitySurface.Lists.Select(surface => surface.LibraryMenuRow(scope)))
            .Build();
    }

    #endregion
}
