using CrestCore.Application;

namespace CrestCore.Contracts;

/// A Space chosen from a Peek's Open In to keep the Peek's page as a tab of.
/// A Space that joins or leaves a group while the menu is open can keep its
/// identity but no longer browses with the profile the person chose.
public sealed record PeekDestinationChoice(Guid WorkspaceId, Guid SpaceId, Guid ProfileId) : MenuChoice {
    #region Actions - Menus

    /// A row for each Space of the workspace a Peek's page may be kept in:
    /// every unlocked one that stays, named and drawn as the Space.
    internal static IEnumerable<MenuRow> Rows(CrestApp app, Guid workspaceId) {
        if (app.Device.Attached(workspaceId) is not { } workspace) yield break;
        foreach (var space in Window.Showable(workspace.Current).Where(space => !workspace.IsLocked(space)))
            yield return space.MenuRow(new PeekDestinationChoice(workspaceId, space.Id, space.ProfileId));
    }

    #endregion

    #region Actions - Choosing

    /// Asks the window to keep its Peek's page in the Space, which only the
    /// window can, since the Peek and its page are its own.
    internal override void Perform(CommandTurn turn) {
        if (MenuSpace.Unlocked(turn.App, WorkspaceId, turn.WindowId, SpaceId)?.Space.ProfileId == ProfileId)
            turn.Request(new PromotePeekToSpace(SpaceId));
    }

    #endregion
}
