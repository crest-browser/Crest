using CrestCore.Application;
using CrestCore.Domain;

namespace CrestCore.Contracts;

/// The engine deferred a click that the core decided should open in a routed Space.
public sealed record InternalLinkFollowed(Guid PageId, string Url, bool Foreground) : EngineEvent {
    #region Actions - Routing

    /// Opens the address in the live matching Space once the engine's navigation policy has returned.
    internal override void Route(CrestApp app, Engine engine, ChangeFeed changes) {
        if (app.Pages.Hosted(PageId) is not { Phase.HoldsEnginePage: true } page || !ReferenceEquals(page.Engine, engine)
            || app.Device.InternalLinkDestination(page, Url) is not { } space) return;
        try {
            Device.OpenRoutedLink(app, changes, page.WorkspaceId, page.WindowId, space, app.Ids.Next(), Url, Foreground);
        } catch (Rejected) {
            // A deferred click cannot change the session after its destination stops accepting tabs.
        }
    }

    #endregion
}
