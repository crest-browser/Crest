namespace CrestCore.Contracts;

public sealed partial class BrowserCommand {
    #region Static Variables

    public static readonly BrowserCommand ToggleContentBlocking = new(Kinds.ToggleContentBlocking,
        name: "toggleContentBlocking", CommandSection.Privacy, title: "Toggle Content Blocking", symbol: "shield",
        searchTerms: "ads trackers privacy protection", requiredCapability: EngineCapability.ContentBlocking,
        needs: [CommandNeed.Space, CommandNeed.ShownEngine(EngineCapability.ContentBlocking), CommandNeed.WebOrigin,
            CommandNeed.SpaceBlocks],
        actsOnPage: true,
        agents: AgentAccess.NotOffered,
        perform: turn => turn.Place.ShownPage?.ToggleContentBlocking(turn));

    public static readonly BrowserCommand BlockElement = new(Kinds.BlockElement, name: "blockElement",
        CommandSection.Privacy, title: "Block Element", symbol: "eye.slash",
        searchTerms: "hide remove ads annoyance picker filter", requiredCapability: EngineCapability.ContentBlocking,
        needs: [CommandNeed.WebPage, CommandNeed.Engine(EngineCapability.ContentBlocking), CommandNeed.Site,
            CommandNeed.BlockingLevel],
        actsOnPage: true,
        agents: AgentAccess.NotOffered,
        perform: turn => {
            if (turn.Place.CommandPage is { } page) turn.Request(new StartElementBlocking(page.Id, FromContextMenu: false));
        });

    public static readonly BrowserCommand ShowBlockedElements = new(Kinds.ShowBlockedElements,
        name: "showBlockedElements", CommandSection.Privacy, title: "Show Blocked Elements", symbol: "eye",
        searchTerms: "unhide restore undo picker filter", requiredCapability: EngineCapability.ContentBlocking,
        needs: [CommandNeed.WebPage, CommandNeed.Engine(EngineCapability.ContentBlocking), CommandNeed.BlockedElements],
        actsOnPage: true,
        agents: AgentAccess.NotOffered,
        perform: turn => turn.Place.CommandPage?.ShowBlockedElements(turn));

    public static readonly BrowserCommand ClearSiteCookies = new(Kinds.ClearSiteCookies, name: "clearSiteCookies",
        CommandSection.Privacy, title: "Clear Cookies for This Site", symbol: "person.crop.circle.badge.xmark",
        searchTerms: "site data storage local session indexeddb service workers sign out delete remove",
        needs: [CommandNeed.WebPage, CommandNeed.Site], actsOnPage: true,
        formerNames: ["clearCookies"],
        tags: [CommandTag.CleanUp],
        agents: AgentAccess.AsksEachTime,
        perform: turn => turn.Place.CommandPage?.ClearSiteData(BrowsingDataCategory.SiteData, turn));

    public static readonly BrowserCommand ClearSiteCache = new(Kinds.ClearSiteCache, name: "clearSiteCache",
        CommandSection.Privacy, title: "Clear Cache for This Site", symbol: "trash",
        searchTerms: "cached images files empty delete remove",
        needs: [CommandNeed.WebPage, CommandNeed.Site], actsOnPage: true,
        formerNames: ["clearCache"],
        tags: [CommandTag.CleanUp],
        agents: AgentAccess.AsksEachTime,
        perform: turn => turn.Place.CommandPage?.ClearSiteData(BrowsingDataCategory.Cache, turn));

    // Opens the page's address in private browsing, which keeps nothing of
    // the visit. A private window has nowhere more private to send it.
    public static readonly BrowserCommand OpenPageInPrivateWindow = new(Kinds.OpenPageInPrivateWindow,
        name: "openPageInPrivateWindow", CommandSection.Privacy, title: "Open Page in Private Window", symbol: "eyeglasses",
        searchTerms: "incognito private browsing open again",
        needs: [CommandNeed.WebPage, CommandNeed.NotPrivate], actsOnPage: true,
        formerNames: ["openInPrivateWindow"],
        agents: AgentAccess.AsksEachTime,
        perform: turn => {
            if (turn.Place.CommandPage is { DocumentAddress: { } url }) turn.Request(new OpenPrivateWindow(url));
        });

    #endregion
}
