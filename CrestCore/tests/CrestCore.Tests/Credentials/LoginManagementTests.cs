using System.Globalization;

using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

public sealed partial class BrowserContractsTests {
    #region Actions - Password management

    [Fact]
    public void ManagedLoginsKeepGroupOwnershipAndRejectStaleSelections() {
        using var host = new LoginPageTestHost(WorkspaceKind.Persistent);
        var manager = new LoginManagement(host.App, host.Profile.Vault, host.Window);
        byte[] password = "password"u8.ToArray();
        LoginManagementFilter all = new("", "name", "");

        Assert.Equal(LoginVaultStatus.Success, manager.Save(host.Space, null, "alpha.test", "One", password));
        Assert.Equal(LoginVaultStatus.Success, manager.Save(host.OtherSpace, null, "http://beta.test", "Two", password));
        var first = Assert.Single(manager.List(host.Space, all).Records);
        Assert.Equal(host.Space, first.Owner);
        Assert.DoesNotContain("reused", first.Concerns);

        host.App.Send(new JoinSpace(host.Workspace, host.OtherSpace, host.Space));
        Assert.Equal(2, manager.List(host.OtherSpace, all with { Concern = "reused" }).Records.Count);
        var second = Assert.Single(manager.List(host.OtherSpace, all with { Search = " beta " }).Records);
        Assert.Contains("weak", second.Concerns);
        Assert.Contains("insecureSite", second.Concerns);
        var version = new LoginVaultRevision(second.Id, second.Owner, long.Parse(second.Revision, CultureInfo.InvariantCulture));

        Assert.Equal(LoginVaultStatus.Success, manager.Move(host.OtherSpace, [version], host.Space));
        Assert.Equal(LoginVaultStatus.StaleRevision, manager.Remove(host.OtherSpace, [version]));
        var moved = Assert.Single(manager.List(host.OtherSpace, all with { Search = "Two" }).Records);
        Assert.Equal(host.Space, moved.Owner);

        host.App.Send(new CloseWindow(host.Window));
        Assert.False(manager.List(host.Space, all).Available);
        Assert.Equal(LoginVaultStatus.StaleRevision, manager.RemoveUnreadable(host.Space));
    }

    #endregion
}
