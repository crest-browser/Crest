using CrestCore.Application;

namespace CrestCore.Contracts;

/// The menu of a Space's crest in the row of its group's crests on a Settings
/// page, as the Mac's `BrowserSpaceGroupCrestRow` lays it out: a Sub-Space
/// moves among the others, and every crest moves into or out of a group or is
/// deleted. `WindowId` is the window Settings shows in, when it shows in one.
public sealed record SpaceGroupCrestMenu(Guid WorkspaceId, Guid? WindowId, Guid SpaceId) : Query<MenuAnswer> {
    #region Actions - Answering

    internal override MenuAnswer Answer(CrestApp app) {
        if (MenuSpace.Kept(app, WorkspaceId, WindowId, SpaceId) is not { } scope) return new([]);
        var menu = new MenuBuilder()
            .Add(SpaceMenuAction.MoveLeft.Row(scope))
            .Add(SpaceMenuAction.MoveRight.Row(scope))
            .Separator();
        SpaceSettingsMenu.GroupRows(menu, scope);
        menu.Separator();
        SpaceSettingsMenu.DeletionRows(menu, scope);
        return menu.Build();
    }

    #endregion
}
