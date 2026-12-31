using CrestCore.Application;

namespace CrestCore.Contracts;

/// Creates a page for an unloaded tab and loads its address when the engine
/// has no saved state to restore. A page the tab already owns or is taking
/// satisfies the request and keeps its navigation.
public sealed record RestoreTabPage(Guid PageId, Guid WorkspaceId, Guid SpaceId, Guid TabId, Guid WindowId) : PageIntent {
    #region Actions - Pages

    internal override void Apply(Pages pages, CoreTurn turn) {
        if (pages.ResidentPage(WorkspaceId, WindowId, TabId) is not null || pages.AwaitsPromotedPage(WorkspaceId, WindowId, TabId))
            return;
        new OpenPage(PageId, WorkspaceId, SpaceId, TabId, WindowId).Apply(pages, turn);
        new StartTabPage(PageId, TabId).Apply(pages, turn);
    }

    #endregion
}
