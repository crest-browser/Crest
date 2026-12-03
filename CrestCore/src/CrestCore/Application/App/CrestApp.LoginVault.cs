using CrestCore.Contracts;

namespace CrestCore.Application;

public sealed partial class CrestApp {
    #region Variables

    private LoginVault? hostedLoginVault;
    private readonly HashSet<Guid> blockedVaultSuccessors = [];

    /// Pages that can receive a login use only the protected scriptlet filter.
    internal bool HasNativeLoginTestSession { get; private set; }

    #endregion

    #region Actions - Credential hosting

    /// Registers local vault maintenance without opening the vault or enabling access.
    internal void RegisterHostedLoginVault(string profileRoot, ILoginVaultProtection? protection = null) {
        lock (Gate) {
            if (hostedLoginVault is null) {
                var vault = new LoginVault(profileRoot, protection ?? (OperatingSystem.IsWindows()
                    ? new WindowsLoginVaultProtection() : new UnavailableLoginVaultProtection()));
                hostedLoginVault = vault;
                if (storage is { } target && vault.UsesStorageDirectory(target.Directory))
                    RecoverVaultDeletions(target, vault);
            } else if (!hostedLoginVault.UsesRoot(profileRoot)) {
                throw new ArgumentException("The host has already registered a different vault root.");
            }
        }
    }

    /// Composes a native-only page session over the host's local profile root.
    /// The host must select the root and own its ACLs, including in isolated sessions.
    internal (LoginPageSession Page, LoginManagement Management, HostedAddressSession Addresses, HostedCardSession Cards,
        HostedHttpAuthentication HttpAuthentication)
        OpenHostedLogins(
        Guid windowId, string profileRoot) {
        lock (Gate) {
            RegisterHostedLoginVault(profileRoot);
            var vault = hostedLoginVault!;
            access.RequireNativeVerification();
            HasNativeLoginTestSession = true;
            var management = new LoginManagement(this, vault, windowId);
            return (new(this, vault, windowId), management, new(this, vault, windowId, management),
                new(this, vault, windowId, management), new(this, vault, windowId));
        }
    }

    #endregion

    #region Actions - Space deletion

    // Only the session on disk owns the host vault. A workspace opened from
    // a seed can contain the same identities without owning those credentials.
    internal Action<SessionState>? VaultCleanup(NativeSessionAuthority workspace, Guid spaceId) =>
        ReferenceEquals(workspace, storedSession) && hostedLoginVault is { } vault
            ? session => CleanUpLoginVault(vault, session, spaceId) : null;

    private void CleanUpLoginVault(LoginVault vault, SessionState session, Guid spaceId) {
        var deletion = session.PendingDeletion(spaceId)!;
        if (blockedVaultSuccessors.Contains(spaceId) || vault.FinishSpaceDeletion(spaceId, deletion.SuccessorId,
                deletion.SuccessorId is { } successor && session.Space(successor) is not null,
                completed: vaultId => storage?.CompletedVaultDeletion(deletion.Id, vaultId)) != LoginVaultStatus.Success)
            throw new Rejected(new SpaceDataNotErased(spaceId));
    }

    /// An older binary can finish the session deletion while leaving the
    /// receipt and the vault rows. Resume only this file's recorded work.
    private void RecoverVaultDeletions(SessionStorage target, LoginVault vault) {
        var (persisted, receipts) = target.RegisterVaultRecovery(vault);
        if (persisted is null || storedSession?.Current is not { } session) return;
        foreach (var operations in receipts.Where(receipt => receipt.SourceRemoved(persisted)).GroupBy(receipt => receipt.Space)) {
            if (operations.Skip(1).Any()) {
                foreach (var conflicting in operations)
                    if (conflicting.CanReplay(persisted) && conflicting.CanReplay(session) && conflicting.Successor is { } possible)
                        blockedVaultSuccessors.Add(possible);
                continue;
            }
            var receipt = operations.First();
            if (!receipt.CanReplay(persisted) || !receipt.CanReplay(session)) continue;
            if (vault.FinishSpaceDeletion(receipt.Space, receipt.Successor, successorExists: true,
                    expectedVault: receipt.Vault) != LoginVaultStatus.Success) {
                if (receipt.Successor is { } successor) blockedVaultSuccessors.Add(successor);
                continue;
            }
            try {
                target.RetireVaultDeletion(receipt);
            } catch (StorageException) {
                // The vault commit is durable. Retry retiring it next launch.
            }
        }
    }

    #endregion
}
