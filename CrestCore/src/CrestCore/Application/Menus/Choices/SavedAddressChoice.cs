using CrestCore.Application;

namespace CrestCore.Contracts;

/// Activates a sidebar tab at its saved address, as a double click or a
/// click on its favicon requests. The row names the profile it was drawn for.
public sealed record SavedAddressChoice(Guid WorkspaceId, Guid SpaceId, Guid ProfileId, Guid TabId) : MenuChoice {
    #region Actions - Choosing

    internal override void Perform(CommandTurn turn) {
        if (turn.WindowId is { } windowId)
            ReturnToSavedAddress.For(turn.App, WorkspaceId, windowId, SpaceId, ProfileId, TabId)?.Perform(turn, activatesTab: true);
    }

    #endregion
}
