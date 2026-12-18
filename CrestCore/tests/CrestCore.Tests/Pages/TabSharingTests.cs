using CrestCore.Application;
using CrestCore.Contracts;
using CrestCore.Domain;

using Xunit;

namespace CrestCore.Tests;

public sealed partial class BrowserContractsTests {
    private static TabSharingSessionFact Capture(Guid id, Guid capturer, Guid? source, bool canSwitch = true,
        TabSharingAttempt? pending = null, SiteOrigin? origin = null) => new(id, capturer, source, canSwitch, pending,
        origin ?? CrestCore.Application.Pages.MeetOrigin, "request-document");

    private static Guid AnotherLivePage(CrestApp app, Engine engine, Guid workspace, Guid space, Guid window) {
        var page = Guid.NewGuid();
        app.Send(new OpenPage(page, workspace, space, TabId: null, window));
        app.Report(engine, new PageCreated(page));
        app.Drain();
        return page;
    }

    /// A live page of a tab the Space holds, which a capture may share instead
    /// even while no window shows it. `AnotherLivePage` opens a page no tab
    /// holds, as a Quick Window's, which no row can offer as a destination.
    private static Guid AnotherLiveTabbedPage(CrestApp app, Engine engine, Guid workspace, Guid space, Guid window) =>
        AnotherLiveTabbedTab(app, engine, workspace, space, window).Page;

    /// The tab `AnotherLiveTabbedPage` opens, with the page it holds, so a
    /// test can name either end of a row.
    private static (Guid Tab, Guid Page) AnotherLiveTabbedTab(CrestApp app, Engine engine, Guid workspace, Guid space,
        Guid window) {
        var tab = Guid.NewGuid();
        var page = Guid.NewGuid();
        app.Send(new OpenTab(workspace, window, space, tab,
            new TabContent($"https://example.com/{tab}", null, "Example"), TabPlacement.Current, AfterTabId: null,
            Shows: false));
        app.Send(new OpenPage(page, workspace, space, tab, window));
        app.Report(engine, new PageCreated(page));
        app.Drain();
        return (tab, page);
    }

    /// Asks the core for the switch `intent` makes, and checks it reached the
    /// engine and published the capturer alone: its offer waits for the engine's
    /// report, so the sidebars that drew the row ask again at once.
    private static void RequestSwitch(CrestApp app, SwitchSharedTab intent) {
        var changed = Assert.IsType<PageChanged>(Assert.Single(app.Send(intent))).Page;
        Assert.Equal(intent.CapturingPageId, changed.Id);
        Assert.Contains(intent.SessionId, changed.Live.TabSharing.AwaitsSwitch);
    }

    /// The tab menu's row that shares the Space's running capture as `tabId`'s
    /// tab, with whether the menu offers it enabled, or null when the menu does
    /// not hold it.
    private static (TabMenuChoice Choice, bool IsEnabled)? ShareRow(CrestApp app, Guid workspace, Guid window, Guid space,
        Guid tabId) {
        var menu = app.Query(new TabContextMenu(workspace, window, space, tabId, InterfaceLayoutDirection.LeftToRight));
        foreach (var (choice, isEnabled) in Choosable(menu.Rows)) {
            if (choice is TabMenuChoice tab && tab.Action == TabMenuAction.ShareThisTab) return (tab, isEnabled);
        }
        return null;
    }

    /// The context a menu row chosen in `window` runs in.
    private static CommandContext WindowContext(Guid window) => new(window, PageId: null, InterfaceLayoutDirection.LeftToRight);

    /// The page changes one batch of reports made, by page: every page that
    /// changed appears once, whatever part in a capture it played.
    private static Dictionary<Guid, PageState> Changed(CrestApp app) =>
        app.Drain().OfType<PageChanged>().ToDictionary(change => change.Page.Id, change => change.Page);

    [Fact]
    public void ASessionKeepsItsConfirmedSourceUntilTheReplacementStartsAndRejectsOldSnapshots() {
        var (app, engine, _, capturer, workspace, window, space, _) = LivePage();
        using var disposal = app;
        var destination = AnotherLivePage(app, engine, workspace, space, window);
        var sessionId = Guid.NewGuid();
        var attemptId = Guid.NewGuid();

        app.Report(engine, new TabSharingSessionsReported(capturer, 1, [Capture(sessionId, capturer, capturer)]));
        var startedChange = Changed(app);
        var started = Assert.Single(startedChange[capturer].Live.TabSharing.Sessions);
        Assert.Equal(1, started.Revision);
        Assert.Equal(capturer, started.SourcePageId);
        // A page that shares its own tab is both ends of the capture.
        Assert.Equal([capturer], startedChange[capturer].Live.TabSharing.SharedByPageIds);

        app.Report(engine, new TabSharingSessionsReported(capturer, 1, []));
        Assert.Empty(app.Drain());

        app.Report(engine, new TabSharingSessionsReported(capturer, 2,
            [Capture(sessionId, capturer, capturer, canSwitch: false,
                new TabSharingAttempt(attemptId, destination))]));
        var pending = Assert.Single(Changed(app)[capturer].Live.TabSharing.Sessions);
        Assert.Equal(capturer, pending.SourcePageId);
        Assert.Equal(destination, pending.PendingSwitch?.DestinationPageId);
        Assert.Equal(2, pending.Revision);

        app.Report(engine, new TabSharingSessionsReported(capturer, 3,
            [Capture(sessionId, capturer, capturer)]));
        var rejected = Assert.Single(Changed(app)[capturer].Live.TabSharing.Sessions);
        Assert.Equal(capturer, rejected.SourcePageId);
        Assert.Null(rejected.PendingSwitch);
        Assert.Equal(3, rejected.Revision);

        app.Report(engine, new TabSharingSessionsReported(capturer, 4, [Capture(sessionId, capturer, destination)]));
        var confirmedChange = Changed(app);
        var confirmed = Assert.Single(confirmedChange[capturer].Live.TabSharing.Sessions);
        Assert.Equal(sessionId, confirmed.Id);
        Assert.Equal(destination, confirmed.SourcePageId);
        Assert.Null(confirmed.PendingSwitch);
        Assert.Equal(4, confirmed.Revision);
        // The tab it shares learns that it takes part, and the page that
        // shared its own tab no longer does.
        Assert.Equal([capturer], confirmedChange[destination].Live.TabSharing.SharedByPageIds);
        Assert.Empty(confirmedChange[capturer].Live.TabSharing.SharedByPageIds);

        app.Report(engine, new TabSharingSessionsReported(capturer, 5, []));
        var ended = Changed(app);
        Assert.Empty(ended[capturer].Live.TabSharing.Sessions);
        Assert.Empty(ended[destination].Live.TabSharing.SharedByPageIds);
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
        Assert.Equal(2, Changed(app)[capturer].Live.TabSharing.Sessions.Count);

        app.Report(engine, new PageStateChanged(capturer, Showing("https://meet.example/", "Meet")));
        var ordinaryReport = Assert.Single(app.Drain().OfType<PageChanged>()).Page.Live.TabSharing.Sessions;
        Assert.Equal(2, ordinaryReport.Count);

        app.Report(engine, new TabSharingSessionsReported(capturer, 2, [Capture(second, capturer, source)]));
        var remaining = Assert.Single(Changed(app)[capturer].Live.TabSharing.Sessions);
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
        Assert.Single(Changed(app)[capturer].Live.TabSharing.Sessions);

        app.Report(engine, new TabSharingSessionsReported(capturer, 2,
            [Capture(sessionId, capturer, destination), Capture(Guid.NewGuid(), Guid.NewGuid(), capturer)]));
        Assert.Empty(app.Drain());

        app.Report(engine, new TabSharingSessionsReported(capturer, 2,
            [Capture(sessionId, capturer, destination)]));
        var accepted = Assert.Single(Changed(app)[capturer].Live.TabSharing.Sessions);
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
        var afterSourceRemoval = Assert.Single(sourceRemoval.OfType<PageChanged>()).Page;
        Assert.Equal(capturer, afterSourceRemoval.Id);
        var surviving = Assert.Single(afterSourceRemoval.Live.TabSharing.Sessions);
        Assert.Null(surviving.SourcePageId);
        Assert.Equal(2, surviving.Revision);
        Assert.Equal(destination, surviving.PendingSwitch?.DestinationPageId);

        var destinationRemoval = app.Send(new ReleasePage(destination, KeepsState: false));
        var afterDestinationRemoval = Assert.Single(destinationRemoval.OfType<PageChanged>()).Page;
        Assert.Equal(capturer, afterDestinationRemoval.Id);
        surviving = Assert.Single(afterDestinationRemoval.Live.TabSharing.Sessions);
        Assert.Equal(attemptId, surviving.PendingSwitch?.Id);
        Assert.Null(surviving.PendingSwitch?.DestinationPageId);
        Assert.Equal(3, surviving.Revision);

        app.Report(engine, new NavigationCommitted(capturer, "https://meet.example/next", SameDocument: false));
        Assert.Empty(Assert.Single(app.Drain().OfType<PageChanged>()).Page.Live.TabSharing.Sessions);
        app.Report(engine, new TabSharingSessionsReported(capturer, 1, [Capture(sessionId, capturer, capturer)]));
        Assert.Empty(app.Drain());

        app.Report(engine, new TabSharingSessionsReported(capturer, 2, [Capture(sessionId, capturer, capturer)]));
        app.Drain();
        app.UnregisterEngine(engine);
        Assert.Empty(Assert.Single(app.Drain().OfType<PageChanged>()).Page.Live.TabSharing.Sessions);
        app.Report(engine, new TabSharingSessionsReported(capturer, 3, [Capture(sessionId, capturer, capturer)]));
        Assert.Empty(app.Drain());
    }

    [Fact]
    public void AReportPublishesBothEndsOnceAndAReportThatChangesNothingPublishesNone() {
        var (app, engine, _, capturer, workspace, window, space, _) = LivePage();
        using var disposal = app;
        var source = AnotherLivePage(app, engine, workspace, space, window);
        var sessionId = Guid.NewGuid();

        app.Report(engine, new TabSharingSessionsReported(capturer, 1, [Capture(sessionId, capturer, source)]));
        var started = Changed(app);
        Assert.Equal(new[] { capturer, source }.OrderBy(id => id), started.Keys.OrderBy(id => id));
        Assert.Single(started[capturer].Live.TabSharing.Sessions);
        Assert.Equal([capturer], started[source].Live.TabSharing.SharedByPageIds);

        app.Report(engine, new TabSharingSessionsReported(capturer, 2, [Capture(sessionId, capturer, source)]));
        Assert.Empty(app.Drain());
    }

    [Fact]
    public void AConfirmedSwitchRepublishesTheSourceItLeftAndTheOneItTook() {
        var (app, engine, _, capturer, workspace, window, space, _) = LivePage();
        using var disposal = app;
        var first = AnotherLivePage(app, engine, workspace, space, window);
        var second = AnotherLivePage(app, engine, workspace, space, window);
        var sessionId = Guid.NewGuid();
        app.Report(engine, new TabSharingSessionsReported(capturer, 1, [Capture(sessionId, capturer, first)]));
        Assert.Equal([capturer], Changed(app)[first].Live.TabSharing.SharedByPageIds);

        app.Report(engine, new TabSharingSessionsReported(capturer, 2, [Capture(sessionId, capturer, second)]));
        var switched = Changed(app);
        Assert.Empty(switched[first].Live.TabSharing.SharedByPageIds);
        Assert.Equal([capturer], switched[second].Live.TabSharing.SharedByPageIds);
        Assert.Single(switched[capturer].Live.TabSharing.Sessions);
    }

    [Fact]
    public void TwoCapturesSharingOnePageKeepOneEntryEachAndBothEndingsAreNeededToClearIt() {
        var (app, engine, _, capturer, workspace, window, space, _) = LivePage();
        using var disposal = app;
        var otherCapturer = AnotherLivePage(app, engine, workspace, space, window);
        var source = AnotherLivePage(app, engine, workspace, space, window);
        var otherSession = Guid.NewGuid();
        app.Report(engine, new TabSharingSessionsReported(capturer, 1,
            [Capture(Guid.NewGuid(), capturer, source)]));
        app.Report(engine, new TabSharingSessionsReported(otherCapturer, 1,
            [Capture(otherSession, otherCapturer, source)]));
        Assert.Equal(new[] { capturer, otherCapturer }.OrderBy(id => id),
            Changed(app)[source].Live.TabSharing.SharedByPageIds);

        app.Report(engine, new TabSharingSessionsReported(capturer, 2, []));
        Assert.Equal([otherCapturer], Changed(app)[source].Live.TabSharing.SharedByPageIds);

        app.Report(engine, new TabSharingSessionsReported(otherCapturer, 2, []));
        Assert.Empty(Changed(app)[source].Live.TabSharing.SharedByPageIds);
    }

    [Fact]
    public void EndingEitherEndOfACaptureClearsWhatTheOtherHolds() {
        var (app, engine, _, capturer, workspace, window, space, _) = LivePage();
        using var disposal = app;
        var first = AnotherLivePage(app, engine, workspace, space, window);
        var second = AnotherLivePage(app, engine, workspace, space, window);
        var firstSession = Guid.NewGuid();
        var secondSession = Guid.NewGuid();
        app.Report(engine, new TabSharingSessionsReported(capturer, 1,
            [Capture(firstSession, capturer, first), Capture(secondSession, capturer, second)]));
        app.Drain();

        // A page that closes ends the capture that shared it.
        var closed = app.Send(new ReleasePage(first, KeepsState: false));
        var sessions = Assert.Single(closed.OfType<PageChanged>()).Page.Live.TabSharing.Sessions;
        var ended = Assert.Single(sessions, session => session.Id == firstSession);
        Assert.Null(ended.SourcePageId);
        Assert.Equal(second, Assert.Single(sessions, session => session.Id == secondSession).SourcePageId);

        // A document the capturing page leaves ends its captures, and the tab
        // it shared learns that it no longer takes part.
        app.Report(engine, new NavigationCommitted(capturer, "https://meet.example/next", SameDocument: false));
        var left = Changed(app);
        Assert.Empty(left[capturer].Live.TabSharing.Sessions);
        Assert.Empty(left[second].Live.TabSharing.SharedByPageIds);

        // A page that closes while it is shared stops being shared.
        app.Report(engine, new TabSharingSessionsReported(capturer, 2,
            [Capture(secondSession, capturer, second)]));
        app.Drain();
        var sourceClosed = app.Send(new ReleasePage(second, KeepsState: false));
        var afterSourceClose = Assert.Single(sourceClosed.OfType<PageChanged>()).Page;
        Assert.Equal(capturer, afterSourceClose.Id);
        Assert.Null(Assert.Single(afterSourceClose.Live.TabSharing.Sessions).SourcePageId);
    }

    [Fact]
    public void PressureKeepsBothEndsOfAUsedCaptureThoughNeitherReportsMediaAndTakesThemOnceItEnds() {
        var (app, engine, _, clock, workspace, window, space, _) = ResidentHost();
        using var disposal = app;
        var (_, capturer) = ShowNewTab(app, engine, clock, workspace, window, space, "https://meet.example/");
        var (_, source) = ShowNewTab(app, engine, clock, workspace, window, space, "https://meet.example/source");
        ShowNewTab(app, engine, clock, workspace, window, space, "https://shown.example/");
        app.Drain();

        app.Report(engine, new TabSharingSessionsReported(capturer, 1,
            [Capture(Guid.NewGuid(), capturer, source)]));
        app.Drain();
        Assert.Empty(Unloaded(app.Send(new ReportMemoryPressure(MemoryPressureLevel.Critical))));

        // Once the capture ends, neither page takes part any more, and the
        // pressure takes them, the page hidden longest first.
        app.Report(engine, new TabSharingSessionsReported(capturer, 2, []));
        app.Drain();
        Assert.Equal([capturer], Unloaded(app.Send(new ReportMemoryPressure(MemoryPressureLevel.Critical))));
        Assert.Equal([source], Unloaded(app.Send(new ReportMemoryPressure(MemoryPressureLevel.Critical))));
    }

    [Fact]
    public void TabCleanupKeepsTheTabsOfBothEndsOfARunningShare() {
        var (app, engine, _, capturer, workspace, window, space, capturerTab) = LivePage();
        using var disposal = app;
        var sourceTab = Guid.NewGuid();
        var source = Guid.NewGuid();
        app.Send(new OpenTab(workspace, window, space, sourceTab, new TabContent("https://meet.example/source", null, "Source"),
            TabPlacement.Current, AfterTabId: null, Shows: false));
        app.Send(new OpenPage(source, workspace, space, sourceTab, window));
        app.Report(engine, new PageCreated(source));
        app.Drain();

        app.Report(engine, new TabSharingSessionsReported(capturer, 1,
            [Capture(Guid.NewGuid(), capturer, source)]));
        app.Drain();
        Assert.Equal(new[] { capturerTab, sourceTab }.OrderBy(id => id),
            app.Pages.TabsHoldingTabSharing(workspace).OrderBy(id => id));

        app.Report(engine, new TabSharingSessionsReported(capturer, 2, []));
        app.Drain();
        Assert.Empty(app.Pages.TabsHoldingTabSharing(workspace));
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
        RequestSwitch(app, new SwitchSharedTab(capturer, sessionId, 1, destination, window));
        Assert.Equal([new SwitchSharedTabSource(capturer, sessionId, destination)], binding.Commands.Skip(issued));

        // One request waits for the engine's report at a time.
        Assert.Equal(new TabSharingChangePending(capturer, sessionId),
            Refusal(app, new SwitchSharedTab(capturer, sessionId, 1, destination, window)));
        Assert.Equal(issued + 1, binding.Commands.Count);

        // The confirmed change advances the revision, and the request after it
        // goes again from what the engine reported.
        app.Report(engine, new TabSharingSessionsReported(capturer, 2, [Capture(sessionId, capturer, destination)]));
        var confirmed = Assert.Single(Changed(app)[capturer].Live.TabSharing.Sessions);
        Assert.Equal(destination, confirmed.SourcePageId);
        Assert.Equal(2, confirmed.Revision);
        RequestSwitch(app, new SwitchSharedTab(capturer, sessionId, 2, source, window));
        Assert.Equal(new SwitchSharedTabSource(capturer, sessionId, source), binding.Commands[^1]);

        // A report that changes nothing still ends the request the engine was
        // asked for, so the person may ask again from the same revision.
        app.Report(engine, new TabSharingSessionsReported(capturer, 3, [Capture(sessionId, capturer, destination)]));
        app.Drain();
        RequestSwitch(app, new SwitchSharedTab(capturer, sessionId, 2, source, window));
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
    public void ADestinationMustBeAnotherLivePageOfTheCapturersSpace() {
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

        // Neither is a page that closed.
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

        // A tab no window shows is a destination, so switching never asks the
        // person to leave the Meeting first.
        RequestSwitch(app, new SwitchSharedTab(capturer, sessionId, 1, hidden, window));
        Assert.Equal([new SwitchSharedTabSource(capturer, sessionId, hidden)],
            binding.Commands.OfType<SwitchSharedTabSource>());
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
        RequestSwitch(app, new SwitchSharedTab(capturer, sessionId, 1, destination, window));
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

        RequestSwitch(app, new SwitchSharedTab(childCapturer, childSession, 1, childDestination, window));
        Assert.Equal(new SwitchSharedTabSource(childCapturer, childSession, childDestination), binding.Commands[^1]);
        Assert.Equal(new AmbiguousTabSharingSessions(space),
            Refusal(app, new SwitchSharedTab(capturer, sessionId, 1, destination, window)));
    }

    [Fact]
    public void ASpaceOffersTheOneCaptureItMaySwitchWithTheTabsItMayShareInstead() {
        var (app, engine, _, capturer, workspace, window, space, _) = LivePage();
        using var disposal = app;
        Assert.Null(app.Query(new CanSwitchSharedTab(workspace, space)).SessionId);

        var source = AnotherLiveTabbedPage(app, engine, workspace, space, window);
        var first = AnotherLiveTabbedPage(app, engine, workspace, space, window);
        var second = AnotherLiveTabbedPage(app, engine, workspace, space, window);
        var transient = AnotherLivePage(app, engine, workspace, space, window);
        var sessionId = Guid.NewGuid();
        app.Report(engine, new TabSharingSessionsReported(capturer, 1, [Capture(sessionId, capturer, source)]));
        app.Drain();

        var options = app.Query(new CanSwitchSharedTab(workspace, space));
        Assert.Equal((capturer, sessionId, 1L), (options.CapturingPageId, options.SessionId, options.Revision));
        // Every tab the Space holds may be shared instead, shown or not. A
        // page no tab holds, as a Quick Window's, the tab the capture already
        // shares and the capture's own tab are not destinations.
        Assert.Equal(new[] { first, second }.OrderBy(id => id), options.Destinations);
        Assert.DoesNotContain(transient, options.Destinations);

        // A capture that cannot switch, and one whose switch waits for the
        // engine's report, offer none.
        app.Report(engine, new TabSharingSessionsReported(capturer, 2, [Capture(sessionId, capturer, source, canSwitch: false)]));
        app.Drain();
        Assert.Null(app.Query(new CanSwitchSharedTab(workspace, space)).SessionId);
        app.Report(engine, new TabSharingSessionsReported(capturer, 3,
            [Capture(sessionId, capturer, source, canSwitch: false, pending: new TabSharingAttempt(Guid.NewGuid(), first))]));
        app.Drain();
        Assert.Null(app.Query(new CanSwitchSharedTab(workspace, space)).SessionId);
    }

    /// The tab menu offers the switch on the tabs the capture may take instead,
    /// as the Mac's `BrowserTabSharingMenu` does, and choosing it asks the
    /// engine for the capture the offer named while the capture keeps the
    /// source it shares until the engine reports the new one.
    [Fact]
    public void TheTabMenuOffersTheSpaceCaptureOnTheTabsItMayShareInsteadAndChoosingItSwitches() {
        var (app, engine, binding, capturer, workspace, window, space, _) = LivePage();
        using var disposal = app;
        var (sourceTab, source) = AnotherLiveTabbedTab(app, engine, workspace, space, window);
        var (destinationTab, destination) = AnotherLiveTabbedTab(app, engine, workspace, space, window);
        var sessionId = Guid.NewGuid();
        app.Report(engine, new TabSharingSessionsReported(capturer, 1, [Capture(sessionId, capturer, source)]));
        app.Drain();

        // The tab the capture already shares offers no row, and a capture that
        // may not switch offers none either.
        var offered = ShareRow(app, workspace, window, space, destinationTab);
        Assert.True(offered is { IsEnabled: true }, "the menu offers the switch on the tab the capture may take");
        Assert.Null(ShareRow(app, workspace, window, space, sourceTab));

        int issued = binding.Commands.Count;
        app.Send(new ChooseMenuEntry(offered!.Value.Choice, WindowContext(window)));
        Assert.Equal([new SwitchSharedTabSource(capturer, sessionId, destination)], binding.Commands.Skip(issued));

        // The row withdraws while the switch waits for the engine's report, and
        // returns on the tab the capture took.
        Assert.Null(ShareRow(app, workspace, window, space, destinationTab));
        app.Report(engine, new TabSharingSessionsReported(capturer, 2, [Capture(sessionId, capturer, destination)]));
        app.Drain();
        Assert.NotNull(ShareRow(app, workspace, window, space, sourceTab));

        app.Report(engine, new TabSharingSessionsReported(capturer, 3, [Capture(sessionId, capturer, source, canSwitch: false)]));
        app.Drain();
        Assert.Null(ShareRow(app, workspace, window, space, destinationTab));
    }

    /// A row is drawn for the share the person saw. A menu left open sends
    /// nothing once that share ended and another meeting's capture took the
    /// Space's offer, so an old row never moves the capture that replaced it.
    [Fact]
    public void AShareRowDrawnForACaptureThatEndedSendsNothingToTheOneThatReplacedIt() {
        var (app, engine, binding, capturer, workspace, window, space, _) = LivePage();
        using var disposal = app;
        var source = AnotherLiveTabbedPage(app, engine, workspace, space, window);
        var destinationTab = AnotherLiveTabbedTab(app, engine, workspace, space, window).Tab;
        var firstSession = Guid.NewGuid();
        app.Report(engine, new TabSharingSessionsReported(capturer, 1, [Capture(firstSession, capturer, source)]));
        app.Drain();

        var stale = ShareRow(app, workspace, window, space, destinationTab);
        Assert.NotNull(stale);
        Assert.Equal(firstSession, stale!.Value.Choice.Share?.SessionId);

        // The first capture ends, and another page's capture starts in the same
        // Space offering the same tab.
        app.Report(engine, new TabSharingSessionsReported(capturer, 2, []));
        app.Drain();
        var otherCapturer = AnotherLivePage(app, engine, workspace, space, window);
        var otherSource = AnotherLivePage(app, engine, workspace, space, window);
        app.Report(engine, new TabSharingSessionsReported(otherCapturer, 1,
            [Capture(Guid.NewGuid(), otherCapturer, otherSource)]));
        app.Drain();
        Assert.NotNull(ShareRow(app, workspace, window, space, destinationTab));

        int issued = binding.Commands.Count;
        app.Send(new ChooseMenuEntry(stale.Value.Choice, WindowContext(window)));
        Assert.Empty(binding.Commands.Skip(issued).OfType<SwitchSharedTabSource>());
    }

    [Fact]
    public void ARequestedSwitchWithdrawsTheOfferUntilTheEngineReportsTheNewSource() {
        var (app, engine, _, capturer, workspace, window, space, _) = LivePage();
        using var disposal = app;
        var source = AnotherLiveTabbedPage(app, engine, workspace, space, window);
        var destination = AnotherLiveTabbedPage(app, engine, workspace, space, window);
        var sessionId = Guid.NewGuid();
        app.Report(engine, new TabSharingSessionsReported(capturer, 1, [Capture(sessionId, capturer, source)]));
        app.Drain();

        // The offer is withdrawn at once, and a request that waits for the
        // engine is refused as pending.
        RequestSwitch(app, new SwitchSharedTab(capturer, sessionId, 1, destination, window));
        Assert.Null(app.Query(new CanSwitchSharedTab(workspace, space)).SessionId);
        Assert.Equal(new TabSharingChangePending(capturer, sessionId),
            Refusal(app, new SwitchSharedTab(capturer, sessionId, 1, destination, window)));

        // A report that refuses the change and confirms the same source still
        // settles the request, so the offer returns without waiting for
        // unrelated state.
        app.Report(engine, new TabSharingSessionsReported(capturer, 2, [Capture(sessionId, capturer, source)]));
        var settled = Assert.IsType<PageChanged>(Assert.Single(app.Drain())).Page;
        Assert.Empty(settled.Live.TabSharing.AwaitsSwitch);
        Assert.Equal(sessionId, app.Query(new CanSwitchSharedTab(workspace, space)).SessionId);

        // The engine's report of the new source makes the new offer name it,
        // and the tab it left is offered again.
        app.Report(engine, new TabSharingSessionsReported(capturer, 3, [Capture(sessionId, capturer, destination)]));
        app.Drain();
        var options = app.Query(new CanSwitchSharedTab(workspace, space));
        Assert.Equal((capturer, sessionId, 2L), (options.CapturingPageId, options.SessionId, options.Revision));
        Assert.Equal([source], options.Destinations);
    }
}
