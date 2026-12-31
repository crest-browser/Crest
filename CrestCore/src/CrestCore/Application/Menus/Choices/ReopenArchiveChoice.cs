using CrestCore.Application;

namespace CrestCore.Contracts;

/// A recently closed tab offered outside the Library, on the new tab button.
public sealed record ReopenArchiveChoice(Guid WorkspaceId, Guid SpaceId, Guid ProfileId, Guid TabId) : MenuChoice {
    #region Actions - Choosing

    internal override void Perform(CommandTurn turn) {
        if (turn.WindowId is { } windowId && MenuSpace.Shown(turn.App, WorkspaceId, windowId, SpaceId, ProfileId) is not null)
            turn.SelectTab(new RestoreArchivedTab(WorkspaceId, windowId, SpaceId, TabId), SpaceId, TabId);
    }

    #endregion
}
