using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

/// Closing asks each page it would close whether it may go, one at a time: the
/// first that asks to stay ends it not allowed, a page that goes has nothing to
/// ask, a page that shows another document after agreeing voids the answer, a
/// window asks only the pages that go with it, and quitting with downloads in
/// progress asks the person.
public sealed partial class BrowserContractsTests {
    [Fact]
    public void ClosingAsksEachPageInTurnAndTheFirstThatStaysEndsItNotAllowed() {
        var (app, engine, binding, page, workspace, window, space, _) = LivePage();
        using var disposal = app;
        var other = Guid.NewGuid();
        app.Send(new OpenPage(other, workspace, space, null, window));
        app.Report(engine, new PageCreated(other));
        app.Drain();

        var request = Guid.NewGuid();
        Assert.Empty(app.Send(new PrepareToClosePages(request, [page, other])));
        Assert.Equal(new CheckBeforeUnload(page), binding.Commands[^1]);
        Assert.Equal(new ClosePreparationUnderway(request), Refusal(app, new PrepareToQuit(Guid.NewGuid())));

        app.Report(engine, new BeforeUnloadAnswered(page, Proceeds: true));
        Assert.Equal(new CheckBeforeUnload(other), binding.Commands[^1]);
        app.Report(engine, new BeforeUnloadAnswered(other, Proceeds: false));
        Assert.Equal([new CloseReady(request, Allowed: false)], app.Drain());
    }

    [Fact]
    public void APageThatReturnsWhileClosingNeedsItsOwnBeforeUnloadAnswer() {
        var (app, engine, binding, page, workspace, window, space, _) = LivePage();
        using var disposal = app;
        var (opening, last) = (Guid.NewGuid(), Guid.NewGuid());
        app.Send(new OpenPage(opening, workspace, space, null, window));
        app.Send(new OpenPage(last, workspace, space, null, window));
        app.Report(engine, new PageCreated(last));
        app.Drain();

        var request = Guid.NewGuid();
        app.Send(new PrepareToClosePages(request, [page, opening, last]));
        app.Report(engine, new BeforeUnloadAnswered(page, Proceeds: true));
        Assert.Equal(new CheckBeforeUnload(last), binding.Commands[^1]);
        app.Report(engine, new PageCreated(opening));
        app.Report(engine, new BeforeUnloadAnswered(last, Proceeds: true));
        Assert.Contains(new CloseReady(request, Allowed: false), app.Drain());
    }

    [Fact]
    public void ARendererExitEndsTheQuitWaitingForThatDocument() {
        var (app, engine, _, page, _, window, _, _) = LivePage();
        using var disposal = app;
        app.Send(new PrepareToQuit(window));
        app.Report(engine, new PageCrashed(page, "renderer", 1));
        Assert.Contains(new CloseReady(window, Allowed: false), app.Drain());
        app.Report(engine, new BeforeUnloadAnswered(page, Proceeds: true));
        Assert.Empty(app.Drain());
    }

    [Fact]
    public void PuttingAwayASharedPageKeepsItUntilTheLastShowingWindowPutsItAway() {
        var fixture = SavedSession();
        var (app, engine, binding, workspace, first) = PageHost(fixture.Document["session"]!, platform: DevicePlatform.Windows);
        using var disposal = app;
        var (second, tab, page) = (Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid());
        app.Send(new OpenTab(workspace, first, fixture.Space, tab, new TabContent("https://saved.example/", null, null),
            TabPlacement.Saved, AfterTabId: null, Shows: true, PlacesAsNewTab: false, SavesInSavedFolder: false));
        app.Send(new OpenWindow(second, workspace, Saved: false, null, fixture.Space, [new ShownTab(fixture.Space, tab)],
            RestoresTabs: true));
        app.Send(new OpenPage(page, workspace, fixture.Space, tab, first));
        app.Report(engine, new PageCreated(page));
        app.Drain();

        Assert.DoesNotContain(new PageRemoved(page), app.Send(new PutAwayTabs(workspace, first, fixture.Space, [tab])));
        Assert.NotNull(app.Pages.Hosted(page));

        Assert.Contains(new PageRemoved(page), app.Send(new PutAwayTabs(workspace, second, fixture.Space, [tab])));
        Assert.Equal(page, Assert.IsType<ClosePage>(binding.Commands[^1]).PageId);
    }

    [Fact]
    public void CancelingAWindowQuitDoesNotLetAnOldEngineReplyApproveTheNextQuit() {
        var (app, engine, _, page, _, window, _, _) = LivePage();
        using var disposal = app;
        app.Send(new PrepareToQuit(window));
        Assert.Equal([new CloseReady(window, Allowed: false)], app.Send(new CancelQuitPreparation(window)));
        Assert.Equal(new ClosePreparationUnderway(window), Refusal(app, new PrepareToQuit(window)));
        app.Report(engine, new BeforeUnloadAnswered(page, Proceeds: true));
        Assert.Empty(app.Drain());

        app.Send(new PrepareToQuit(window));
        app.Report(engine, new BeforeUnloadAnswered(page, Proceeds: true));
        Assert.Equal([new CloseReady(window, Allowed: true)], app.Drain());
    }

    /// Where questions are answered only through windows, as on Windows,
    /// whether to quit with downloads in progress is the device's question:
    /// a bare answer is refused, and any open window answers it.
    [Fact]
    public void AWindowAnswersWhetherToQuitWithDownloadsWhereOnlyWindowsAnswer() {
        var fixture = SavedSession();
        using var app = new CrestApp(new AppConfiguration(null, DevicePlatform.Windows));
        var binding = new RecordingEngine();
        var engine = app.RegisterEngine(new EngineRegistration(EngineKind.Chromium, EngineCapability.All, IsDefault: true), binding.Run);
        var workspace = TestWorkspaces.Open(app, fixture.Document["session"]!);
        var window = Guid.NewGuid();
        app.Send(new OpenWindow(window, workspace, Saved: false, null, null, [], RestoresTabs: true));
        var page = Guid.NewGuid();
        app.Send(new OpenPage(page, workspace, fixture.Space, fixture.Tab, window));
        app.Report(engine, new PageCreated(page));
        app.Report(engine, new EngineDownloadChanged(Transfer(ProfileOf(app, workspace, fixture.Space), page,
            EngineDownloadState.Downloading)));
        app.Drain();

        var request = Guid.NewGuid();
        app.Send(new PrepareToQuit(request));
        app.Report(engine, new BeforeUnloadAnswered(page, Proceeds: true));
        var asked = Assert.Single(app.Drain().OfType<QuitWithDownloadsAsked>());

        Assert.Equal(new PromptAnswerNeedsWindow(asked.PromptId),
            Refusal(app, new AnswerQuitWithDownloads(asked.PromptId, Quits: false)));
        var answered = app.Send(new AnswerWindowPrompt(window, new AnswerQuitWithDownloads(asked.PromptId, Quits: false)));
        Assert.Contains(new CloseReady(request, Allowed: false), answered);
    }

    [Fact]
    public void TabCloseAndClearWaitForPermissionAndOfferUndoOnlyAfterClearing() {
        var fixture = SavedSession();
        using var app = new CrestApp(new AppConfiguration(null, DevicePlatform.Windows));
        var binding = new RecordingEngine();
        var engine = app.RegisterEngine(new EngineRegistration(EngineKind.Chromium, EngineCapability.All, IsDefault: true), binding.Run);
        var workspace = TestWorkspaces.Open(app, fixture.Document["session"]!);
        var window = Guid.NewGuid();
        app.Send(new OpenWindow(window, workspace, Saved: false, null, null, [], RestoresTabs: true));
        var tab = Guid.NewGuid();
        var page = Guid.NewGuid();
        app.Send(new OpenTab(workspace, window, fixture.Space, tab, new TabContent("https://example.test/", null, null),
            TabPlacement.Current, AfterTabId: null, Shows: true, PlacesAsNewTab: false, SavesInSavedFolder: false));
        app.Send(new OpenPage(page, workspace, fixture.Space, tab, window));
        app.Report(engine, new PageCreated(page));
        app.Drain();

        app.Send(new CloseTab(workspace, window, fixture.Space, tab));
        Assert.Equal(new CheckBeforeUnload(page), binding.Commands[^1]);
        app.Report(engine, new BeforeUnloadAnswered(page, Proceeds: false));
        app.Drain();
        Assert.Contains(app.Workspace(workspace).Current.KnownSpace(fixture.Space).Tabs, item => item.Id == tab);

        app.Send(new CloseTabs(workspace, window, fixture.Space, new TabSelection([tab], [], [tab])));
        Assert.Equal(new CheckBeforeUnload(page), binding.Commands[^1]);
        app.Report(engine, new BeforeUnloadAnswered(page, Proceeds: false));
        app.Drain();
        Assert.Contains(app.Workspace(workspace).Current.KnownSpace(fixture.Space).Tabs, item => item.Id == tab);

        var clear = Guid.NewGuid();
        Assert.Empty(PlatformActionsIn(app.Send(new ClearCurrentTabs(workspace, window, fixture.Space, clear))));
        Assert.Equal(new CheckBeforeUnload(page), binding.Commands[^1]);
        app.Report(engine, new BeforeUnloadAnswered(page, Proceeds: true));
        Assert.Contains(new OfferClearUndo(fixture.Space, clear), PlatformActionsIn(app.Drain()));
        Assert.DoesNotContain(app.Workspace(workspace).Current.KnownSpace(fixture.Space).Tabs, item => item.Id == tab);
    }

    [Fact]
    public void ClosingAWindowAsksOnlyThePagesThatGoWithIt() {
        var session = TwoSpaceSession();
        var (app, engine, binding, workspace, window) = PageHost(session);
        using var disposal = app;
        var (space, lent) = (session["spaces"]![0]!, session["spaces"]![1]!);
        Guid Live(Guid owner, Guid spaceId, Guid? tabId, Guid host) {
            var page = Guid.NewGuid();
            app.Send(new OpenPage(page, owner, spaceId, tabId, host));
            app.Report(engine, new PageCreated(page));
            return page;
        }
        Live(workspace, SpaceId(space), TabId(space, 0), window);
        // A torn-off tab's window borrows its Space, and the private window
        // keeps a workspace of its own.
        var borrowed = TestWorkspaces.Borrow(app, workspace, lent);
        var borrowedWindow = Guid.NewGuid();
        app.Send(new OpenWindow(borrowedWindow, borrowed, Saved: false, null, null, [], RestoresTabs: true));
        var borrowedPage = Live(borrowed, SpaceId(lent), null, borrowedWindow);
        var privateWorkspace = TestWorkspaces.Opened(app.Send(new OpenWorkspace(WorkspaceKind.Private, Seed: null)));
        var privateWindow = Guid.NewGuid();
        app.Send(new OpenWindow(privateWindow, privateWorkspace, Saved: false, null, null, [], RestoresTabs: true));
        var privatePage = Live(privateWorkspace, app.Workspace(privateWorkspace).Current.Spaces.Single().Id, null, privateWindow);
        app.Drain();

        // The borrowed window's page goes with it, so it is asked.
        var torn = Guid.NewGuid();
        Assert.Empty(app.Send(new PrepareToCloseWindows(torn, [borrowedWindow])));
        Assert.Equal(new CheckBeforeUnload(borrowedPage), binding.Commands[^1]);

        // The workspace's other windows keep an ordinary window's pages, so it
        // asks none and is ready at once, even while another close waits.
        int asked = binding.Commands.Count;
        var ordinary = Guid.NewGuid();
        Assert.Equal([new CloseReady(ordinary, Allowed: true)], app.Send(new PrepareToCloseWindows(ordinary, [window])));
        Assert.Equal(asked, binding.Commands.Count);
        app.Report(engine, new BeforeUnloadAnswered(borrowedPage, Proceeds: true));
        Assert.Equal([new CloseReady(torn, Allowed: true)], app.Drain());

        // The private window's pages go with it, as does every other page of
        // its workspace, whichever window hosts it, and one may keep it open.
        var privateQuick = Live(privateWorkspace, app.Workspace(privateWorkspace).Current.Spaces.Single().Id, null, window);
        app.Drain();
        var closingPrivate = Guid.NewGuid();
        app.Send(new PrepareToCloseWindows(closingPrivate, [privateWindow]));
        Assert.Equal(new CheckBeforeUnload(privatePage), binding.Commands[^1]);
        app.Report(engine, new BeforeUnloadAnswered(privatePage, Proceeds: true));
        Assert.Equal(new CheckBeforeUnload(privateQuick), binding.Commands[^1]);
        app.Report(engine, new BeforeUnloadAnswered(privateQuick, Proceeds: false));
        Assert.Equal([new CloseReady(closingPrivate, Allowed: false)], app.Drain());
    }
}
