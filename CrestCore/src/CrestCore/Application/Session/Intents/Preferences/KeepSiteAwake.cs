using CrestCore.Application;

namespace CrestCore.Contracts;

/// Keeps the tabs of `Site` awake, or lets them sleep again. `Site` is a host
/// or an address the person typed; its subdomains follow it. Text that names
/// no host changes nothing.
public sealed record KeepSiteAwake(Guid WorkspaceId, string Site, bool KeepsAwake) : SessionIntent(WorkspaceId) {
    #region Actions - Session

    internal override SessionEdit? Edit(NativeSessionAuthority workspace, SessionTurn turn) {
        workspace.RequirePreferenceOwner();
        if (AppPreferences.AwakeSite(Site) is not { } site) return null;
        return workspace.Preferred(turn.Basis, workspace.Preferences(turn.Basis).KeepingAwake(site, KeepsAwake));
    }

    #endregion
}
