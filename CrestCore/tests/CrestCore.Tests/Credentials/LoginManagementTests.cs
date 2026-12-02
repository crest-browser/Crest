using System.Globalization;
using System.Text.Json;
using System.Text.Json.Serialization.Metadata;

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

    [Fact]
    public void ManagedNotesAndAddedSitesStayWithTheRecordAndOnlyExactSitesFill() {
        using var host = new LoginPageTestHost(WorkspaceKind.Persistent);
        var manager = new LoginManagement(host.App, host.Profile.Vault, host.Window);
        var password = "invented-alias-password"u8.ToArray();
        const string note = "invented-private-note";
        var alias = new CredentialOrigin("https", "other.test", 8443);
        Assert.Equal(LoginVaultStatus.Success, manager.Save(host.Space, null, "first.test", "Test Login", password,
            new(note, "https://other.test:8443\nfirst.test\nhttps://other.test:8443")));

        var list = manager.List(host.Space, new("other.test", "name", ""));
        var record = Assert.Single(list.Records);
        Assert.True(record.HasNotes);
        Assert.Equal(new[] { alias.Spelling }, record.AdditionalSites);
        var json = new JsonSerializerOptions { TypeInfoResolver = new DefaultJsonTypeInfoResolver() };
        Assert.DoesNotContain(note, JsonSerializer.Serialize(list, json), StringComparison.Ordinal);
        var version = new LoginVaultRevision(record.Id, record.Owner, long.Parse(record.Revision, CultureInfo.InvariantCulture));
        Assert.Equal(LoginVaultStatus.Success, manager.Read(host.Space, version, (descriptor, _) => {
            Assert.Equal(note, descriptor.Notes);
            Assert.Equal(alias, Assert.Single(descriptor.Sites));
            return LoginVaultStatus.Success;
        }));

        var context = host.OpenPage(host.Space, alias);
        var focus = LoginFacts(CredentialCaptureEvent.Focus) with { FrameOrigin = alias, TopLevelOrigin = alias };
        Assert.Equal(LoginVaultStatus.Success, host.Session.OfferFill(context, VaultLoginTarget, focus, out _));
        var differentPort = alias with { Port = 443 };
        context = host.Navigate(context, differentPort, "different-site");
        Assert.Equal(LoginVaultStatus.NoOffer, host.Session.OfferFill(context, VaultLoginTarget,
            focus with { FrameOrigin = differentPort, TopLevelOrigin = differentPort }, out _));
    }

    [Fact]
    public void HostedPasswordManagementRequiresNativeVerificationForTheCurrentSpaceRequest() {
        using var host = new LoginPageTestHost(WorkspaceKind.Persistent);
        var manager = new LoginManagement(host.App, host.Profile.Vault, host.Window);
        var owned = host.App.OpenHostedLogins(host.Window, Path.GetDirectoryName(host.Profile.FilePath)!);
        using var loginPage = owned.Page;
        var all = new LoginManagementFilter("", "name", "");
        Assert.Equal(LoginVaultStatus.Success, manager.Save(host.Space, null, "locked.test", "Test Login", "invented"u8.ToArray()));
        host.App.Send(new SetSpaceAccess(host.Workspace, host.Space, SpaceAccessPolicy.DeviceOwnerAuthentication));
        Assert.False(manager.List(host.Space, all).Available);

        var request = Guid.NewGuid();
        host.App.Send(new BeginUnlockingSpace(host.Workspace, host.Space, request));
        host.App.Send(new FinishUnlockingSpace(host.Space, request, Authenticated: true));
        Assert.False(manager.List(host.Space, all).Available);
        Assert.False(manager.AttestUnlock(host.Space, request));

        request = Guid.NewGuid();
        host.App.Send(new BeginUnlockingSpace(host.Workspace, host.Space, request));
        Assert.NotNull(manager.PendingUnlockName(host.Space, request));
        Assert.False(manager.AttestUnlock(host.OtherSpace, request));
        Assert.True(manager.AttestUnlock(host.Space, request));
        host.App.Send(new FinishUnlockingSpace(host.Space, request, Authenticated: true));
        var record = Assert.Single(manager.List(host.Space, all).Records);
        var version = new LoginVaultRevision(record.Id, record.Owner, long.Parse(record.Revision, CultureInfo.InvariantCulture));
        Assert.Equal(LoginVaultStatus.Success, manager.Read(host.Space, version, (_, _) => LoginVaultStatus.Success));

        host.App.Send(new LockSpace(host.Space));
        Assert.False(manager.List(host.Space, all).Available);
        Assert.Equal(LoginVaultStatus.StaleRevision, manager.Read(host.Space, version, (_, _) => LoginVaultStatus.Success));
    }

    #endregion
}
