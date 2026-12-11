using CrestCore.Application;

namespace CrestCore.Contracts;

/// Removing the address `Address` from the history of a Space, chosen from
/// its row in the History list, every visit to it.
public sealed record RemoveHistoryAddressChoice(Guid WorkspaceId, Guid SpaceId, string Address) : MenuChoice {
    #region Actions - Choosing

    internal override void Perform(MenuTurn turn) {
        if (MenuSpace.Unlocked(turn.App, WorkspaceId, turn.WindowId, SpaceId) is not null)
            turn.TryCommit(new RemoveHistoryAddress(WorkspaceId, SpaceId, Address), announces: true);
    }

    #endregion
}
