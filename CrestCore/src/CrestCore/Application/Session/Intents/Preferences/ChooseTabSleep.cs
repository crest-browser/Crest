using CrestCore.Application;

namespace CrestCore.Contracts;

/// Chooses how long a tab stays off screen before Crest puts it to sleep.
public sealed record ChooseTabSleep(Guid WorkspaceId, TabSleepPolicy Policy) : SessionIntent(WorkspaceId) {
    #region Actions - Session

    internal override SessionEdit? Edit(NativeSessionAuthority workspace, SessionTurn turn) {
        workspace.RequirePreferenceOwner();
        return workspace.Preferred(turn.Basis, workspace.Preferences(turn.Basis) with { TabSleep = Policy });
    }

    #endregion
}
