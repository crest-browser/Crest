using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

public sealed partial class BrowserContractsTests {
    private static TabSharingSessionFact Capture(Guid id, Guid capturer, Guid? source, bool canSwitch = true,
        TabSharingAttempt? pending = null) => new(id, capturer, source, canSwitch, pending,
        new SiteOrigin("https", "meet.example", 443), "request-document");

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
}
