using CrestCore.Application;
using CrestCore.Domain;

namespace CrestCore.Contracts;

/// The open tabs `ClearCurrentTabs` would archive from a Space, as the session
/// stands now: every open tab, or all but the tab `KeptTabId` names and the
/// rest of its split. Refused with `UnknownSpace` for a Space that is not
/// there, and with `UnknownTab` when it no longer holds the tab to keep.
public sealed record ClearedTabs(Guid WorkspaceId, Guid SpaceId, Guid? KeptTabId = null) : Query<RemovedTabs> {
    #region Actions - Answering

    internal override RemovedTabs Answer(CrestApp app) {
        var space = app.Device.Workspace(WorkspaceId).Current.KnownSpace(SpaceId);
        return new(ClearCurrentTabs.Cleared(BrowserTabCollection.Restore(space).TabStates, KeptTabId));
    }

    #endregion
}
