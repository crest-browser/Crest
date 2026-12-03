using CrestCore.Contracts;

namespace CrestCore.Application;

public sealed partial class CrestApp {
    #region Variables

    private LoginVault? hostedLoginVault;

    /// Pages that can receive a login use only the protected scriptlet filter.
    internal bool HasNativeLoginTestSession { get; private set; }

    #endregion

    #region Actions - Credential hosting

    /// Registers local vault maintenance without opening the vault or enabling access.
    internal void RegisterHostedLoginVault(string profileRoot, ILoginVaultProtection? protection = null) {
        lock (Gate) {
            if (hostedLoginVault is null) {
                hostedLoginVault = new LoginVault(profileRoot, protection ?? (OperatingSystem.IsWindows()
                    ? new WindowsLoginVaultProtection() : new UnavailableLoginVaultProtection()));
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
        // A pending predecessor has to hand over before we drop this link in
        // the chain, even when this Space is itself on its way out.
        if (session.SpaceDeletions.Any(pending => pending.SuccessorId == spaceId)
            || vault.FinishSpaceDeletion(spaceId, deletion.SuccessorId,
                deletion.SuccessorId is { } successor && session.Space(successor) is not null) != LoginVaultStatus.Success)
            throw new Rejected(new SpaceDataNotErased(spaceId));
    }

    #endregion
}
