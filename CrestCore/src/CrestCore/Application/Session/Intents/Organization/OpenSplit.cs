using CrestCore.Application;

namespace CrestCore.Contracts;

/// Opens a split out in the sidebar, its tabs listed under its header, or
/// closes it back into one row that holds its tabs side by side.
public sealed record OpenSplit(Guid WorkspaceId, Guid SpaceId, Guid GroupId, bool IsOpened) : SessionIntent(WorkspaceId) {
    #region Actions - Session

    internal override SessionEdit? Edit(NativeSessionAuthority workspace, SessionTurn turn) =>
        workspace.Identifying(turn.Basis, SpaceId, GroupId, turn.Now, group => group with { IsOpened = IsOpened },
            (group, changedAt) => group with { OpenModifiedAt = changedAt });

    #endregion
}
