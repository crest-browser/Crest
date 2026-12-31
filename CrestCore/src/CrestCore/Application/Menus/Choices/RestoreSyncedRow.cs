using CrestCore.Application;

namespace CrestCore.Contracts;

/// Restores every tab the incoming merge of an archived tab's row closed, and
/// shows that tab.
public sealed record RestoreSyncedRow(Guid WorkspaceId, Guid SpaceId, SyncedTabRestore Restore) : MenuChoice {
    #region Actions - Choosing

    internal override void Perform(CommandTurn turn) {
        if (turn.WindowId is not { } windowId || MenuSpace.Unlocked(turn.App, WorkspaceId, windowId, SpaceId) is null) return;
        turn.SelectTab(new RestoreSyncedTabs(WorkspaceId, windowId, SpaceId, Restore), SpaceId, Restore.TabId);
    }

    #endregion
}
