using CrestCore.Application;

namespace CrestCore.Contracts;

/// The menu of a Space's crest in the sidebar's Space switcher, as the Mac's
/// `CrestSpaceIconPicker` lays it out: moving the Space left or right in the
/// workspace's order. Empty when there are fewer than two staying Spaces.
public sealed record SpacePickerCrestMenu(Guid WorkspaceId, Guid? WindowId, Guid SpaceId) : Query<MenuAnswer> {
    #region Actions - Answering

    internal override MenuAnswer Answer(CrestApp app) {
        if (MenuSpace.Kept(app, WorkspaceId, WindowId, SpaceId) is not { } scope || scope.Session.StayingSpaces.Count < 2)
            return new([]);
        return new MenuBuilder()
            .Add(SpaceMenuAction.MovePickerLeft.Row(scope))
            .Add(SpaceMenuAction.MovePickerRight.Row(scope))
            .Build();
    }

    #endregion
}
