using CrestCore.Application;

namespace CrestCore.Contracts;

/// The menu of the empty area of a Space's sidebar in the window `WindowId`,
/// as the Mac's `BrowserSidebarBackgroundAction` lists it: what the Space
/// offers, then the layout editor, which changes every window, where the
/// device has one. A locked Space answers no rows.
public sealed record SidebarBackgroundMenu(Guid WorkspaceId, Guid WindowId, Guid SpaceId) : Query<MenuAnswer> {
    #region Actions - Answering

    internal override MenuAnswer Answer(CrestApp app) {
        if (MenuSpace.Unlocked(app, WorkspaceId, WindowId, SpaceId) is not { } scope) return new([]);
        var subject = new CommandMenuSubject(app, new CommandContext(WindowId, PageId: null, InterfaceLayoutDirection.LeftToRight));
        return new MenuBuilder()
            .Add(SpaceMenuAction.EditSpace.Row(scope))
            .Add(subject.Row(ShortcutCommand.CollapseAllFolders))
            .Add(SpaceMenuAction.NewSpace.Row(scope))
            .Add(SpaceMenuAction.NewSubSpaceHere.Row(scope))
            .Separator()
            .Add(subject.Row(ShortcutCommand.CustomizeLayout))
            .Build();
    }

    #endregion
}
