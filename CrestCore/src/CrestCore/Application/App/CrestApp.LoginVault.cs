namespace CrestCore.Application;

public sealed partial class CrestApp {
    #region Variables

    /// Pages that can receive a login use only the protected scriptlet filter.
    internal bool HasNativeLoginTestSession { get; private set; }

    #endregion

    #region Actions - Credential hosting

    /// Composes a native-only page session over the host's local profile root.
    /// The host must select the root and own its ACLs, including in isolated sessions.
    internal (LoginPageSession Page, LoginManagement Management) OpenHostedLogins(Guid windowId, string profileRoot) {
        lock (Gate) {
            var vault = new LoginVault(profileRoot, OperatingSystem.IsWindows()
                ? new WindowsLoginVaultProtection() : new UnavailableLoginVaultProtection());
            access.RequireNativeVerification();
            HasNativeLoginTestSession = true;
            return (new(this, vault, windowId), new(this, vault, windowId));
        }
    }

    #endregion
}
