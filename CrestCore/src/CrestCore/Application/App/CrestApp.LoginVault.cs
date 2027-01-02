using CrestCore.Contracts;

namespace CrestCore.Application;

public sealed partial class CrestApp {
    #region Types

    /// A native edit returns no change batch. Wake the host after releasing the lock,
    /// and only for a committed write, including an import or a confirmed fill.
    internal ref struct PasswordEdit(CrestApp app, LoginVault vault) {
        #region Variables

        private Lock.Scope held = app.Gate.EnterScope();
        private readonly long before = vault.Revision;

        #endregion

        #region Actions - Lifetime

        public void Dispose() {
            bool changed = vault.Revision != before;
            held.Dispose();
            if (changed) app.Announce(new PasswordsChanged());
        }

        #endregion
    }

    #endregion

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
            BindHostedLoginVault(profileRoot, protection, requiresStorage: true);
        }
    }

    /// Composes a native-only page session over the host's local profile root.
    /// The host must select the root and own its ACLs, including in isolated sessions.
    internal (LoginPageSession Page, LoginManagement Management, HostedAddressSession Addresses, HostedCardSession Cards,
        HostedHttpAuthentication HttpAuthentication)
        OpenHostedLogins(
        Guid windowId, string profileRoot) {
        lock (Gate) {
            var vault = BindHostedLoginVault(profileRoot, protection: null, requiresStorage: false);
            access.RequireNativeVerification();
            HasNativeLoginTestSession = true;
            var management = new LoginManagement(this, vault, windowId);
            return (new(this, vault, windowId), management, new(this, vault, windowId, management),
                new(this, vault, windowId, management), new(this, vault, windowId));
        }
    }

    private LoginVault BindHostedLoginVault(string profileRoot, ILoginVaultProtection? protection, bool requiresStorage) {
        if (requiresStorage && storage is null)
            throw new ArgumentException("Vault maintenance requires a stored session.");
        if (hostedLoginVault is { } registered) {
            if (!registered.UsesRoot(profileRoot))
                throw new ArgumentException("The host has already registered a different vault root.");
            return registered;
        }

        var vault = new LoginVault(profileRoot, protection ?? (OperatingSystem.IsWindows()
            ? new WindowsLoginVaultProtection() : new UnavailableLoginVaultProtection()));
        if (storage is { } target) {
            if (!vault.UsesStorageDirectory(target.Directory))
                throw new ArgumentException("The host vault and session storage must use the same profile root.");
            RecoverVaultDeletions(target, vault);
        }
        hostedLoginVault = vault;
        return vault;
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
        try {
            if (!blockedVaultSuccessors.Contains(spaceId)
                && storage?.FinishVaultDeletion(vault, session, deletion) == LoginVaultStatus.Success) return;
        } catch (StorageException) {
            // An unreadable checkpoint cannot authorize a vault mutation.
        }
        throw new Rejected(new SpaceDataNotErased(spaceId));
    }

    /// An older binary can finish the session deletion while leaving the
    /// receipt and the vault rows. Resume only this file's recorded work.
    private void RecoverVaultDeletions(SessionStorage target, LoginVault vault) {
        var (persisted, receipts) = target.RegisterVaultRecovery(vault);
        if (persisted is null || storedSession?.Current is not { } session) return;
        var removed = receipts.Where(receipt => receipt.SourceRemoved(persisted) || receipt.SourceRemoved(session)).ToArray();
        var bySource = removed.ToLookup(receipt => receipt.Space);
        var bySuccessor = removed.ToLookup(receipt => receipt.Successor);
        var visited = new HashSet<Guid>();
        var liveProfiles = persisted.Spaces.Concat(session.Spaces).Select(space => space.OwnProfileId).ToHashSet();
        foreach (var source in bySource) {
            if (!visited.Add(source.Key)) continue;
            var component = new List<VaultDeletionReceipt>();
            var pending = new Stack<Guid>();
            pending.Push(source.Key);
            while (pending.TryPop(out var space)) {
                foreach (var receipt in bySource[space]) {
                    component.Add(receipt);
                    if (receipt.Successor is { } successor && bySource.Contains(successor) && visited.Add(successor))
                        pending.Push(successor);
                }
                foreach (var predecessor in bySuccessor[space])
                    if (visited.Add(predecessor.Space)) pending.Push(predecessor.Space);
            }

            var chain = RecordedVaultChain(component, persisted, session, liveProfiles);
            if (chain is not null) {
                try {
                    if (target.ReplayVaultDeletions(vault, chain)) continue;
                } catch (StorageException) {
                    // If the vault committed, a retry will only retire the receipts.
                }
            }
            foreach (var successor in component.Select(receipt => receipt.Successor).OfType<Guid>())
                blockedVaultSuccessors.Add(successor);
        }
    }

    /// A missing successor must itself have a unique receipt for its recorded
    /// profile. All operations that touch the vault must agree on its identity.
    private static List<VaultDeletionReceipt>? RecordedVaultChain(List<VaultDeletionReceipt> component,
        SessionState persisted, SessionState session, HashSet<Guid> liveProfiles) {
        var bySource = new Dictionary<Guid, VaultDeletionReceipt>();
        var profiles = new HashSet<Guid>();
        foreach (var receipt in component) {
            if (!receipt.SourceRemoved(persisted) || !receipt.SourceRemoved(session) || liveProfiles.Contains(receipt.Profile)
                || !profiles.Add(receipt.Profile) || !bySource.TryAdd(receipt.Space, receipt)) return null;
        }
        var successors = component.Select(receipt => receipt.Successor).OfType<Guid>().ToHashSet();
        var starts = component.Where(receipt => !successors.Contains(receipt.Space)).ToArray();
        if (starts.Length != 1) return null;

        var ordered = new List<VaultDeletionReceipt>(component.Count);
        var current = starts[0];
        while (ordered.Count < component.Count) {
            ordered.Add(current);
            if (current.Successor is not { } successor || !bySource.TryGetValue(successor, out var next)) {
                return ordered.Count == component.Count && current.HasRecordedSuccessor(persisted)
                    && current.HasRecordedSuccessor(session) ? ordered : null;
            }
            if (!current.LeadsTo(next)) return null;
            current = next;
        }
        return null;
    }

    #endregion
}
