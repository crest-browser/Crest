namespace CrestCore.Application;

public sealed partial class CrestApp {
    #region Variables

    /// The native test profile keeps subscription scriptlets out of pages that can receive a login.
    internal bool HasNativeLoginTestSession { get; private set; }

    #endregion

    #region Actions - Credential hosting

    /// Composes a native-only page session over the host's local profile root.
    /// The host must select the root and own its ACLs, including in isolated sessions.
    internal LoginPageSession OpenLoginPageSession(Guid windowId, string profileRoot) {
        lock (Gate) {
            var session = new LoginPageSession(this, new LoginVault(profileRoot, OperatingSystem.IsWindows()
                ? new WindowsLoginVaultProtection() : new UnavailableLoginVaultProtection()), windowId);
            HasNativeLoginTestSession = true;
            return session;
        }
    }

    #endregion
}
