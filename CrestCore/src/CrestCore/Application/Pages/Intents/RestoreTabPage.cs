using CrestCore.Application;

namespace CrestCore.Contracts;

/// Creates a page for an unloaded tab. Another restore or a transient page
/// the tab is taking already satisfies the request.
public sealed record RestoreTabPage(Guid PageId, Guid WorkspaceId, Guid SpaceId, Guid TabId, Guid WindowId) : PageIntent {
    #region Actions - Pages

    internal override void Apply(Pages pages, PageTurn turn) {
        if (pages.PageForTab(WorkspaceId, WindowId, TabId) is not null || pages.AwaitsPromotedPage(WorkspaceId, WindowId, TabId))
            return;
        new OpenPage(PageId, WorkspaceId, SpaceId, TabId, WindowId).Apply(pages, turn);
    }

    #endregion
}
