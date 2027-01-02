using CrestCore.Application;

namespace CrestCore.Contracts;

/// Lists `Host` among the sites a person names as their own development work,
/// or takes it off. A listed site and its subdomains are local pages, as
/// localhost is. `Host` may be typed as an address; its scheme, port and path
/// are dropped. Refused with `InvalidDevelopmentHost` for text that names no
/// site, or once the list is full.
public sealed record SetDevelopmentSite(Guid WorkspaceId, string Host, bool IsListed) : AppPreferenceIntent(WorkspaceId) {
    #region Actions - Changing

    internal override AppPreferences Changed(AppPreferences preferences) =>
        preferences.WithDevelopmentSite(Host, IsListed) ?? throw new Rejected(new InvalidDevelopmentHost(Host));

    #endregion
}
