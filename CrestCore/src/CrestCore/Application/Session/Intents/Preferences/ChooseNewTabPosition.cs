using CrestCore.Application;

namespace CrestCore.Contracts;

/// Chooses where among the open tabs a new tab the person opens goes, and a
/// tab opened from a link too until the person chooses where links open.
public sealed record ChooseNewTabPosition(Guid WorkspaceId, NewTabPosition Position) : SessionIntent(WorkspaceId) {
    #region Actions - Session

    internal override SessionEdit? Edit(NativeSessionAuthority workspace, SessionTurn turn) {
        workspace.RequirePreferenceOwner();
        return workspace.Preferred(turn.Basis, workspace.Preferences(turn.Basis) with { NewTabPosition = Position });
    }

    #endregion
}
