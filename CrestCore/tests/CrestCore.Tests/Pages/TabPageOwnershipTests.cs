using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

public sealed partial class BrowserContractsTests {
    #region Actions - Tab page ownership

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void ATabMovedBetweenSpacesKeepsItsPagesOnlyWithinTheSameProfile(bool sharesProfile) {
        var (source, destination, tab) = (Fixed(3_501), Fixed(3_502), Fixed(3_511));
        var (sourceProfile, ownDestinationProfile) = (Fixed(3_591), Fixed(3_592));
        var target = SpaceOf(destination, ownDestinationProfile, "Destination");
        if (sharesProfile) target = Joined(target, source, sourceProfile, at: 100);
        using var device = new TestDevice(SessionOf(SpaceOf(source, sourceProfile, "Source", tabs: [TabOf(tab)]), target),
            platform: DevicePlatform.Windows);
        var binding = new RecordingEngine();
        device.Register(binding);
        Guid window = device.Open(source, (source, tab)), otherWindow = device.Open(source, (source, tab));
        var snapshot = PageSnapshot.Blank with { Url = "https://example.test/" };
        Guid page = device.ShowPage(window, source, tab, snapshot), otherPage = device.ShowPage(otherWindow, source, tab, snapshot);
        var peek = device.ShowPage(otherWindow, source, null, snapshot);
        binding.Commands.Clear();

        var changes = device.Send(new MoveTabToSpace(device.Workspace, window, source, tab, destination, null, null, null));

        if (sharesProfile) {
            Assert.Empty(binding.Commands.OfType<ClosePage>());
            var moved = changes.OfType<PageChanged>().Select(change => change.Page).ToArray();
            Assert.Equal((destination, window), (moved.Single(state => state.Id == page).SpaceId,
                moved.Single(state => state.Id == page).WindowId));
            Assert.Equal((destination, otherWindow), (moved.Single(state => state.Id == otherPage).SpaceId,
                moved.Single(state => state.Id == otherPage).WindowId));
            var visit = "https://example.test/after-move";
            device.Report(new NavigationStarted(page, visit, SameDocument: false));
            device.Report(new NavigationCommitted(page, visit, SameDocument: false));
            device.Report(new NavigationFinished(page, visit, "Moved page"));
            Assert.Equal(visit, device.Authority.Current.ViewedSpace(destination)!.Tabs.Single(held => held.Id == tab).Url);
        } else {
            Assert.Equal(new[] { page, otherPage }.ToHashSet(), changes.OfType<PageRemoved>().Select(change => change.PageId).ToHashSet());
            var opened = Assert.Single(changes.OfType<PageOpened>()).Page;
            Assert.Equal((tab, destination, window), (opened.TabId, opened.SpaceId, opened.WindowId));
            Assert.Equal([new ClosePage(page, KeepsState: false), new ClosePage(otherPage, KeepsState: false),
                new CreatePage(opened.Id, ownDestinationProfile, IsPrivate: false, window, RestoreState: null),
                new LoadPage(opened.Id, "https://example.com")], binding.Commands);
            var restore = new RestoreTabPage(Guid.NewGuid(), device.Workspace, source, tab, window);
            device.Send(new ReleasePage(opened.Id, KeepsState: false));
            Assert.Equal(new UnknownTab(tab), Assert.Throws<Rejected>(() => device.Send(restore)).Rejection);
        }

        Assert.Contains(new PageRemoved(peek), device.Send(new ReleasePage(peek, KeepsState: false)));
    }

    [Fact]
    public void JoiningAndSeparatingReplacePagesOfTheChangingProfileAndKeepTheSharedPin() {
        var (primary, member, pin, tab) = (Fixed(3_601), Fixed(3_602), Fixed(3_611), Fixed(3_612));
        var (groupProfile, ownProfile) = (Fixed(3_691), Fixed(3_692));
        using var device = new TestDevice(SessionOf(
            SpaceOf(primary, groupProfile, "Work", tabs: [TabOf(pin, placement: "pinned")]),
            SpaceOf(member, ownProfile, "Project", tabs: [TabOf(tab)])), platform: DevicePlatform.Windows);
        var binding = new RecordingEngine();
        device.Register(binding);
        var window = device.Open(member, (member, tab));
        var snapshot = PageSnapshot.Blank with { Url = "https://example.test/" };
        var oldPage = device.ShowPage(window, member, tab, snapshot);

        var joined = device.Send(new JoinSpace(device.Workspace, member, primary));
        Assert.Contains(new PageRemoved(oldPage), joined);
        var groupedPage = Assert.Single(joined.OfType<PageOpened>()).Page.Id;
        Assert.Equal(new ClosePage(oldPage, KeepsState: false), binding.Commands[^3]);
        Assert.Equal(new CreatePage(groupedPage, groupProfile, IsPrivate: false, window, RestoreState: null), binding.Commands[^2]);
        Assert.Equal(new LoadPage(groupedPage, "https://example.com"), binding.Commands[^1]);

        // A shared pin opened from the member can still live in the primary's
        // profile. Its window is left alone even though its Space changes.
        var sharedPage = device.ShowPage(window, member, pin, snapshot);
        var separated = device.Send(new SeparateSpace(device.Workspace, member));
        Assert.Equal(new PageRemoved(groupedPage), Assert.Single(separated.OfType<PageRemoved>()));
        Assert.Equal(new ClosePage(groupedPage, KeepsState: false), binding.Commands[^3]);
        var movedPin = Assert.Single(separated.OfType<PageChanged>(), change => change.Page.Id == sharedPage).Page;
        Assert.Equal((primary, window), (movedPin.SpaceId, movedPin.WindowId));
        var separatedPage = Assert.Single(separated.OfType<PageOpened>()).Page.Id;
        Assert.Equal(new CreatePage(separatedPage, ownProfile, IsPrivate: false, window, RestoreState: null), binding.Commands[^2]);
        Assert.Equal(new LoadPage(separatedPage, "https://example.com"), binding.Commands[^1]);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void APageClosedKeepingStateCannotRestoreItIntoAChangedProfile(bool reportsBeforeJoin) {
        var (primary, member, tab) = (Fixed(3_701), Fixed(3_702), Fixed(3_711));
        var (groupProfile, ownProfile) = (Fixed(3_791), Fixed(3_792));
        var address = "https://example.test/";
        using var device = new TestDevice(SessionOf(SpaceOf(primary, groupProfile, "Work"),
            SpaceOf(member, ownProfile, "Project", tabs: [TabOf(tab, url: address)])), platform: DevicePlatform.Windows);
        var binding = new RecordingEngine();
        device.Register(binding);
        var window = device.Open(member, (member, tab));
        var page = device.ShowPage(window, member, tab, PageSnapshot.Blank with { Url = address });
        var closed = new PageClosed(page, new PageRestoreState(address, [1, 2, 3]));
        device.Send(new ReleasePage(page, KeepsState: true));
        if (reportsBeforeJoin) device.Report(closed);

        device.Send(new JoinSpace(device.Workspace, member, primary));
        if (!reportsBeforeJoin) device.Report(closed);
        var restored = new RestoreTabPage(Guid.NewGuid(), device.Workspace, member, tab, window);
        device.Send(restored);
        Assert.Equal(new CreatePage(restored.PageId, groupProfile, IsPrivate: false, window, RestoreState: null), binding.Commands[^2]);
        Assert.Equal(new LoadPage(restored.PageId, address), binding.Commands[^1]);
    }

    [Fact]
    public void ADelayedCloseCannotRestoreStateAfterATabMovesAcrossProfilesAndBack() {
        var (source, destination, tab) = (Fixed(3_801), Fixed(3_802), Fixed(3_811));
        var (sourceProfile, destinationProfile) = (Fixed(3_891), Fixed(3_892));
        const string address = "https://example.test/";
        using var device = new TestDevice(SessionOf(SpaceOf(source, sourceProfile, "Source", tabs: [TabOf(tab, url: address)]),
            SpaceOf(destination, destinationProfile, "Destination")), platform: DevicePlatform.Windows);
        var binding = new RecordingEngine();
        device.Register(binding);
        var window = device.Open(source, (source, tab));
        var page = device.ShowPage(window, source, tab, PageSnapshot.Blank with { Url = address });
        device.Send(new ReleasePage(page, KeepsState: true));

        device.Send(new MoveTabToSpace(device.Workspace, window, source, tab, destination, null, null, null));
        device.Send(new MoveTabToSpace(device.Workspace, window, destination, tab, source, null, null, null));
        device.Report(new PageClosed(page, new PageRestoreState(address, [1, 2, 3])));
        var restored = new RestoreTabPage(Guid.NewGuid(), device.Workspace, source, tab, window);
        device.Send(restored);

        Assert.Equal(new CreatePage(restored.PageId, sourceProfile, IsPrivate: false, window, RestoreState: null), binding.Commands[^2]);
        Assert.Equal(new LoadPage(restored.PageId, address), binding.Commands[^1]);
    }

    #endregion
}
