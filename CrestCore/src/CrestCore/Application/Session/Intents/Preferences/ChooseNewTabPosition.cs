namespace CrestCore.Contracts;

/// Chooses where among the open tabs a new tab the person opens goes.
public sealed record ChooseNewTabPosition(Guid WorkspaceId, NewTabPosition Position) : AppPreferenceIntent(WorkspaceId) {
    #region Actions - Changing

    internal override AppPreferences Changed(AppPreferences preferences) => preferences with { NewTabPosition = Position };

    #endregion
}
