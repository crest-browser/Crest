using CrestCore.Application;

namespace CrestCore.Contracts;

/// Whether a tab stays on this device instead of syncing to the person's
/// other devices. Keeping a synced tab here deletes it from the others.
public sealed record KeepTabOnDevice(Guid WorkspaceId, Guid SpaceId, Guid TabId, bool Stays) : SessionIntent(WorkspaceId) {
    #region Actions - Session

    internal override SessionEdit? Edit(NativeSessionAuthority workspace, SessionTurn turn) =>
        workspace.Organizing(turn.Basis, SpaceId, SyncStaging.Edit, edited => edited.Tab(TabId).KeepOnDevice(Stays));

    #endregion
}
