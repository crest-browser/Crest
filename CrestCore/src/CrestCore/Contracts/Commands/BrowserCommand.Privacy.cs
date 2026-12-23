namespace CrestCore.Contracts;

public sealed partial class BrowserCommand {
    #region Static Variables

    public static readonly BrowserCommand ToggleContentBlocking = new(Kinds.ToggleContentBlocking,
        name: "toggleContentBlocking", CommandSection.Privacy, title: "Toggle Content Blocking", symbol: "shield",
        searchTerms: "ads trackers privacy protection", requiredCapability: EngineCapability.ContentBlocking,
        availableWhen: ShowingSpace, actsOnPage: true,
        perform: run => run.ShownPage?.ToggleContentBlocking(run));

    public static readonly BrowserCommand BlockElement = new(Kinds.BlockElement, name: "blockElement",
        CommandSection.Privacy, title: "Block Element", symbol: "eye.slash",
        searchTerms: "hide remove ads annoyance picker filter", requiredCapability: EngineCapability.ContentBlocking,
        availableWhen: ShowingWebPage, actsOnPage: true,
        perform: run => {
            if (run.CommandPage is { ShowsSite: true } page && run.App.Device.ContentBlockingLevel.BlocksContent
                && page.Supports(EngineCapability.ContentBlocking)) {
                run.Request(new StartElementBlocking(page.Id, FromContextMenu: false));
            }
        });

    public static readonly BrowserCommand ShowBlockedElements = new(Kinds.ShowBlockedElements,
        name: "showBlockedElements", CommandSection.Privacy, title: "Show Blocked Elements", symbol: "eye",
        searchTerms: "unhide restore undo picker filter", requiredCapability: EngineCapability.ContentBlocking,
        availableWhen: ShowingWebPage, actsOnPage: true,
        perform: run => run.CommandPage?.ShowBlockedElements(run));

    public static readonly BrowserCommand ClearSiteCookies = new(Kinds.ClearSiteCookies, name: "clearSiteCookies",
        CommandSection.Privacy, title: "Clear Cookies for This Site", symbol: "person.crop.circle.badge.xmark",
        searchTerms: "site data storage local session indexeddb service workers sign out delete remove",
        availableWhen: ShowingWebPage, actsOnPage: true,
        formerNames: ["clearCookies"],
        tags: [CommandTag.CleanUp],
        perform: run => run.CommandPage?.ClearSiteData(BrowsingDataCategory.SiteData, run));

    public static readonly BrowserCommand ClearSiteCache = new(Kinds.ClearSiteCache, name: "clearSiteCache",
        CommandSection.Privacy, title: "Clear Cache for This Site", symbol: "trash",
        searchTerms: "cached images files empty delete remove",
        availableWhen: ShowingWebPage, actsOnPage: true,
        formerNames: ["clearCache"],
        tags: [CommandTag.CleanUp],
        perform: run => run.CommandPage?.ClearSiteData(BrowsingDataCategory.Cache, run));

    // Opens the page's address in private browsing, which keeps nothing of
    // the visit. A private window has nowhere more private to send it.
    public static readonly BrowserCommand OpenPageInPrivateWindow = new(Kinds.OpenPageInPrivateWindow,
        name: "openPageInPrivateWindow", CommandSection.Privacy, title: "Open Page in Private Window", symbol: "eyeglasses",
        searchTerms: "incognito private browsing open again",
        availableWhen: (facts, page) => ShowingWebPage(facts, page) && !facts.IsPrivate, actsOnPage: true,
        formerNames: ["openInPrivateWindow"],
        perform: run => {
            if (!run.IsPrivate && run.CommandPage is { HasDocument: true, DocumentAddress: { } url })
                run.Request(new OpenPrivateWindow(url));
        });

    #endregion
}
