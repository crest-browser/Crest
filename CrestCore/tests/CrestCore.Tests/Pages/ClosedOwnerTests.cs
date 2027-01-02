using System.Text.Json.Nodes;

using CrestCore.Application;
using CrestCore.Contracts;
using CrestCore.Domain;

using Xunit;

using static CrestCore.Tests.JournalContractFixtures;
using static CrestCore.Tests.PageFixtures;
using static CrestCore.Tests.SessionFixtures;
using static CrestCore.Tests.SyncFixtures;

namespace CrestCore.Tests;

public sealed class ClosedOwnerTests {
    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void ATabThatClosesWithItsPageLetsThePageGo(bool goesBack) {
        var session = TwoSpaceSession();
        var (space, profile) = (SpaceId(session["spaces"]![0]!), ProfileId(session["spaces"]![0]!));
        var (app, engine, binding, workspace, window) = PageHost(session, platform: DevicePlatform.Windows);
        using var disposal = app;
        var (_, opener) = LiveTab(app, engine, workspace, window, space);
        app.Report(engine, new PageOffered(Guid.NewGuid(), profile, opener, window, SpaceId: null, "https://offered.example/", Foreground: true));
        var offered = Assert.Single(app.Drain().OfType<OfferedPageAdopted>());
        app.Report(engine, new PageCreated(offered.PageId));

        if (goesBack) {
            app.Send(new StepHistory(offered.PageId, -1));
            app.Report(engine, new BeforeUnloadAnswered(offered.PageId, Proceeds: true));
        } else {
            app.Report(engine, new PageCloseRequested(offered.PageId));
        }

        Assert.DoesNotContain(CurrentTabs(app, workspace, space), tab => tab.Id == offered.TabId);
        Assert.Null(app.Pages.Hosted(offered.PageId));
        Assert.Contains(new ClosePage(offered.PageId, KeepsState: true), binding.Commands);
    }

    [Fact]
    public void ATabTheCleanupArchivesLetsItsPageGoAndReopensWithItsHistory() {
        var clock = new TestClock(new DateTimeOffset(2026, 9, 26, 12, 0, 0, TimeSpan.Zero));
        var session = SavedSession().Document["session"]!;
        var space = SpaceId(session["spaces"]![0]!);
        var (app, engine, binding, workspace, window) = PageHost(session, platform: DevicePlatform.Windows, clock: clock);
        using var disposal = app;
        app.Send(new SetBrowsingPreferences(workspace, space, CurrentTabCleanup.After12Hours, ContentBlockingPolicy.Balanced,
            StoredSessionCodec.DefaultBrowsingPreferences.DataRetention));
        var (unused, page) = ShowNewTab(app, engine, clock, workspace, window, space, "https://unused.example/");
        ShowNewTab(app, engine, clock, workspace, window, space, "https://shown.example/");

        clock.Now += TimeSpan.FromHours(13);
        app.Send(new SweepExpiredRecords(workspace));

        Assert.DoesNotContain(CurrentTabs(app, workspace, space), tab => tab.Id == unused);
        Assert.Null(app.Pages.Hosted(page));
        Assert.Contains(new ClosePage(page, KeepsState: true), binding.Commands);
        var state = new PageRestoreState("https://unused.example/", [1, 2, 3]);
        app.Report(engine, new PageClosed(page, state));

        app.Send(new RestoreArchivedTab(workspace, window, space, unused));
        Assert.Contains(binding.Commands.OfType<CreatePage>(), created => created.RestoreState == state);
    }

    [Fact]
    public void ATabAnotherDeviceClosesLetsItsPageGo() {
        var (space, tab, other) = (Fixed(1_801), Fixed(1_802), Fixed(1_803));
        var session = CleanupSession(space, CurrentTabCleanup.Never, HoursAgo(1), tab, other);
        var cloud = CloudHolding(session, 1_804);
        using var elsewhere = new SyncingDevice(session, cloud(1_805));
        using var directory = new StorageDirectory();
        using var here = StoredSyncing(directory, new JsonObject { ["session"] = Canonical(session) }, journal: cloud(1_806).Document,
            platform: DevicePlatform.Windows);
        var binding = new RecordingEngine();
        var engine = here.App.RegisterEngine(new EngineRegistration(EngineKind.Chromium, EngineCapability.Required, IsDefault: true), binding.Run);
        var window = Guid.NewGuid();
        here.App.Send(new OpenWindow(window, here.Workspace, Saved: false, null, space, [new ShownTab(space, tab)], RestoresTabs: true));
        var page = HostedPage(here.App, here.Workspace, space, tab, window);
        here.App.Report(engine, new PageCreated(page));
        here.App.Send(new ShowTab(window, space, other));

        elsewhere.Edit(workspace => new CloseTab(workspace, elsewhere.Open(space, tab), space, tab, null));
        here.App.Send(new MergeSyncRecords([.. Pending(elsewhere.Journal).Select(Cloud)]));
        here.App.Drain();

        Assert.DoesNotContain(CurrentTabs(here.App, here.Workspace, space), held => held.Id == tab);
        Assert.Null(here.App.Pages.Hosted(page));
        Assert.Contains(new ClosePage(page, KeepsState: true), binding.Commands);
    }

    /// Going back can't return to a tab another Space holds, so it isn't offered.
    [Fact]
    public void ATabMovedToAnotherSpaceForgetsTheTabThatOpenedIt() {
        var session = TwoSpaceSession();
        var (space, profile) = (SpaceId(session["spaces"]![0]!), ProfileId(session["spaces"]![0]!));
        var other = SpaceId(session["spaces"]![1]!);
        var (app, engine, _, workspace, window) = PageHost(session, platform: DevicePlatform.Windows);
        using var disposal = app;
        var (_, opener) = LiveTab(app, engine, workspace, window, space);
        app.Report(engine, new PageOffered(Guid.NewGuid(), profile, opener, window, SpaceId: null, "https://offered.example/", Foreground: true));
        var offered = Assert.Single(app.Drain().OfType<OfferedPageAdopted>());
        app.Report(engine, new PageCreated(offered.PageId));
        Assert.True(app.Pages.Known(offered.PageId).Live.CanGoBack);

        app.Send(new MoveTabToSpace(workspace, window, space, offered.TabId, other, null, null, null));

        Assert.False(app.Pages.Known(offered.PageId).Live.CanGoBack);
    }
}
