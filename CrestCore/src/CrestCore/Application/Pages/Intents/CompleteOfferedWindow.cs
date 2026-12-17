using CrestCore.Application;

namespace CrestCore.Contracts;

/// The frame that claimed the popup now holds its page in the engine.
public sealed record CompleteOfferedWindow(Guid PageId, Guid ShellWindowId) : PageIntent {
    #region Actions - Pages

    internal override void Apply(Pages pages, PageTurn turn) {
        var page = pages.Known(PageId);
        if (page.WindowHandoff?.Complete(ShellWindowId) == true
            || (!pages.Device.Platform.Pages.TracksOfferedWindowHandoffs && page.TabId is null
                && page.Transient == TransientPresentation.QuickWindow && page.QuickWindowFrameId is null)) {
            page.QuickWindowFrameId = ShellWindowId;
        }
    }

    #endregion
}
