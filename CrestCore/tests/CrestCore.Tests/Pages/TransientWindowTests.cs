using CrestCore.Contracts;

using Xunit;

using static CrestCore.Tests.SessionFixtures;

namespace CrestCore.Tests;

/// A Quick Window's page is never lost as the window closes, whoever closes
/// it, and never kept twice. A Quick Window or Peek closes with what it
/// belongs to.
public sealed class TransientWindowTests {
    #region Types

    /// A device showing the first tab of two Spaces in a window.
    private sealed class Fixture : IDisposable {
        public TestDevice Device { get; }
        public Guid First { get; }
        public Guid Second { get; }
        public Guid Tab { get; }
        public Guid Window { get; }

        public Fixture(DevicePlatform? platform = null) {
            var session = TwoSpaceSession();
            Device = new(session, platform: platform);
            Device.Register(EngineCapability.WorkspaceTransfer);
            (First, Second) = (SpaceId(session["spaces"]![0]!), SpaceId(session["spaces"]![1]!));
            Tab = TabId(session["spaces"]![0]!, 0);
            Window = Device.Open(First, (First, Tab));
        }

        public IReadOnlyList<ArchivedTabState> Archive => Device.Authority.Current.Spaces[0].ArchivedTabs;

        /// Opens a Quick Window that shows `address`, or an empty one.
        public Guid Quick(string? address) => Open(TransientPresentation.QuickWindow, null, address);

        public Guid Peek(string address) => Open(TransientPresentation.Peek, Tab, address);

        public void Dispose() => Device.Dispose();

        private Guid Open(TransientPresentation presentation, Guid? tab, string? address) {
            var id = Guid.NewGuid();
            Device.Send(new OpenTransientWindow(new(id, Device.Workspace, First, presentation, Window, tab, address, PageId: null)));
            if (address is not null)
                Device.Send(new ShowTransientPage(id, Device.ShowPage(Window, First, null, PageSnapshot.Blank with { Url = address })));
            return id;
        }
    }

    #endregion

    #region Actions - Quick Window

    [Fact]
    public void AnUnusedQuickWindowArchivesItsPageAndClosesOnce() {
        using var fixture = new Fixture();
        var device = fixture.Device;
        device.Send(new ChooseQuickWindowArchivePolicy(QuickWindowArchivePolicy.After1Hour));
        int kept = fixture.Archive.Count;
        var id = fixture.Quick("https://quick.example/");

        for (var minute = 0; minute < 50; minute += 10) device.Clock.Advance(TimeSpan.FromMinutes(10));
        device.Send(new UseTransientWindow(id, Held: false));
        for (var minute = 0; minute < 50; minute += 10) device.Clock.Advance(TimeSpan.FromMinutes(10));
        Assert.Empty(device.Drain().OfType<TransientWindowClosed>());
        device.Clock.Advance(TimeSpan.FromMinutes(10));

        Assert.Equal((id, TransientWindowClosing.Unused), Reason(device.Drain()));
        Assert.Equal("https://quick.example/", fixture.Archive[^1].Tab.Url);
        Assert.Equal(kept + 1, fixture.Archive.Count);
        device.Send(new CloseTransientWindow(id));
        Assert.Equal(kept + 1, fixture.Archive.Count);
    }

    [Fact]
    public void AQuickWindowHeldOpenOrNeverArchivedStays() {
        using var fixture = new Fixture();
        var device = fixture.Device;
        device.Send(new ChooseQuickWindowArchivePolicy(QuickWindowArchivePolicy.After1Hour));
        var id = fixture.Quick("https://quick.example/");
        device.Send(new UseTransientWindow(id, Held: true));
        device.Clock.Advance(TimeSpan.FromHours(3));
        device.Send(new UseTransientWindow(id, Held: false));
        device.Send(new ChooseQuickWindowArchivePolicy(QuickWindowArchivePolicy.Never));
        device.Clock.Advance(TimeSpan.FromHours(3));
        Assert.Empty(device.Drain().OfType<TransientWindowClosed>());

        // A shorter choice reaches a window already open.
        device.Send(new ChooseQuickWindowArchivePolicy(QuickWindowArchivePolicy.After1Hour));
        device.Clock.Advance(TimeSpan.Zero);
        Assert.Equal((id, TransientWindowClosing.Unused), Reason(device.Drain()));
    }

    [Fact]
    public void AKeptPageBecomesATabAndIsNotArchived() {
        using var fixture = new Fixture();
        var device = fixture.Device;
        int kept = fixture.Archive.Count;
        var id = fixture.Quick("https://quick.example/");
        var changes = device.Send(new KeepTransientWindow(id, fixture.Window, fixture.Second, Shows: true));

        Assert.False(Assert.Single(changes.OfType<TransientPagePromoted>()).AdoptsPage);
        Assert.Equal((id, TransientWindowClosing.Kept), Reason(changes));
        Assert.Equal(fixture.Second, device.Space(fixture.Window));
        Assert.Equal(kept, fixture.Archive.Count);

        // With nothing to keep, the window only goes to the Space.
        var empty = fixture.Quick(null);
        changes = device.Send(new KeepTransientWindow(empty, fixture.Window, fixture.First, Shows: true));
        Assert.Empty(changes.OfType<TransientPagePromoted>());
        Assert.Equal(fixture.First, device.Space(fixture.Window));
    }

    [Fact]
    public void AMovedQuickWindowOpensItsPageAgainInTheOtherSpace() {
        using var fixture = new Fixture();
        var id = fixture.Quick("https://quick.example/");
        var moved = Assert.Single(fixture.Device.Send(new MoveTransientWindow(id, fixture.Second)).OfType<TransientWindowChanged>()).Window;
        Assert.Equal((fixture.Second, "https://quick.example/", null), (moved.SpaceId, moved.Address, moved.PageId));
    }

    [Fact]
    public void AQuickWindowInAFrameOfItsOwnArchivesOnceHoweverItCloses() {
        using var fixture = new Fixture(DevicePlatform.Windows);
        var device = fixture.Device;
        device.Send(new ChooseQuickWindowArchivePolicy(QuickWindowArchivePolicy.After1Hour));
        int kept = fixture.Archive.Count;

        var unused = Frame();
        device.Clock.Advance(TimeSpan.FromHours(1));
        Assert.Equal((unused, TransientWindowClosing.Unused), Reason(device.Drain()));
        Assert.Empty(device.Send(new ReleaseQuickWindowPage(unused, unused)).OfType<TransientWindowClosed>());
        Assert.Equal(kept + 1, fixture.Archive.Count);

        var closed = Frame();
        Assert.Equal((closed, TransientWindowClosing.Dismissed),
            Reason(device.Send(new ReleaseQuickWindowPage(closed, closed, Archives: true))));
        Assert.Equal(kept + 2, fixture.Archive.Count);

        // A page still on its way to its first address is something to keep.
        var loading = Frame(PageSnapshot.Blank with { PendingUrl = "https://slow.example/", IsLoading = true });
        Assert.Single(device.Send(new KeepTransientWindow(loading, fixture.Window, fixture.First, Shows: true))
            .OfType<TransientPagePromoted>());

        Guid Frame(PageSnapshot? shows = null) {
            var id = Guid.NewGuid();
            device.Send(new OpenQuickWindowPage(id, device.Workspace, fixture.First, fixture.Window));
            device.Report(new PageCreated(id));
            device.Report(new PageStateChanged(id, shows ?? PageSnapshot.Blank with { Url = "https://quick.example/" }));
            device.Drain();
            return id;
        }
    }

    #endregion

    #region Actions - Closing

    [Fact]
    public void APageThatClosesItselfTakesItsQuickWindowAndLeavesNothing() {
        using var fixture = new Fixture();
        var device = fixture.Device;
        int kept = fixture.Archive.Count;
        var id = Guid.NewGuid();
        var opener = device.ShowPage(fixture.Window, fixture.First, fixture.Tab, PageSnapshot.Blank with { Url = "https://site.example/" });
        var page = Guid.NewGuid();
        device.Send(new OpenPage(page, device.Workspace, fixture.First, null, fixture.Window, TransientPresentation.QuickWindow, opener));
        device.Report(new PageCreated(page));
        device.Send(new OpenTransientWindow(new(id, device.Workspace, fixture.First, TransientPresentation.QuickWindow,
            fixture.Window, SourceTabId: null, Address: null, page)));
        Assert.Equal((id, TransientWindowClosing.PageClosed), Reason(device.Report(new PageCloseRequested(page))));
        Assert.Equal(kept, fixture.Archive.Count);
    }

    [Fact]
    public void APeekMakesWayForTheNextOverItsTabAndGoesWithTheTab() {
        using var fixture = new Fixture();
        var device = fixture.Device;
        var first = fixture.Peek("https://one.example/");
        var second = Guid.NewGuid();
        Assert.Equal((first, TransientWindowClosing.Replaced), Reason(device.Send(new OpenTransientWindow(new(second, device.Workspace,
            fixture.First, TransientPresentation.Peek, fixture.Window, fixture.Tab, "https://two.example/", PageId: null)))));
        var changes = device.Send(new CloseTab(device.Workspace, fixture.Window, fixture.First, fixture.Tab, ReturnTabId: null));
        Assert.Equal((second, TransientWindowClosing.SourceGone), Reason(changes.Concat(device.Drain())));
    }

    [Fact]
    public void OnlyWhereItCoversTheBrowserDoesAQuickWindowTakeAPeeksPlace() {
        using (var desktop = new Fixture()) {
            desktop.Peek("https://peek.example/");
            desktop.Quick("https://quick.example/");
            Assert.Empty(desktop.Device.Drain().OfType<TransientWindowClosed>());
        }
        using var mobile = new Fixture(DevicePlatform.Mobile);
        var peek = mobile.Peek("https://peek.example/");
        var id = Guid.NewGuid();
        Assert.Equal((peek, TransientWindowClosing.Replaced), Reason(mobile.Device.Send(new OpenTransientWindow(new(id,
            mobile.Device.Workspace, mobile.First, TransientPresentation.QuickWindow, mobile.Window, null, null, null)))));
        // It also goes with that window, and leaves its page in the archive.
        int kept = mobile.Archive.Count;
        mobile.Quick("https://quick.example/");
        mobile.Device.Drain();
        mobile.Device.Send(new CloseWindow(mobile.Window));
        Assert.Equal(kept + 1, mobile.Archive.Count);
    }

    private static (Guid, TransientWindowClosing) Reason(IEnumerable<Change> changes) {
        var closed = Assert.Single(changes.OfType<TransientWindowClosed>());
        return (closed.Id, closed.Reason);
    }

    #endregion
}
