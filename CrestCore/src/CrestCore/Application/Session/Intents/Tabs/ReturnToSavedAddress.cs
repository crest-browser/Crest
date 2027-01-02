using CrestCore.Application;

namespace CrestCore.Contracts;

/// One return to a saved or pinned tab's address, prepared for the window
/// asking in this turn. Its page can be on another window that shares it,
/// but a scene that keeps its own pages never navigates another scene's.
internal sealed record ReturnToSavedAddress(Guid WorkspaceId, Guid WindowId, Guid SpaceId, Guid ProfileId, Guid TabId, LoadAddress? Load)
    : SessionIntent(WorkspaceId) {
    #region Actions - Preparing

    /// A tab away from home, or one whose page is leaving home. A page
    /// already on its way back needs only the session edit.
    internal static ReturnToSavedAddress? For(CrestApp app, Guid workspaceId, Guid windowId, Guid spaceId, Guid profileId, Guid tabId) {
        if (MenuSpace.Presented(app, workspaceId, windowId, spaceId) is not { } scope
            || scope.Space.ProfileId != profileId
            || scope.Space.Tabs.FirstOrDefault(tab => tab.Id == tabId) is not { SavedAddress: { } saved } tab
            || app.Pages.AwaitsPromotedPage(workspaceId, windowId, tabId)) return null;

        var page = app.Pages.ResidentPage(workspaceId, windowId, tabId);
        // A shared pin keeps its page in the Space that opened it. That
        // Space must still show this same pin under the same profile.
        if (page is not null && (!page.Phase.HoldsEnginePage || page.ProfileId != profileId
            || app.Pages.Shown(page) is not { } owner || owner.ProfileId != profileId
            || owner.Id != spaceId && (!tab.IsPinned || !owner.Tabs.Contains(tab)))) return null;
        var pending = page?.Live.PendingUrl;
        if (!tab.IsAwayFromSavedAddress && (pending is null || new WebAddress(pending).IsSamePage(new WebAddress(saved))))
            return null;
        // A fragment alone does not put the tab away from home. Once a
        // return is requested, though, it must land at the saved fragment.
        return new(workspaceId, windowId, spaceId, profileId, tabId,
            page is not null && pending != saved ? new LoadAddress(page.Id, saved) : null);
    }

    #endregion

    #region Actions - Returning

    /// Commit before forgetting anything. A live page keeps its back list.
    /// An unloaded tab starts at the saved address when its page next opens.
    internal void Perform(CommandTurn turn, bool activatesTab = false) {
        if (!turn.TryCommit(this, announces: false)) return;
        turn.App.Pages.ForgetRestoration(WorkspaceId, TabId);
        var tabs = turn.App.Device.Platform.Tabs;
        if (activatesTab || tabs.ShowsReturnedTab) turn.Commit(new ShowTab(WindowId, SpaceId, TabId));
        if (Load is not null) turn.Commit(Load);
        if (!tabs.ManagesTabPageResidency) turn.Request(new ReturnHostTabToSavedAddress(SpaceId, ProfileId, TabId));
    }

    #endregion

    #region Actions - Session

    internal override SessionEdit? Edit(NativeSessionAuthority workspace, SessionTurn turn) {
        SessionSavedImage? saved = null;
        var edit = workspace.Organizing(turn.Basis, SpaceId, SyncStaging.Edit, edited => {
            var tab = edited.Tab(TabId);
            var restoresImage = tab.State.ReturnRestoresImage;
            tab.ReturnToSavedAddress();
            if (restoresImage) saved = new(TabId, TabSavedImageChange.Restore, tab.State.SavedFaviconUrl);
        });
        return saved is null ? edit : edit with { Events = SessionTabEvents.None with { SavedImages = [saved] } };
    }

    #endregion
}
