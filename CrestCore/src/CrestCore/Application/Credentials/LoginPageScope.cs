using CrestCore.Contracts;
using CrestCore.Domain;

namespace CrestCore.Application;

/// The visible, unlocked Space and its group, read from the core's current
/// state. Engine facts may narrow this scope but never choose a vault owner.
internal sealed record LoginPageScope(Guid WorkspaceId, Guid SpaceId, Guid ProfileId, Guid TabId, string SpaceLabel,
    CredentialOrigin Origin, IReadOnlyList<Guid> Owners) {
    #region Actions - Access

    internal static LoginPageScope? Current(CrestApp app, LoginPageContext context, CredentialUse use) {
        if (!context.IsForeground || !context.HasPrivateCredentialChannel || context.PasswordsHandledElsewhere || !context.Frame.IsMainFrame
            || string.IsNullOrEmpty(context.Frame.Id)) return null;
        if (SiteControlTarget.VisiblePage(app, context.WindowId, context.PageId) is not { TabId: { } tabId } page
            || page.SiteControlOrigin is not { } committed || !page.HasSecureCommittedConnection
            || app.Device.OnScreen(context.WindowId) is not { } shown || !shown.TabIds.Contains(tabId)) return null;

        var origin = new CredentialOrigin(context.Frame.Protocol, context.Frame.Host, context.Frame.Port);
        if (origin.Scheme != WebScheme.Https.Name || !origin.IsValid || new SiteOrigin(origin.Scheme, origin.Host, origin.Port) != committed)
            return null;

        var workspace = app.Workspace(page.WorkspaceId);
        if (!workspace.Kind.KeepsFile || workspace.IsPrivateBrowsing) return null;
        var session = workspace.Current;
        if (session.ViewedSpace(page.SpaceId) is not { } space || page.ProfileId != space.ProfileId) return null;
        var access = new CredentialAccess(workspace.WorkspaceId, space.Id, use, origin).Answer(app);
        if (access.Refusal is not null) return null;
        foreach (var owner in access.Vaults) {
            if (session.ViewedSpace(owner) is not { } member || workspace.IsDeleting(owner) || workspace.IsLocked(member)
                || member.Settings.RequiresAuthentication && !context.NativeSpaceGrants.Contains(new(owner, member.OwnProfileId)))
                return null;
        }
        return new(page.WorkspaceId, space.Id, space.ProfileId, tabId, session.KnownSpace(access.Vaults[0]).Settings.Name, origin, access.Vaults);
    }

    internal bool SameAssignment(LoginPageScope other) => WorkspaceId == other.WorkspaceId && SpaceId == other.SpaceId
        && ProfileId == other.ProfileId && TabId == other.TabId && Origin == other.Origin && Owners.SequenceEqual(other.Owners);

    #endregion
}
