using CrestCore.Contracts;
using CrestCore.Domain;

namespace CrestCore.Application;

/// One turn's execution context for running a `ShortcutCommand` or
/// `SiteControlAction`. Resolves the issuing window, workspace, shown Space
/// and tab, and the command/shown page, commits core intents without
/// exceptions for expected outcomes, and publishes `PlatformActionRequested`
/// when only the host platform can act.
internal sealed class CommandExecution {
    #region Variables

    private readonly CrestApp app;
    private readonly CommandContext context;
    private readonly ChangeFeed changes;
    private readonly Window? window;
    private readonly NativeSessionAuthority? workspace;
    private readonly SpaceState? shownSpace;
    private readonly TabState? shownTab;
    private readonly Page? commandPage;
    private readonly Page? shownPage;
    private readonly WindowCommandFacts? windowFacts;

    internal Guid? WindowId => window?.Id ?? context.WindowId;
    internal Guid WorkspaceId => workspace?.WorkspaceId ?? Guid.Empty;
    internal NativeSessionAuthority? Workspace => workspace;
    internal SpaceState? ShownSpace => shownSpace;
    internal TabState? ShownTab => shownTab;
    internal Page? CommandPage => commandPage;
    internal Page? ShownPage => shownPage;
    internal Guid? CommandPageId => commandPage?.Id ?? context.PageId;
    internal InterfaceLayoutDirection LayoutDirection => context.LayoutDirection;
    internal CommandPageFacts? PageFacts => context.PageFacts;
    internal bool IsPrivate => workspace?.IsPrivateBrowsing == true;
    internal bool IsShownSpaceLocked => workspace is not null && shownSpace is not null && workspace.IsLocked(shownSpace);
    internal bool ContentBlockingBlocksContent => app.Device.ContentBlockingLevel.BlocksContent;

    #endregion

    #region Constructors

    private CommandExecution(CrestApp app, CommandContext context, ChangeFeed changes, Window? window,
        NativeSessionAuthority? workspace, SpaceState? shownSpace, TabState? shownTab, Page? commandPage, Page? shownPage,
        WindowCommandFacts? windowFacts) {
        this.app = app;
        this.context = context;
        this.changes = changes;
        this.window = window;
        this.workspace = workspace;
        this.shownSpace = shownSpace;
        this.shownTab = shownTab;
        this.commandPage = commandPage;
        this.shownPage = shownPage;
        this.windowFacts = windowFacts;
    }

    #endregion

    #region Actions - Creation

    /// Captures the window, Space, tab, and page that `context` targets inside
    /// an active `CrestApp.Turn`.
    internal static CommandExecution Create(CrestApp app, CommandContext context, ChangeFeed changes) {
        Window? window = context.WindowId is { } windowId ? app.Device.OpenWindow(windowId) : null;
        Page? explicitPage = context.PageId is { } pageId ? app.Pages.Hosted(pageId) : null;
        NativeSessionAuthority? workspace = window is not null
            ? app.Device.Attached(window.WorkspaceId)
            : explicitPage is not null
                ? app.Device.Attached(explicitPage.WorkspaceId)
                : null;
        SpaceState? shownSpace = null;
        TabState? shownTab = null;
        WindowCommandFacts? windowFacts = null;
        if (window is not null && workspace is not null) {
            var session = workspace.Current;
            Guid spaceId;
            Guid? tabId;
            lock (app.Device.Gate) {
                spaceId = window.ShownSpaceId;
                tabId = window.Tab(spaceId);
                windowFacts = window.CommandFacts(session, workspace.IsPrivateBrowsing);
            }
            shownSpace = Device.Available(session, spaceId);
            shownTab = shownSpace is not null && tabId is { } shownId
                ? shownSpace.Tabs.FirstOrDefault(tab => tab.Id == shownId)
                : null;
        } else {
            shownSpace = explicitPage is not null && workspace is not null
                ? Device.Available(workspace.Current, explicitPage.SpaceId)
                : null;
        }
        Page? tabPage = window is not null && workspace is not null && shownTab is not null
            ? app.Pages.PageShowing(workspace.WorkspaceId, window.Id, shownTab.Id)
            : null;
        Page? commandPage = explicitPage ?? tabPage;
        // A Peek page has no tab, so page-wide controls such as Reader,
        // translation, inspector, and content blocking still target the tab's
        // shown page underneath, matching `BrowserCommandActions.shownPage`.
        Page? shownPage = explicitPage is { TabId: not null } ? explicitPage : tabPage ?? explicitPage;
        return new(app, context, changes, window, workspace, shownSpace, shownTab, commandPage, shownPage, windowFacts);
    }

    #endregion

    #region Actions - Dispatch

    /// Whether the current window and page state allow `command` to run.
    internal bool Allows(ShortcutCommand command) {
        if (commandPage is { TabId: null } && command.ActsOnPage) {
            var transientFacts = new WindowCommandFacts(
                ShowsSpace: shownSpace is not null,
                IsPrivate: IsPrivate,
                ShownTab: null,
                HasArchivedTabs: shownSpace?.ArchivedTabs.Count > 0,
                HasSplitCandidate: false,
                CardCount: 0,
                HasOpenFolder: false);
            var effectivePage = context.PageFacts ?? new CommandPageFacts(HasDocument: DocumentAddressOf(commandPage) is not null);
            return command.IsAvailable(transientFacts, effectivePage);
        }
        if (windowFacts is not null) {
            return command.IsAvailable(windowFacts, context.PageFacts);
        }
        return command.RunsWithoutWindow;
    }

    /// Runs `command` if this platform and registered engines offer it and the
    /// current window and page allow it.
    internal void Perform(ShortcutCommand command) {
        var offered = app.RegisteredEngines().Offered;
        if (!command.IsOffered(app.Device.Platform, offered.Contains) || !Allows(command)) return;
        command.Perform(this);
    }

    /// Runs `action` if this platform and registered engines offer it.
    internal void Perform(SiteControlAction action) {
        var offered = app.RegisteredEngines().Offered;
        if (!action.IsOffered(app.Device.Platform, offered.Contains)) return;
        action.Perform(this);
    }

    #endregion

    #region Actions - Committing

    /// Draws a fresh identity from the core's identity source.
    internal Guid NextId() => app.Ids.Next();

    /// Publishes `action` for the issuing window (or the application when
    /// `WindowId` is null).
    internal void Request(PlatformAction action) => changes.Publish(new PlatformActionRequested(WindowId, action));

    /// Dry-runs `intent` through `Device.Refusal` and commits it when accepted;
    /// when refused and `announcesRejection` is set, publishes
    /// `ShowRejectionNotice` instead of throwing.
    internal bool TryCommit(SessionIntent intent, bool announcesRejection = false) {
        if (workspace is null) return false;
        if (Device.Refusal(workspace, intent, app.Clock.Now, app.Pages) is { } refusal) {
            if (announcesRejection) Request(new ShowRejectionNotice(refusal));
            return false;
        }
        intent.Commit(app, changes);
        return true;
    }

    /// Runs a window intent inside the current turn.
    internal void CommitWindow(WindowIntent intent) => app.Device.Handle(intent, app.DeviceTurn(changes));

    /// Runs a page intent inside the current turn and updates the published
    /// engine roster if needed.
    internal void CommitPage(PageIntent intent) {
        app.Pages.Handle(intent, new PageTurn(changes, app.Issue, app.ClosePreparations));
        app.PublishEngines(changes.Publish);
    }

    #endregion

    #region Actions - Capabilities and Facts

    /// Whether the page has a committed or displayed document, honoring
    /// `CommandPageFacts.HasDocument` when supplied.
    internal bool HasDocument(Page page) => context.PageFacts?.HasDocument ?? DocumentAddressOf(page) is not null;

    /// Checks a host-supplied page fact, defaulting to `defaultWhenAbsent`
    /// when `CommandPageFacts` was omitted.
    internal bool PageAllows(Func<CommandPageFacts, bool> predicate, bool defaultWhenAbsent = true) =>
        context.PageFacts is null ? defaultWhenAbsent : predicate(context.PageFacts);

    /// The document URL of `page`: its committed document address, falling
    /// back to its live URL.
    internal static string? DocumentAddressOf(Page page) => page.DocumentAddress ?? page.Live.Url;

    /// Whether `page` currently displays a site with a non-empty host
    /// (matching `BrowserCommandActions.commandPageShowsSite`).
    internal static bool PageShowsSite(Page page) => SiteHostOf(page) is not null;

    /// Whether the page's own engine supports `capability`, or when no page
    /// exists, whether the default engine supports it (matching
    /// `BrowserCommandActions.supportsEngineCapability`).
    internal bool SupportsEngineCapability(EngineCapability capability) =>
        shownPage?.Engine.Supports(capability) ?? app.Engines.Default?.Supports(capability) == true;

    /// Whether `page`'s own engine supports `capability`.
    internal static bool EngineSupports(Page page, EngineCapability capability) => page.Engine.Supports(capability);

    #endregion

    #region Actions - Tabs and Windows

    /// Closes the shown tab as its section closes one, or asks the host to
    /// close the window when `TabDismissalAction` says only the window is left
    /// (or when no Space or tab is shown).
    internal void CloseTabOrWindow() {
        if (window is null || workspace is null || shownSpace is not { } space || shownTab is not { } tab
            || TabDismissalAction.Of(tab.Placement, tab.IsStartPage, space.Tabs.Count).ClosesWindow) {
            Request(new CloseHostWindow());
            return;
        }
        TryCommit(new CloseTab(workspace.WorkspaceId, window.Id, space.Id, tab.Id));
    }

    /// Moves the shown tab into Saved Tabs, or a saved tab back to Current
    /// Tabs, leaving Start Pages untouched (matching
    /// `BrowserCommandActions.toggleSelectedTabSaved`).
    internal void ToggleSelectedTabSaved() {
        if (workspace is null || shownSpace is not { } space || shownTab is not { IsStartPage: false } tab) return;
        var destination = tab.Placement == TabPlacement.Saved ? TabPlacement.Current : TabPlacement.Saved;
        TryCommit(new MoveTab(workspace.WorkspaceId, space.Id, tab.Id, destination, FolderId: null, BeforeTabId: null,
            LeavesSplit: false));
    }

    /// Returns a saved or pinned tab that has wandered back to its saved
    /// address, loading it in the hosted page when one is open (matching
    /// `BrowserSavedLocationRestoreAction.perform`).
    internal void ReturnSelectedTabToSavedAddress() {
        if (window is null || workspace is null || shownSpace is not { } space
            || shownTab is not { SavedAddress: { } savedUrl } tab) return;
        if (!new CanReturnToSavedAddress(workspace.WorkspaceId, window.Id, space.Id, tab.Id).Answer(app).ChangesPage) return;
        if (!TryCommit(new ReturnToSavedAddress(workspace.WorkspaceId, space.Id, tab.Id))) return;
        if (shownPage is { } page && page.TabId == tab.Id && page.Live.PendingUrl != savedUrl
            && app.Pages.Shown(page) is { } hosting && hosting.ProfileId == page.ProfileId) {
            CommitPage(new LoadAddress(page.Id, savedUrl));
        }
    }

    /// Selects the Nth sidebar stop (`number` is 1-based) in the shown Space,
    /// matching `NumberedSelections` and `BrowserCommandActions.selectTab`.
    internal void SelectNumberedTab(int number) {
        if (window is null || shownSpace is not { } space) return;
        var stops = space.Stops();
        int index = number - 1;
        if (index < 0 || index >= stops.Count) return;
        CommitWindow(new ShowTab(window.Id, space.Id, stops[index].Members[0]));
    }

    /// Selects the Nth showable Space (`number` is 1-based) in the window's
    /// workspace, matching `NumberedSelections` and
    /// `BrowserCommandActions.selectSpace`.
    internal void SelectNumberedSpace(int number) {
        if (window is null || workspace is null) return;
        var spaces = Window.Showable(workspace.Current).ToList();
        int index = number - 1;
        if (index < 0 || index >= spaces.Count) return;
        CommitWindow(new ShowSpace(window.Id, spaces[index].Id));
    }

    #endregion

    #region Actions - Split View

    /// Adds the next eligible tab in the shown tab's sidebar list to its
    /// split, matching `SplitJoinCandidate` and
    /// `BrowserCommandActions.splitWithNextTab`.
    internal void SplitWithNextTab() {
        if (window is null || workspace is null || shownSpace is not { } space || shownTab is not { } tab) return;
        if (space.SplitCandidate(tab.Id) is not { } candidate) return;
        TryCommit(new JoinSplit(workspace.WorkspaceId, window.Id, space.Id, candidate, tab.Id, Index: null));
    }

    /// Moves focus one card along the shown split in `direction`, wrapping at
    /// both ends (matching `BrowserCommandActions.focusAdjacentSplitCard`).
    internal void FocusAdjacentSplitCard(AdjacentDirection direction) {
        if (window is null || shownSpace is not { } space || shownTab is not { } tab) return;
        var cards = ShownSplitMembers(space, tab.Id);
        if (cards.Count < 2) return;
        int index = cards.IndexOf(tab.Id);
        if (index < 0) return;
        CommitWindow(new ShowTab(window.Id, space.Id, cards[direction.From(index, cards.Count)]));
    }

    /// Slides the focused split card by `offset` along its split run when a
    /// slot exists there (matching `BrowserCommandActions.moveFocusedSplitCard`).
    internal void MoveFocusedSplitCard(int offset) {
        if (workspace is null || shownSpace is not { } space || shownTab is not { } tab) return;
        var cards = ShownSplitMembers(space, tab.Id);
        int index = cards.IndexOf(tab.Id);
        if (!InterfaceLayoutDirection.CanStep(index, cards.Count, offset)) return;
        TryCommit(new StepSplitMember(workspace.WorkspaceId, space.Id, tab.Id, offset));
    }

    private static List<Guid> ShownSplitMembers(SpaceState space, Guid tabId) {
        foreach (var list in space.Sidebar.Lists) {
            foreach (var row in list.Rows) {
                if (row.Kind.GroupsTabs && row.Members.Contains(tabId)) return [.. row.Members];
            }
        }
        return [tabId];
    }

    #endregion

    #region Actions - Page, Links, Zoom and Privacy

    /// Steps the command page's history by `offset` (`-1` back, `1` forward)
    /// when its live state allows it and no close preparation is underway.
    internal void StepPageHistory(int offset) {
        if (commandPage is not { } page) return;
        bool allowed = offset < 0 ? page.Live.CanGoBack : page.Live.CanGoForward;
        if (!allowed) return;
        if (offset == -1 && !page.History.CanGoBack && page.OpenerTabId is not null && app.ClosePreparations.Underway is not null)
            return;
        CommitPage(new StepHistory(page.Id, offset));
    }

    /// Produces a Super Copy `CopiedLink` for the command page, or null when
    /// no command page has a document address.
    internal (Guid PageId, CopiedLink Link)? CopyLinkOfCommandPage() {
        if (commandPage is not { } page || !HasDocument(page) || DocumentAddressOf(page) is not { } address) return null;
        return (page.Id, MakeCopiedLink(address, page.Live.Title));
    }

    /// Cleans `url` through `LinkToCopy` and formats its Markdown through
    /// `CopiedLink.Of`.
    internal CopiedLink MakeCopiedLink(string url, string? title) {
        string cleaned = new LinkToCopy(url).Answer(app);
        return CopiedLink.Of(cleaned, title);
    }

    /// Steps the command page's zoom via `step`, persisting the host's zoom in
    /// the page's profile when it shows an HTTP(S) site and requesting
    /// `ApplyPageZoom` from the host page.
    internal void StepZoom(PageZoomStep step) {
        if (commandPage is not { } page || !HasDocument(page) || !page.Engine.Supports(EngineCapability.Zoom)
            || !PageAllows(facts => !facts.HasDeveloperViewport)) return;
        double defaultZoom = app.Device.Pages.DefaultZoom;
        double current = CurrentZoomOf(page, defaultZoom);
        if (step.Target(current, defaultZoom) is not { } next) return;
        if (DocumentAddressOf(page) is { } address && SiteZoomLedger.Host(address) is not null
            && SiteZoomLedger.Allows(next) && app.Pages.Shown(page) is { } space && space.ProfileId == page.ProfileId) {
            CommitPage(new SetSiteZoom(page.Id, address, step.AppliesWhenUnchanged ? null : next));
        }
        Request(new ApplyPageZoom(page.Id, next, PageZoomStep.Percent(next)));
    }

    /// Turns content blocking off or back on for the shown page's site in its
    /// Space and reloads the page (matching `SiteContentBlockingSwitch` and
    /// `BrowserCommandActions.toggleContentBlocking`).
    internal void ToggleContentBlocking() {
        if (shownPage is not { } page || !HasDocument(page) || !page.Engine.Supports(EngineCapability.ContentBlocking)) return;
        if (DocumentAddressOf(page) is not { } address || WebOriginOf(address) is not { } origin) return;
        if (!app.Device.Blocks(page.SpaceId, origin: null)) return;
        if (app.Pages.Shown(page) is null) return;
        bool blocks = app.Device.Blocks(page.SpaceId, origin);
        app.Device.SetBlocking(page.SpaceId, origin, !blocks, changes);
        Request(new ReloadHostPage(page.Id));
    }

    /// Removes the person's element-hiding filters for the command page's site
    /// and reloads the page when any rule went (matching
    /// `BrowserBlockedElements.show`).
    internal void ShowBlockedElements() {
        if (commandPage is not { } page || !page.Engine.Supports(EngineCapability.ContentBlocking)) return;
        if ((page.Live.Url ?? page.DocumentAddress) is not { } address || WebOriginOf(address) is null) return;
        if (!new UnblockElements(address).RemoveFilters(app)) return;
        changes.Publish(new FilterListsChanged(app.Filters.States()));
        Request(new ReloadHostPage(page.Id));
    }

    /// Erases `category` for the command page's site in its profile and
    /// requests an origin reload (matching `BrowserPage.clearSiteData`).
    internal void ClearCommandPageSiteData(BrowsingDataCategory category) {
        if (!category.ClearsBySite || commandPage is not { } page || SiteHostOf(page) is not { } host) return;
        if (app.Device.LockedSpace(page.ProfileId) is not null) return;
        var intent = new DeleteSiteData(NextId(), page.ProfileId, IsPrivate, [host], [category]);
        app.DataDeletions.Handle(intent, changes, app.Issue);
        Request(new ReloadHostPageFromOrigin(page.Id));
    }

    /// Moves the shown page to the first registered engine other than its own
    /// (matching `BrowserMacSiteControlAction.openInOtherEngine`).
    internal void OpenPageInOtherEngine() {
        if (shownPage is not { } page || app.Pages.Shown(page) is null || app.ClosePreparations.Underway is not null) return;
        var other = EngineKind.All
            .Select(kind => app.Engines.Registered(kind))
            .FirstOrDefault(engine => engine is not null && !ReferenceEquals(engine, page.Engine));
        if (other is null) return;
        CommitPage(new RehostPage(page.Id, other.Kind, RemembersSite: false));
    }

    /// Opens or toggles the web inspector on `panel` for the shown page
    /// (matching `BrowserMacSiteControlAction.inspector`).
    internal void ShowWebInspectorPanel(InspectorPanel panel) {
        if (shownPage is not { } page || !HasDocument(page) || !page.Engine.Supports(EngineCapability.Inspector)) return;
        Request(new ShowWebInspectorPanel(page.Id, panel));
    }

    /// Developer Mode's Clear Cookies and Reload action (matching
    /// `BrowserMacSiteControlAction.clearCookiesAndReload`).
    internal void ClearCookiesAndReload() {
        if (!PageAllows(facts => facts.IsDeveloperModeEnabled)) return;
        Perform(ShortcutCommand.ClearSiteCookies);
    }

    /// Presents Add to Home Screen for the command page on mobile platforms
    /// (matching `MobileSiteControls.addToHomeScreen`).
    internal void AddCommandPageToHomeScreen() {
        if (commandPage is not { } page || DocumentAddressOf(page) is not { } address || WebOriginOf(address) is null) return;
        if (!PageAllows(facts => facts.CanAddToHomeScreen)) return;
        Request(new AddPageToHomeScreen(page.Id));
    }

    /// Hides the compact mobile page toolbar (matching
    /// `MobileSiteControls.hideToolbar`).
    internal void HideCompactToolbar() {
        if (!PageAllows(facts => facts.CanHideToolbar)) return;
        Request(new HideCompactToolbar());
    }

    private double CurrentZoomOf(Page page, double defaultZoom) {
        if (context.PageFacts?.CurrentZoom is { } live && double.IsFinite(live)) return live;
        if (DocumentAddressOf(page) is { } address && app.Pages.Shown(page) is { } space
            && app.Device.SiteZoom(page, space, address).Factor is { } saved) {
            return saved;
        }
        return defaultZoom;
    }

    private static string? SiteHostOf(Page page) {
        if ((page.Live.Url ?? page.DocumentAddress) is not { } address) return null;
        if (!Uri.TryCreate(address, UriKind.Absolute, out var uri)) return null;
        string host = uri.DnsSafeHost.Trim().ToLowerInvariant();
        return host.Length is > 0 and <= SiteOrigin.MaximumDnsHostLength ? host : null;
    }

    private static SiteOrigin? WebOriginOf(string address) =>
        new WebAddress(address).Origin is { IsValid: true } origin && WebScheme.Named(origin.Scheme) is not null
            ? origin
            : null;

    #endregion
}
