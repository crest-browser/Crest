using CrestCore.Application;
using CrestCore.Contracts;
using CrestCore.Domain;

using Xunit;

namespace CrestCore.Tests;

public sealed partial class BrowserContractsTests {
    /// The only origin whose capture may share another tab, and a capture of
    /// it by default.
    private static readonly SiteOrigin Meet = new("https", "meet.google.com", 443);

    private static TabSharingSessionFact Capture(Guid id, Guid capturer, Guid? source, bool canSwitch = true,
        TabSharingAttempt? pending = null, SiteOrigin? origin = null) => new(id, capturer, source, canSwitch, pending,
        origin ?? Meet, "request-document");

    private static Guid AnotherLivePage(CrestApp app, Engine engine, Guid workspace, Guid space, Guid window) {
        var page = Guid.NewGuid();
        app.Send(new OpenPage(page, workspace, space, TabId: null, window));
        app.Report(engine, new PageCreated(page));
        app.Drain();
        return page;
    }

    [Fact]
    public void ASessionKeepsItsConfirmedSourceUntilTheReplacementStartsAndRejectsOldSnapshots() {
        var (app, engine, _, capturer, workspace, window, space, _) = LivePage();
        using var disposal = app;
        var destination = AnotherLivePage(app, engine, workspace, space, window);
        var sessionId = Guid.NewGuid();
        var attemptId = Guid.NewGuid();

        app.Report(engine, new TabSharingSessionsReported(capturer, 1, [Capture(sessionId, capturer, capturer)]));
        var started = Assert.Single(Assert.IsType<PageChanged>(Assert.Single(app.Drain())).Page.Live.TabSharingSessions);
        Assert.Equal(1, started.Revision);
        Assert.Equal(capturer, started.SourcePageId);

        app.Report(engine, new TabSharingSessionsReported(capturer, 1, []));
        Assert.Empty(app.Drain());

        app.Report(engine, new TabSharingSessionsReported(capturer, 2,
            [Capture(sessionId, capturer, capturer, canSwitch: false,
                new TabSharingAttempt(attemptId, destination))]));
        var pending = Assert.Single(Assert.IsType<PageChanged>(Assert.Single(app.Drain())).Page.Live.TabSharingSessions);
        Assert.Equal(capturer, pending.SourcePageId);
        Assert.Equal(destination, pending.PendingSwitch?.DestinationPageId);
        Assert.Equal(2, pending.Revision);

        app.Report(engine, new TabSharingSessionsReported(capturer, 3,
            [Capture(sessionId, capturer, capturer)]));
        var rejected = Assert.Single(Assert.IsType<PageChanged>(Assert.Single(app.Drain())).Page.Live.TabSharingSessions);
        Assert.Equal(capturer, rejected.SourcePageId);
        Assert.Null(rejected.PendingSwitch);
        Assert.Equal(3, rejected.Revision);

        app.Report(engine, new TabSharingSessionsReported(capturer, 4, [Capture(sessionId, capturer, destination)]));
        var confirmed = Assert.Single(Assert.IsType<PageChanged>(Assert.Single(app.Drain())).Page.Live.TabSharingSessions);
        Assert.Equal(sessionId, confirmed.Id);
        Assert.Equal(destination, confirmed.SourcePageId);
        Assert.Null(confirmed.PendingSwitch);
        Assert.Equal(4, confirmed.Revision);

        app.Report(engine, new TabSharingSessionsReported(capturer, 5, []));
        Assert.Empty(Assert.IsType<PageChanged>(Assert.Single(app.Drain())).Page.Live.TabSharingSessions);
        app.Report(engine, new TabSharingSessionsReported(capturer, 4, [Capture(sessionId, capturer, capturer)]));
        Assert.Empty(app.Drain());
    }

    [Fact]
    public void EndingOneCapturePreservesOtherCapturesAndOrdinaryPageReportsPreserveSessions() {
        var (app, engine, _, capturer, _, _, _, _) = LivePage();
        using var disposal = app;
        var first = Guid.NewGuid();
        var second = Guid.NewGuid();
        var source = capturer;

        app.Report(engine, new TabSharingSessionsReported(capturer, 1,
            [Capture(first, capturer, source), Capture(second, capturer, source)]));
        Assert.Equal(2, Assert.Single(app.Drain().OfType<PageChanged>()).Page.Live.TabSharingSessions.Count);

        app.Report(engine, new PageStateChanged(capturer, Showing("https://meet.example/", "Meet")));
        var ordinaryReport = Assert.Single(app.Drain().OfType<PageChanged>()).Page.Live.TabSharingSessions;
        Assert.Equal(2, ordinaryReport.Count);

        app.Report(engine, new TabSharingSessionsReported(capturer, 2, [Capture(second, capturer, source)]));
        var remaining = Assert.Single(Assert.IsType<PageChanged>(Assert.Single(app.Drain())).Page.Live.TabSharingSessions);
        Assert.Equal(second, remaining.Id);
        Assert.Equal(1, remaining.Revision);
    }

    [Fact]
    public void AnInvalidCompleteReportCannotPartiallyReplaceSessionsOrAdvanceItsWatermark() {
        var (app, engine, _, capturer, workspace, window, space, _) = LivePage();
        using var disposal = app;
        var destination = AnotherLivePage(app, engine, workspace, space, window);
        var sessionId = Guid.NewGuid();

        app.Report(engine, new TabSharingSessionsReported(capturer, 1,
            [Capture(sessionId, capturer, capturer)]));
        Assert.Single(Assert.IsType<PageChanged>(Assert.Single(app.Drain())).Page.Live.TabSharingSessions);

        app.Report(engine, new TabSharingSessionsReported(capturer, 2,
            [Capture(sessionId, capturer, destination), Capture(Guid.NewGuid(), Guid.NewGuid(), capturer)]));
        Assert.Empty(app.Drain());

        app.Report(engine, new TabSharingSessionsReported(capturer, 2,
            [Capture(sessionId, capturer, destination)]));
        var accepted = Assert.Single(Assert.IsType<PageChanged>(Assert.Single(app.Drain())).Page.Live.TabSharingSessions);
        Assert.Equal(destination, accepted.SourcePageId);
        Assert.Equal(2, accepted.Revision);
    }

    [Fact]
    public void PageAndEngineTeardownClearCapturesAndInvalidatePageReferences() {
        var (app, engine, _, capturer, workspace, window, space, _) = LivePage();
        using var disposal = app;
        var source = AnotherLivePage(app, engine, workspace, space, window);
        var destination = AnotherLivePage(app, engine, workspace, space, window);
        var sessionId = Guid.NewGuid();
        var attemptId = Guid.NewGuid();
        app.Report(engine, new TabSharingSessionsReported(capturer, 1,
            [Capture(sessionId, capturer, source, canSwitch: false,
                pending: new TabSharingAttempt(attemptId, destination))]));
        app.Drain();

        var sourceRemoval = app.Send(new ReleasePage(source, KeepsState: false));
        var afterSourceRemoval = Assert.Single(sourceRemoval.OfType<PageChanged>()).Page.Live.TabSharingSessions;
        var surviving = Assert.Single(afterSourceRemoval);
        Assert.Null(surviving.SourcePageId);
        Assert.Equal(2, surviving.Revision);
        Assert.Equal(destination, surviving.PendingSwitch?.DestinationPageId);

        var destinationRemoval = app.Send(new ReleasePage(destination, KeepsState: false));
        var afterDestinationRemoval = Assert.Single(destinationRemoval.OfType<PageChanged>()).Page.Live.TabSharingSessions;
        surviving = Assert.Single(afterDestinationRemoval);
        Assert.Equal(attemptId, surviving.PendingSwitch?.Id);
        Assert.Null(surviving.PendingSwitch?.DestinationPageId);
        Assert.Equal(3, surviving.Revision);

        app.Report(engine, new NavigationCommitted(capturer, "https://meet.example/next", SameDocument: false));
        var afterDocumentChange = Assert.Single(app.Drain().OfType<PageChanged>()).Page.Live.TabSharingSessions;
        Assert.Empty(afterDocumentChange);
        app.Report(engine, new TabSharingSessionsReported(capturer, 1, [Capture(sessionId, capturer, capturer)]));
        Assert.Empty(app.Drain());

        app.Report(engine, new TabSharingSessionsReported(capturer, 2, [Capture(sessionId, capturer, capturer)]));
        app.Drain();
        app.UnregisterEngine(engine);
        Assert.Empty(Assert.Single(app.Drain().OfType<PageChanged>()).Page.Live.TabSharingSessions);
        app.Report(engine, new TabSharingSessionsReported(capturer, 3, [Capture(sessionId, capturer, capturer)]));
        Assert.Empty(app.Drain());
    }

    [Fact]
    public void ASwitchRequestReachesTheEngineAndTheCaptureKeepsItsSourceUntilTheEngineReportsTheNewOne() {
        var (app, engine, binding, capturer, workspace, window, space, _) = LivePage();
        using var disposal = app;
        var source = AnotherLivePage(app, engine, workspace, space, window);
        var destination = AnotherLivePage(app, engine, workspace, space, window);
        var sessionId = Guid.NewGuid();
        app.Report(engine, new TabSharingSessionsReported(capturer, 1, [Capture(sessionId, capturer, source)]));
        app.Drain();

        // The request publishes nothing: the capture still shares the tab the
        // engine confirmed, and only the engine's report moves it.
        int issued = binding.Commands.Count;
        Assert.Empty(app.Send(new SwitchSharedTab(capturer, sessionId, 1, destination, window)));
        Assert.Equal([new SwitchSharedTabSource(capturer, sessionId, destination)], binding.Commands.Skip(issued));

        // One request waits for the engine's report at a time.
        Assert.Equal(new TabSharingChangePending(capturer, sessionId),
            Refusal(app, new SwitchSharedTab(capturer, sessionId, 1, destination, window)));
        Assert.Equal(issued + 1, binding.Commands.Count);

        // The confirmed change advances the revision, and the request after it
        // goes again from what the engine reported.
        app.Report(engine, new TabSharingSessionsReported(capturer, 2, [Capture(sessionId, capturer, destination)]));
        var confirmed = Assert.Single(Assert.Single(app.Drain().OfType<PageChanged>()).Page.Live.TabSharingSessions);
        Assert.Equal(destination, confirmed.SourcePageId);
        Assert.Equal(2, confirmed.Revision);
        Assert.Empty(app.Send(new SwitchSharedTab(capturer, sessionId, 2, source, window)));
        Assert.Equal(new SwitchSharedTabSource(capturer, sessionId, source), binding.Commands[^1]);

        // A report that changes nothing still ends the request the engine was
        // asked for, so the person may ask again from the same revision.
        app.Report(engine, new TabSharingSessionsReported(capturer, 3, [Capture(sessionId, capturer, destination)]));
        app.Drain();
        Assert.Empty(app.Send(new SwitchSharedTab(capturer, sessionId, 2, source, window)));
        Assert.Equal(new SwitchSharedTabSource(capturer, sessionId, source), binding.Commands[^1]);
    }

    [Theory]
    [InlineData("http", "meet.google.com", 443)]
    [InlineData("https", "meet.google.com.evil.test", 443)]
    [InlineData("https", "meet.google.com", 8443)]
    [InlineData("https", "meet.example", 443)]
    public void OnlyTheOriginMeetValidatesMayShareAnotherTab(string scheme, string host, int port) {
        var (app, engine, binding, capturer, workspace, window, space, _) = LivePage();
        using var disposal = app;
        var source = AnotherLivePage(app, engine, workspace, space, window);
        var destination = AnotherLivePage(app, engine, workspace, space, window);
        var sessionId = Guid.NewGuid();
        app.Report(engine, new TabSharingSessionsReported(capturer, 1,
            [Capture(sessionId, capturer, source, origin: new SiteOrigin(scheme, host, port))]));
        app.Drain();

        int issued = binding.Commands.Count;
        Assert.Equal(new TabSharingNotByMeet(capturer),
            Refusal(app, new SwitchSharedTab(capturer, sessionId, 1, destination, window)));
        Assert.Equal(issued, binding.Commands.Count);
    }

    [Fact]
    public void AStaleFixedOrPendingCaptureRefusesTheSwitchAndNamesWhy() {
        var (app, engine, binding, capturer, workspace, window, space, _) = LivePage();
        using var disposal = app;
        var source = AnotherLivePage(app, engine, workspace, space, window);
        var destination = AnotherLivePage(app, engine, workspace, space, window);
        var sessionId = Guid.NewGuid();
        app.Report(engine, new TabSharingSessionsReported(capturer, 1, [Capture(sessionId, capturer, source)]));
        app.Drain();
        int issued = binding.Commands.Count;

        var strangerSession = Guid.NewGuid();
        var strangerPage = Guid.NewGuid();
        Assert.Equal(new StaleTabSharingSession(capturer, sessionId, 0, 1),
            Refusal(app, new SwitchSharedTab(capturer, sessionId, 0, destination, window)));
        Assert.Equal(new UnknownTabSharingSession(capturer, strangerSession),
            Refusal(app, new SwitchSharedTab(capturer, strangerSession, 1, destination, window)));
        Assert.Equal(new UnknownTabSharingSession(strangerPage, sessionId),
            Refusal(app, new SwitchSharedTab(strangerPage, sessionId, 1, destination, window)));

        app.Report(engine, new TabSharingSessionsReported(capturer, 2,
            [Capture(sessionId, capturer, source, canSwitch: false)]));
        app.Drain();
        Assert.Equal(new TabSharingSourceFixed(capturer, sessionId),
            Refusal(app, new SwitchSharedTab(capturer, sessionId, 2, destination, window)));

        app.Report(engine, new TabSharingSessionsReported(capturer, 3,
            [Capture(sessionId, capturer, source, canSwitch: false, pending: new TabSharingAttempt(Guid.NewGuid(), destination))]));
        app.Drain();
        Assert.Equal(new TabSharingChangePending(capturer, sessionId),
            Refusal(app, new SwitchSharedTab(capturer, sessionId, 3, destination, window)));
        Assert.Equal(issued, binding.Commands.Count);
    }

    [Fact]
    public void ADestinationMustBeAnotherLivePageOfTheCapturersSpaceThatAWindowShows() {
        var (app, engine, binding, capturer, workspace, window, space, _) = LivePage();
        using var disposal = app;
        var source = AnotherLivePage(app, engine, workspace, space, window);
        var sessionId = Guid.NewGuid();
        app.Report(engine, new TabSharingSessionsReported(capturer, 1, [Capture(sessionId, capturer, source)]));
        app.Drain();

        // The capture itself and the tab it already shares are no destination.
        Assert.Equal(new TabSharingDestinationIsShared(capturer),
            Refusal(app, new SwitchSharedTab(capturer, sessionId, 1, capturer, window)));
        Assert.Equal(new TabSharingDestinationIsShared(source),
            Refusal(app, new SwitchSharedTab(capturer, sessionId, 1, source, window)));

        // Neither is a page that closed, nor one no window shows.
        var closed = AnotherLivePage(app, engine, workspace, space, window);
        app.Send(new ReleasePage(closed, KeepsState: false));
        Assert.Equal(new TabSharingDestinationUnavailable(closed),
            Refusal(app, new SwitchSharedTab(capturer, sessionId, 1, closed, window)));
        var hiddenTab = Guid.NewGuid();
        var hidden = Guid.NewGuid();
        app.Send(new OpenTab(workspace, window, space, hiddenTab, new TabContent("https://example.com/hidden", null, "Hidden"),
            TabPlacement.Current, AfterTabId: null, Shows: false));
        app.Send(new OpenPage(hidden, workspace, space, hiddenTab, window));
        app.Report(engine, new PageCreated(hidden));
        app.Drain();
        Assert.Equal(new TabSharingDestinationUnavailable(hidden),
            Refusal(app, new SwitchSharedTab(capturer, sessionId, 1, hidden, window)));

        // A Sub-Space of the same profile is another Space, so the capture
        // cannot reach its pages, and neither can another engine's page.
        var subSpace = Guid.NewGuid();
        app.Send(new AddSubSpace(workspace, window, subSpace, space));
        var sibling = AnotherLivePage(app, engine, workspace, subSpace, window);
        Assert.Equal(new TabSharingDestinationOutsideSpace(sibling, space),
            Refusal(app, new SwitchSharedTab(capturer, sessionId, 1, sibling, window)));
        var chromiumBinding = new RecordingEngine();
        var chromium = app.RegisterEngine(new EngineRegistration(EngineKind.Chromium,
            [.. EngineCapability.Required, EngineCapability.Reader], IsDefault: false), chromiumBinding.Run);
        var moved = AnotherLivePage(app, engine, workspace, space, window);
        app.Send(new RehostPage(moved, EngineKind.Chromium));
        app.Report(engine, new BeforeUnloadAnswered(moved, Proceeds: true));
        app.Report(chromium, new PageCreated(moved));
        app.Drain();
        Assert.Equal(new TabSharingDestinationUnavailable(moved),
            Refusal(app, new SwitchSharedTab(capturer, sessionId, 1, moved, window)));
        Assert.Empty(binding.Commands.OfType<SwitchSharedTabSource>());
    }

    [Fact]
    public void ALockedSpaceRefusesTheSwitchUntilAGrantUnlocksIt() {
        var (app, engine, binding, capturer, workspace, window, space, _) = LivePage();
        using var disposal = app;
        var source = AnotherLivePage(app, engine, workspace, space, window);
        var destination = AnotherLivePage(app, engine, workspace, space, window);
        var sessionId = Guid.NewGuid();
        app.Report(engine, new TabSharingSessionsReported(capturer, 1, [Capture(sessionId, capturer, source)]));
        app.Drain();
        app.Send(new SetSpaceAccess(workspace, space, SpaceAccessPolicy.DeviceOwnerAuthentication));
        app.Send(new LockSpace(space));

        int issued = binding.Commands.Count;
        Assert.Equal(new SpaceLocked(space), Refusal(app, new SwitchSharedTab(capturer, sessionId, 1, destination, window)));
        Assert.Equal(issued, binding.Commands.Count);

        Unlock(app.Send, workspace, space);
        Assert.Empty(app.Send(new SwitchSharedTab(capturer, sessionId, 1, destination, window)));
        Assert.Equal(new SwitchSharedTabSource(capturer, sessionId, destination), binding.Commands[^1]);
    }

    [Fact]
    public void MoreThanOneMeetCaptureInASpaceRefusesToChooseAndEachSpaceDecidesOnItsOwn() {
        var (app, engine, binding, capturer, workspace, window, space, _) = LivePage();
        using var disposal = app;
        var source = AnotherLivePage(app, engine, workspace, space, window);
        var destination = AnotherLivePage(app, engine, workspace, space, window);
        var otherCapturer = AnotherLivePage(app, engine, workspace, space, window);
        var sessionId = Guid.NewGuid();
        app.Report(engine, new TabSharingSessionsReported(capturer, 1, [Capture(sessionId, capturer, source)]));
        app.Report(engine, new TabSharingSessionsReported(otherCapturer, 1, [Capture(Guid.NewGuid(), otherCapturer, source)]));
        app.Drain();

        int issued = binding.Commands.Count;
        Assert.Equal(new AmbiguousTabSharingSessions(space),
            Refusal(app, new SwitchSharedTab(capturer, sessionId, 1, destination, window)));
        Assert.Equal(issued, binding.Commands.Count);

        // A Sub-Space's own capture is the only one in its Space, so it may
        // switch, while the primary Space still holds two.
        var subSpace = Guid.NewGuid();
        app.Send(new AddSubSpace(workspace, window, subSpace, space));
        var childCapturer = AnotherLivePage(app, engine, workspace, subSpace, window);
        var childSource = AnotherLivePage(app, engine, workspace, subSpace, window);
        var childDestination = AnotherLivePage(app, engine, workspace, subSpace, window);
        var childSession = Guid.NewGuid();
        app.Report(engine, new TabSharingSessionsReported(childCapturer, 1, [Capture(childSession, childCapturer, childSource)]));
        app.Drain();

        Assert.Empty(app.Send(new SwitchSharedTab(childCapturer, childSession, 1, childDestination, window)));
        Assert.Equal(new SwitchSharedTabSource(childCapturer, childSession, childDestination), binding.Commands[^1]);
        Assert.Equal(new AmbiguousTabSharingSessions(space),
            Refusal(app, new SwitchSharedTab(capturer, sessionId, 1, destination, window)));
    }

    [Fact]
    public void ASpaceOffersTheOneCaptureItMaySwitchWithThePagesItMayShareInstead() {
        var (app, engine, _, capturer, workspace, window, space, _) = LivePage();
        using var disposal = app;
        Assert.Null(app.Query(new CanSwitchSharedTab(workspace, space)).SessionId);

        var source = AnotherLivePage(app, engine, workspace, space, window);
        var first = AnotherLivePage(app, engine, workspace, space, window);
        var second = AnotherLivePage(app, engine, workspace, space, window);
        var sessionId = Guid.NewGuid();
        app.Report(engine, new TabSharingSessionsReported(capturer, 1, [Capture(sessionId, capturer, source)]));
        app.Drain();

        var options = app.Query(new CanSwitchSharedTab(workspace, space));
        Assert.Equal((capturer, sessionId, 1L), (options.CapturingPageId, options.SessionId, options.Revision));
        Assert.Equal(new[] { first, second }.OrderBy(id => id), options.Destinations);

        // A capture that cannot switch, and a second one in the Space, offer none.
        app.Report(engine, new TabSharingSessionsReported(capturer, 2, [Capture(sessionId, capturer, source, canSwitch: false)]));
        app.Drain();
        Assert.Null(app.Query(new CanSwitchSharedTab(workspace, space)).SessionId);
    }
}
