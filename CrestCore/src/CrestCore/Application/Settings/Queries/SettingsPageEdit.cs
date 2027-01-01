using CrestCore.Application;

namespace CrestCore.Contracts;

/// Resolves an edit from a rendered form against its live rows. The host
/// supplies the page, window and system features it used to read the page,
/// and presents any confirmation itself.
public sealed record SettingsPageEdit(SettingsDestination Destination, Guid WorkspaceId, Guid WindowId, Intent Edit,
    IReadOnlyList<OperatingSystemFeature>? SystemFeatures = null) : Query<SettingsPageEditAnswer> {
    #region Actions - Answering

    internal override SettingsPageEditAnswer Answer(CrestApp app) {
        var context = SettingsPageContext.Create(app, WorkspaceId, SystemFeatures ?? [], windowId: WindowId);
        return new(Destination.Offering(context, Edit));
    }

    #endregion
}

public sealed record SettingsPageEditAnswer(SettingsCommit? Change);
