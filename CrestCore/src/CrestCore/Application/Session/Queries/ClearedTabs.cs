using CrestCore.Application;
using CrestCore.Domain;

namespace CrestCore.Contracts;

/// The open tabs `ClearCurrentTabs` would archive from a Space for the window
/// that asks, as the session stands now. `KeptTabId` keeps a specific tab,
/// and `KeepsShownTab` keeps the shown tab and its split when no tab is named.
public sealed record ClearedTabs(Guid WorkspaceId, Guid WindowId, Guid SpaceId,
    bool KeepsShownTab = false, Guid? KeptTabId = null) : Query<RemovedTabs> {
    #region Actions - Answering

    internal override RemovedTabs Answer(CrestApp app) {
        var authority = app.Device.Workspace(WorkspaceId);
        var session = authority.Current;
        var space = session.Viewed(session.KnownSpace(SpaceId));
        var shown = authority.IssuingWindow(WindowId)?.Tab(space.Id);
        return new(ClearCurrentTabs.Cleared(BrowserTabCollection.Restore(space).TabStates, shown, KeepsShownTab, KeptTabId));
    }

    #endregion
}
