using CrestCore.Application;

namespace CrestCore.Contracts;

/// Records which Quick Window displays the page so the core can identify
/// its Space when Chromium reports only the native window ID.
public sealed record RegisterQuickWindowSurface(Guid PageId, Guid WindowId) : PageIntent {
    #region Actions - Pages

    internal override void Apply(Pages pages, CoreTurn turn) {
        if (pages.Hosted(PageId) is { TabId: null } page && page.Transient == TransientPresentation.QuickWindow)
            page.QuickWindowSurfaceId = WindowId;
    }

    #endregion
}
