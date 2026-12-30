using CrestCore.Application;

namespace CrestCore.Contracts;

/// Keeps `State`, what the engine of the open page `PageId` needs to bring its
/// history back as it is now, for the first page of `CopyTabId`, a copy of the
/// page's tab, which then opens where the page was scrolled to. Kept in memory
/// only, until that page opens. Refused for a page the core does not host.
public sealed record KeepCopiedPageState(Guid PageId, Guid CopyTabId, byte[] State) : PageIntent {
    #region Actions - Pages

    internal override void Apply(Pages pages, CoreTurn turn) {
        var page = pages.Known(PageId);
        if (page.History.Shown is { } shown && State.Length > 0)
            pages.Kept.KeepCopied(page.WorkspaceId, page.SpaceId, CopyTabId, new(page.Engine.Kind, new PageRestoreState(shown.Url, State)));
    }

    #endregion
}
