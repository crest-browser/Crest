using CrestCore.Application;

namespace CrestCore.Contracts;

/// Starts the tab's first navigation once its page is ready. A host that
/// attaches a native view first sends this when it has no engine state to
/// restore or its engine declined that state. The tab supplies the address,
/// even if it changed between opening the page and attaching the view.
public sealed record StartTabPage(Guid PageId, Guid TabId) : PageIntent {
    #region Actions - Pages

    internal override void Apply(Pages pages, CoreTurn turn) {
        var page = pages.Known(PageId);
        if (page.TabId != TabId || page.WasOffered || page.LoadedAt != 0 || !page.AwaitsFirstLoad || page.Live.PendingUrl is not null) return;
        var space = pages.Hosting(pages.Device.Workspace(page.WorkspaceId), page.SpaceId);
        if (space.ProfileId != page.ProfileId || space.Tabs.FirstOrDefault(tab => tab.Id == TabId) is not { NativeContent: null } tab) return;
        var address = tab.Url ?? tab.SavedUrl;
        if (string.IsNullOrWhiteSpace(address)) return;
        try {
            new LoadAddress(PageId, address).Apply(pages, turn);
        } catch (Rejected refused) when (refused.Rejection is UnsupportedAddress) {
            // Leave the page available for another address.
        }
    }

    #endregion
}
