using CrestCore.Application;

namespace CrestCore.Contracts;

/// Releases the transient page still owned by this frame. A lost reply
/// during promotion may leave the page already owned by the browser tab.
public sealed record ReleaseQuickWindowPage(Guid PageId, Guid ShellWindowId) : PageIntent {
    #region Actions - Pages

    internal override void Apply(Pages pages, PageTurn turn) {
        if (pages.Hosted(PageId) is not { TabId: null } page) return;
        var owner = page.QuickWindowFrameId ?? page.WindowHandoff?.Notice.ShellWindowId;
        if (owner == ShellWindowId) new ReleasePage(PageId, KeepsState: false).Apply(pages, turn);
    }

    #endregion
}
