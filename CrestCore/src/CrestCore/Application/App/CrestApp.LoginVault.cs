namespace CrestCore.Application;

public sealed partial class CrestApp {
    #region Actions - Credential hosting

    /// Composes a native-only page session over the host's local profile root.
    /// The host must select the root and own its ACLs, including in isolated sessions.
    internal LoginPageSession OpenLoginPageSession(Guid windowId, string profileRoot) =>
        new(this, new LoginVault(profileRoot, OperatingSystem.IsWindows()
            ? new WindowsLoginVaultProtection() : new UnavailableLoginVaultProtection()), windowId);

    #endregion
}
