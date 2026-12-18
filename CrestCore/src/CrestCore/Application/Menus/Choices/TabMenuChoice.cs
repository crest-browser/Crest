using CrestCore.Application;

namespace CrestCore.Contracts;

/// A tab menu's row `Action` chosen for the tab `TabId` of a Space, and the
/// share `Share` the row was drawn for when it offers one.
public sealed record TabMenuChoice(Guid WorkspaceId, Guid SpaceId, Guid TabId, TabMenuAction Action,
    bool IsNativeResident = false, TabSharingSwitchPin? Share = null) : MenuChoice {
    #region Actions - Choosing

    internal override void Perform(MenuTurn turn) {
        if (TabMenuSubject.Of(turn.App, WorkspaceId, turn.WindowId, SpaceId, TabId, turn.Context.LayoutDirection,
                IsNativeResident) is { } subject)
            Action.Run(subject, turn, Share);
    }

    #endregion
}
