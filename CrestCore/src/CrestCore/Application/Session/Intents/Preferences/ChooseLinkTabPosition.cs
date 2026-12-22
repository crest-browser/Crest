using CrestCore.Application;

namespace CrestCore.Contracts;

/// Chooses where among the open tabs a tab the person opens from a link goes,
/// which from then on no longer follows where new tabs open.
public sealed record ChooseLinkTabPosition(Guid WorkspaceId, NewTabPosition Position) : SessionIntent(WorkspaceId) {
    #region Actions - Session

    internal override SessionEdit? Edit(NativeSessionAuthority workspace, SessionTurn turn) {
        workspace.RequirePreferenceOwner();
        return workspace.Preferred(turn.Basis, workspace.Preferences(turn.Basis) with { LinkTabPosition = Position });
    }

    #endregion
}
