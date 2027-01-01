using CrestCore.Application;

namespace CrestCore.Contracts;

/// Resolves an edit from a rendered form against its live rows. The host
/// supplies the page and window and presents any confirmation itself.
public sealed record SettingsPageEdit(SettingsDestination Destination, Guid WorkspaceId, Guid WindowId, Intent Edit)
    : Query<SettingsPageEditAnswer> {
    #region Actions - Answering

    internal override SettingsPageEditAnswer Answer(CrestApp app) {
        var context = SettingsPageContext.Create(app, WorkspaceId, [], windowId: WindowId);
        return new(Destination.Offering(context, Edit));
    }

    #endregion
}

public sealed record SettingsPageEditAnswer(SettingsCommit? Change);
