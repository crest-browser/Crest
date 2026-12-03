using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

public sealed partial class BrowserContractsTests {
    #region Actions - Hosted vault deletion

    [Fact]
    public void SpaceDeletionKeepsItsAuthorityUntilTheVaultHandsOverOrErasesItsLogins() {
        using var directory = new StorageDirectory();
        using var profile = new LoginVaultProfile();
        using var app = new CrestApp(new AppConfiguration(directory.Path, DevicePlatform.Windows));
        var vault = profile.Vault;
        app.RegisterHostedLoginVault(profile.Root, profile.Protection);
        Assert.False(app.HasNativeLoginTestSession);
        Assert.False(File.Exists(profile.FilePath));

        app.Send(new AdoptLegacySession(new(null, null, [], null), Seed: null));
        var (workspace, _) = TestWorkspaces.OpenStored(app);
        var authority = app.Workspace(workspace);
        var sourceSpace = Assert.Single(authority.Current.Spaces).Id;
        var successor = Guid.NewGuid();
        var window = Guid.NewGuid();
        app.Send(new OpenWindow(window, workspace, false, null, sourceSpace, [], RestoresTabs: true));
        app.Send(new CreateSpace(workspace, window, successor));

        var unrelated = Guid.NewGuid();
        app.Send(new CreateSpace(workspace, window, unrelated));

        var password = "invented-handover-password"u8.ToArray();
        const string note = "invented-handover-note";
        const string code = "otpauth://totp/Fixture?secret=JBSWY3DPEHPK3PXP";
        var descriptor = new LoginVaultDescriptor(VaultLoginOrigin, "Fixture", null, 11, 12, null, 12, Notes: note, OneTimeCodeLink: code);
        var source = Assert.IsType<LoginVaultRevision>(vault.Create(sourceSpace, descriptor, password).Version);
        var existing = Assert.IsType<LoginVaultRevision>(vault.Create(successor, descriptor, "different"u8.ToArray()).Version);
        var orphan = Assert.IsType<LoginVaultRevision>(vault.Create(Guid.NewGuid(), descriptor, "unassigned"u8.ToArray()).Version);
        var billing = new AddressRecord(Guid.NewGuid(), "Fixture", "", "", "", "", ["12 Imaginary Lane"], "Example City",
            "", "00000", "US", "", "");
        var card = new CardRecord(Guid.NewGuid(), "Fixture", "Fixture", "4242424242424242", 8, 2029, null, billing.Id);
        Assert.Equal(LoginVaultStatus.Success, vault.SaveAddress(billing, 0));
        Assert.Equal(LoginVaultStatus.Success, vault.SaveCard(card, 0));

        var shadow = TestWorkspaces.Opened(app.Send(new OpenWorkspace(WorkspaceKind.Persistent, authority.Current)));
        var shadowDeletion = Guid.NewGuid();
        app.Send(new BeginDeletingSpace(shadow, Guid.Empty, sourceSpace, shadowDeletion));
        foreach (var erased in app.Workspace(shadow).Current.PendingDeletion(sourceSpace)!.Erasing)
            app.Send(new DeleteProfileData(Guid.NewGuid(), erased, Ephemeral: false));
        app.Send(new FinishDeletingSpace(shadow, Guid.Empty, sourceSpace, shadowDeletion));
        Assert.Equal(source, Assert.Single(vault.Inventory([sourceSpace]).Entries).Version);

        app.Send(new JoinSpace(workspace, successor, sourceSpace));
        var operation = Guid.NewGuid();
        app.Send(new BeginDeletingSpace(workspace, window, sourceSpace, operation, successor));
        var finish = new FinishDeletingSpace(workspace, window, sourceSpace, operation);
        Assert.IsType<WrongDeletionOperation>(Assert.Throws<Rejected>(() => app.Send(finish with { OperationId = Guid.NewGuid() })).Rejection);

        LoginVaultHeader header;
        using (var database = profile.Connect()) {
            header = Assert.IsType<LoginVaultHeader>(database.ReadLoginVault());
            database.Execute("UPDATE vault_key SET wrapped_key = randomblob(length(wrapped_key))");
        }
        Assert.IsType<SpaceDataNotErased>(Assert.Throws<Rejected>(() => app.Send(finish)).Rejection);
        Assert.NotNull(authority.Current.PendingDeletion(sourceSpace));
        using (var database = profile.Connect()) {
            Assert.Equal(source, database.ReadLoginRow(source.Id)?.Version);
            database.Execute($"UPDATE vault_key SET wrapped_key = X'{Convert.ToHexString(header.WrappedKey)}'");
        }

        app.Send(finish);
        Assert.Null(authority.Current.PendingDeletion(sourceSpace));
        var moved = source with { Owner = successor, Revision = source.Revision + 1 };
        var manager = new LoginManagement(app, profile.Reopen(), window);
        Assert.Equal(LoginVaultStatus.StaleRevision, manager.Read(unrelated, moved, (_, _) => throw new InvalidOperationException()));
        Assert.Equal(LoginVaultStatus.Success, manager.Read(successor, moved, (received, bytes) => {
            Assert.Equal(descriptor, received);
            Assert.True(bytes.SequenceEqual(password));
            return LoginVaultStatus.Success;
        }));
        Assert.Equal(LoginVaultStatus.Success, vault.Read(existing, (_, bytes) => bytes.SequenceEqual("different"u8)
            ? LoginVaultStatus.Success : LoginVaultStatus.BadRecord));
        Assert.Equal(LoginVaultStatus.Success, vault.FinishSpaceDeletion(sourceSpace, successor, successorExists: true));

        var remove = Guid.NewGuid();
        app.Send(new BeginDeletingSpace(workspace, window, successor, remove));
        foreach (var erased in authority.Current.PendingDeletion(successor)!.Erasing)
            app.Send(new DeleteProfileData(Guid.NewGuid(), erased, Ephemeral: false));
        using (var database = profile.Connect())
            database.Execute("UPDATE vault_key SET wrapped_key = randomblob(length(wrapped_key))");
        app.Send(new FinishDeletingSpace(workspace, window, successor, remove));

        using var kept = profile.Connect();
        Assert.Null(kept.ReadLoginRow(source.Id));
        Assert.Null(kept.ReadLoginRow(existing.Id));
        Assert.Equal(orphan, kept.ReadLoginRow(orphan.Id)?.Version);
        Assert.Equal(Guid.Empty, kept.ReadLoginRow(billing.Id)?.Version.Owner);
        Assert.Equal(Guid.Empty, kept.ReadLoginRow(card.Id)?.Version.Owner);
        Assert.Equal(header.Id, kept.ReadLoginVault()?.Id);
    }

    #endregion
}
