using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

public sealed partial class BrowserContractsTests {
    [Fact]
    public void BlankWindowReloadsItsWorkspaceAndCountsAlongsidePrivateBrowsing() {
        using var app = new CrestApp(new AppConfiguration(null, DevicePlatform.Windows));
        var ownerId = TestWorkspaces.Open(app, SavedSession().Document["session"]!);
        var space = app.Workspace(ownerId).Current.Spaces[0];
        var frame = Guid.NewGuid();
        var open = new OpenBorrowedWindow(frame, ownerId, space.Id, space.ProfileId);
        var workspaceId = TestWorkspaces.Opened(app.Send(open));
        Assert.True(app.Query(new WindowCloseQuits(frame)));
        var tab = Guid.NewGuid();
        app.Send(new OpenTab(workspaceId, frame, space.Id, tab, new TabContent("https://example.org/", null, "Borrowed"),
            TabPlacement.Current, null, true));

        var reloaded = app.Send(open);
        var reopened = Assert.Single(reloaded.OfType<WorkspaceOpened>());
        Assert.Equal(workspaceId, reopened.WorkspaceId);
        Assert.Contains(reopened.Session.Spaces[0].Tabs, item => item.Id == tab);
        Assert.Equal(frame, Assert.Single(reloaded.OfType<WindowChanged>()).Window.Id);

        var privateFrame = Guid.NewGuid();
        var privateId = TestWorkspaces.Opened(app.Send(new OpenPrivateWindowWorkspace(privateFrame)));
        app.Send(new OpenWindow(privateFrame, privateId, Saved: false, null, null, [], RestoresTabs: true));
        Assert.False(app.Query(new WindowCloseQuits(frame)));
        Assert.False(app.Query(new WindowCloseQuits(privateFrame)));
        Assert.Empty(app.Send(new CloseBorrowedWindow(privateFrame)).OfType<WorkspaceClosed>());

        var closed = app.Send(new CloseBorrowedWindow(frame));
        Assert.Contains(new WindowClosed(frame), closed);
        Assert.Contains(new WorkspaceClosed(workspaceId), closed);
        Assert.True(app.Query(new WindowCloseQuits(privateFrame)));
        Assert.DoesNotContain(app.Workspace(ownerId).Current.Spaces[0].Tabs, item => item.Id == tab);
    }
}
