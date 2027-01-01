using CrestCore.Application;

namespace CrestCore.Contracts;

/// The host binds the document to a Space and the profile it showed. Only a live, unlocked
/// Space may accept a change, and the row still determines whether confirmation is needed.
public sealed record SettingsSpaceTabEdit(SettingsSpaceTab Tab, Guid WorkspaceId, Guid SpaceId, Guid ProfileId, Intent Edit)
    : Query<SettingsPageEditAnswer> {
    #region Actions - Answering

    internal override SettingsPageEditAnswer Answer(CrestApp app) {
        var context = SettingsPageContext.Create(app, WorkspaceId, [], SpaceId);
        if (context.Space.ProfileId != ProfileId || context.Workspace.IsDeleting(SpaceId) || context.Workspace.IsLocked(context.Space))
            return new(null);
        return new(Tab.Offering(context, Edit));
    }

    #endregion
}
