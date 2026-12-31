using CrestCore.Application;

namespace CrestCore.Contracts;

/// The saved or pinned tab `TabId` put its page away, as window `WindowId`
/// asked. The window always dismisses its Peeks. It lets the page itself
/// go only when ReleasesPage, preserving state unless the tab returned
/// to its saved address.
public sealed record TabPagePutAway(Guid WorkspaceId, Guid WindowId, Guid SpaceId, Guid TabId, bool KeepsState, bool ReleasesPage) : Change {
    #region Actions - Queueing

    /// Lets go of the pages the tab put away.
    internal override void Queued(CrestApp app) => app.ReleasePages(this);

    #endregion
}
