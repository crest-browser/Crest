using CrestCore.Contracts;

namespace CrestCore.Application;

/// Where a command acts: the window and page a context names, the workspace
/// they belong to, and the Space, tab and page the window shows. It says what
/// can run there, which a menu reads to draw its rows and a turn asks again
/// before it runs one.
internal sealed class CommandPlace {
    #region Variables

    internal CrestApp App { get; }

    /// The window, page and reading direction the platform named.
    internal CommandContext Context { get; }

    /// The window the context names, while it is open.
    internal Window? Window { get; }
    internal NativeSessionAuthority? Workspace { get; }
    internal Guid WorkspaceId => Workspace?.WorkspaceId ?? Guid.Empty;
    internal SpaceState? ShownSpace { get; }
    internal TabState? ShownTab { get; }

    /// The page a command about one page acts on: the one the context names,
    /// a Peek's included, else the shown tab's.
    internal CommandPage? CommandPage { get; }
    internal Guid? CommandPageId => CommandPage?.Id ?? Context.PageId;

    /// The page the shown tab holds. A Peek has no tab, so page-wide controls
    /// such as Reader, translation, the inspector and content blocking still
    /// act on the tab's page underneath it.
    internal CommandPage? ShownPage { get; }

    /// What the window can say about its commands, while it is open.
    private readonly WindowCommandFacts? windowFacts;

    internal InterfaceLayoutDirection LayoutDirection => Context.LayoutDirection;
    internal bool IsPrivate => Workspace?.IsPrivateBrowsing == true;
    internal bool IsShownSpaceLocked => Workspace is not null && ShownSpace is not null && Workspace.IsLocked(ShownSpace);

    #endregion

    #region Constructors

    /// The place `context` names in `app` as it stands. The caller holds the
    /// app's lock.
    internal CommandPlace(CrestApp app, CommandContext context) {
        App = app;
        Context = context;
        Window = context.WindowId is { } windowId ? app.Device.OpenWindow(windowId) : null;
        var named = context.PageId is { } pageId ? app.Pages.Hosted(pageId) : null;
        Workspace = (Window?.WorkspaceId ?? named?.WorkspaceId) is { } workspaceId ? app.Device.Attached(workspaceId) : null;
        if (Window is not null && Workspace is not null) {
            var session = Workspace.Current;
            Guid spaceId;
            Guid? tabId;
            lock (app.Device.Gate) {
                spaceId = Window.ShownSpaceId;
                tabId = Window.Tab(spaceId);
                windowFacts = Window.CommandFacts(session, Workspace.IsPrivateBrowsing);
            }
            ShownSpace = Device.Available(session, spaceId);
            ShownTab = tabId is { } shownId ? ShownSpace?.Tabs.FirstOrDefault(tab => tab.Id == shownId) : null;
        } else if (named is not null && Workspace is not null) {
            ShownSpace = Device.Available(Workspace.Current, named.SpaceId);
        }
        var tabPage = Window is not null && ShownTab is not null
            ? app.Pages.PageShowing(WorkspaceId, Window.Id, ShownTab.Id)
            : null;
        var page = named ?? tabPage;
        var shown = named is { TabId: not null } ? named : tabPage ?? named;
        CommandPage = page is not null ? new(page, context.PageFacts) : null;
        ShownPage = ReferenceEquals(shown, page) ? CommandPage : shown is not null ? new(shown, context.PageFacts) : null;
    }

    #endregion

    #region Actions - Availability

    /// Whether the window and page as they stand allow `command` to run.
    internal bool Allows(BrowserCommand command) {
        if (CommandPage is { TabId: null } && command.ActsOnPage) {
            var transientFacts = new WindowCommandFacts(
                ShowsSpace: ShownSpace is not null,
                IsPrivate: IsPrivate,
                ShownTab: null,
                HasArchivedTabs: ShownSpace?.ArchivedTabs.Count > 0,
                HasSplitCandidate: false,
                CardCount: 0,
                HasOpenFolder: false);
            var pageFacts = Context.PageFacts ?? new CommandPageFacts(HasDocument: CommandPage.DocumentAddress is not null);
            return command.IsAvailable(transientFacts, pageFacts);
        }
        return windowFacts is not null ? command.IsAvailable(windowFacts, Context.PageFacts) : command.RunsWithoutWindow;
    }

    /// Whether `action` can run: the page's own engine offers it, and the
    /// window and page allow it.
    internal bool Allows(SiteControlAction action) =>
        CommandPage is { } page && !page.Page.SiteControlShowsError
        && action.IsOffered(App.Device.Platform, page.Supports)
        && (action.Command is { } command ? Allows(command) : action.IsAvailable(this));

    /// What `predicate` reads from the facts the platform gave about its
    /// page, or `defaultWhenAbsent` when it gave none.
    internal bool PageAllows(Func<CommandPageFacts, bool> predicate, bool defaultWhenAbsent = true) =>
        Context.PageFacts is { } facts ? predicate(facts) : defaultWhenAbsent;

    /// Whether the shown page's engine supports `capability`, or the default
    /// engine where no page is shown.
    internal bool SupportsEngineCapability(EngineCapability capability) =>
        ShownPage?.Supports(capability) ?? App.Engines.Default?.Supports(capability) == true;

    #endregion
}
