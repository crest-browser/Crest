using CrestCore.Application;
using CrestCore.Domain;

namespace CrestCore.Contracts;

/// Asks a page to load what the person typed or chose: an address, or words
/// the Space's search engine looks up. The core resolves `Input` by the
/// address rules of the page's Space and engine, shows the page heading there
/// and asks the page's engine to load it. Refused when the page is not open or
/// its engine holds no page to load into, its Space is locked or being
/// deleted, or `Input` names nothing a page can load, as blank input does.
/// A settings link (`SettingsLink`) loads nothing: it asks the main window
/// showing the page's Space to open Settings there, and the page keeps its
/// address and history.
public sealed record Navigate(Guid PageId, string Input) : PageIntent {
    #region Actions - Pages

    internal override void Apply(Pages pages, PageTurn turn) {
        if (SettingsLink.Read(Input) is { } link) {
            var page = pages.Known(PageId);
            ShowSettings(pages.Device, turn.Changes, link, page.WorkspaceId, page.SpaceId, page.WindowId);
            return;
        }
        AddressResolution? typed = null;
        Load(pages, turn, PageId, (provider, showsInternalPages) => (typed = AddressResolution.Typed(Input, provider, showsInternalPages)).Url);
        if (typed is not null) pages.Hosted(PageId)?.FallBackToHttp(typed);
    }

    /// Loads into page `pageId` the address `resolve` makes for what its Space
    /// searches with and whether its engine shows internal pages. A
    /// load to a site chosen for another registered engine moves the page
    /// there, which loads it instead. The palette can bind a fallback to this load.
    internal static void Load(Pages pages, PageTurn turn, Guid pageId, Func<SearchProvider, bool, string> resolve,
        AddressResolution? fallback = null) {
        var page = pages.Known(pageId);
        if (!page.Phase.HoldsEnginePage) throw new Rejected(new PageNotLoadable(page.Id));
        var space = pages.Hosting(pages.Device.Workspace(page.WorkspaceId), page.SpaceId);
        bool isPrivate = pages.Device.Workspace(page.WorkspaceId).Kind.IsPrivate;
        var url = resolve(pages.Device.SearchCatalog.For(space.Settings.BrowsingPreferences, isPrivate),
            page.Engine.Supports(EngineCapability.InternalPages));
        fallback ??= pages.TakePaletteLoad(page, url);
        if (pages.Chosen(space, url) is { } chosen && !ReferenceEquals(chosen, page.Engine)) {
            turn.Closing.Move(page, chosen, url, RehostReason.SiteChoice, remembersSite: false, turn, fallback);
            return;
        }
        pages.Update(page, turn.Changes, () => page.Load(url));
        if (fallback is not null) page.FallBackToHttp(fallback);
        turn.Issue(page.Engine, new LoadPage(page.Id, url));
    }

    #endregion

    #region Actions - Settings Links

    /// Asks the main window over `workspaceId` that shows `spaceId` to open
    /// `link`: `hostId` when it shows that Space, else another that does, else
    /// whichever window the platform uses, since a settings link never opens a
    /// window. A Quick Window is never one of the device's main windows, so
    /// its link goes to the main window showing its Space.
    internal static void ShowSettings(Device device, ChangeFeed changes, SettingsLink link, Guid workspaceId, Guid spaceId,
        Guid hostId) {
        Guid?[] candidates = [hostId, device.ReturnWindow(workspaceId, spaceId, Guid.Empty)];
        var windowId = candidates.FirstOrDefault(candidate => candidate is { } id
            && device.Showing(id, spaceId: null) is { } shown && shown.WorkspaceId == workspaceId && shown.SpaceId == spaceId);
        changes.Publish(new PlatformActionRequested(windowId, new OpenSettingsLink(link)));
    }

    #endregion
}
