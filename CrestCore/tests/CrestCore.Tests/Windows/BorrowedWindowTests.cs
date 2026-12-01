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

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void RemovedTransientFrameDropsItsPagesAndLeavesTheBrowserAsTheLastWindow(bool isPrivate) {
        using var app = new CrestApp(new AppConfiguration(null, DevicePlatform.Windows));
        var binding = new RecordingEngine();
        var engine = app.RegisterEngine(new EngineRegistration(EngineKind.Chromium, EngineCapability.Required, IsDefault: true),
            binding.Run);
        var ownerId = TestWorkspaces.Open(app, SavedSession().Document["session"]!);
        var space = app.Workspace(ownerId).Current.Spaces[0];
        var browser = Guid.NewGuid();
        app.Send(new OpenWindow(browser, ownerId, Saved: false, null, space.Id, [], RestoresTabs: false));
        var frame = Guid.NewGuid();
        var opened = isPrivate
            ? app.Send(new OpenPrivateWindowWorkspace(frame))
            : app.Send(new OpenBorrowedWindow(frame, ownerId, space.Id, space.ProfileId));
        var workspace = Assert.Single(opened.OfType<WorkspaceOpened>());
        var transientSpace = Assert.Single(workspace.Session.Spaces);
        if (isPrivate) app.Send(new OpenWindow(frame, workspace.WorkspaceId, Saved: false, null, null, [], RestoresTabs: false));
        var page = Guid.NewGuid();
        app.Send(new OpenPage(page, workspace.WorkspaceId, transientSpace.Id, null, frame));
        app.Report(engine, new PageCreated(page));
        Assert.False(app.Query(new WindowCloseQuits(browser)));

        var closed = app.TransientFrameRemoved(frame);
        Assert.Contains(new PageRemoved(page), closed);
        Assert.Contains(new WindowClosed(frame), closed);
        Assert.Contains(new WorkspaceClosed(workspace.WorkspaceId), closed);
        Assert.Null(app.Device.Attached(workspace.WorkspaceId));
        Assert.True(app.Query(new WindowCloseQuits(browser)));
        Assert.Empty(app.TransientFrameRemoved(frame).OfType<WorkspaceClosed>());
        Assert.NotNull(app.Device.Attached(ownerId));
    }
}
