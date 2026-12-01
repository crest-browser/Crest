using CrestCore.Application;

namespace CrestCore.Contracts;

/// Opens the page of a Quick Window created by the person. The browser window
/// supplies its workspace and Space, while the native frame owns its engine
/// page even if the interface reloads. The frame identity also names the page.
public sealed record OpenQuickWindowPage(Guid ShellWindowId, Guid WorkspaceId, Guid SpaceId, Guid WindowId) : PageIntent {
    #region Actions - Pages

    internal override void Apply(Pages pages, PageTurn turn) {
        if (pages.Hosted(ShellWindowId) is { QuickWindowFrameId: { } frame } && frame == ShellWindowId) return;
        new OpenPage(ShellWindowId, WorkspaceId, SpaceId, TabId: null, WindowId, TransientPresentation.QuickWindow)
            .Create(pages, turn, ShellWindowId);
    }

    #endregion
}
