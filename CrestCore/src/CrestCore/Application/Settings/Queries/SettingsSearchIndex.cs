using CrestCore.Application;

namespace CrestCore.Contracts;

/// Every group the Settings search field can open, in the workspace
/// `WorkspaceId` names, on a system that offers `SystemFeatures`: each group
/// of every destination's page this device offers, as `SettingsPageContent`
/// answers it, and, where `SpaceId` names a Space, each group of that Space's
/// page, as `SettingsSpaceTabContent` answers it. A group shows here exactly
/// when its page would show it now, so search never opens a group the page
/// does not have. Refused with `UnknownWorkspace` for a workspace this device
/// does not hold, and `UnknownSpace` for a Space the workspace does not hold.
[RefreshedBy(
    typeof(AppPreferencesChanged),
    typeof(DeviceAppearanceChanged),
    typeof(DownloadPreferencesChanged),
    typeof(EnginesChanged),
    typeof(FilterListsChanged),
    typeof(LinkPreferencesChanged),
    typeof(PagePreferencesChanged),
    typeof(SearchCatalogChanged),
    typeof(ShortcutsChanged),
    typeof(SiteContentBlockingChanged),
    typeof(SitePermissionsChanged),
    typeof(SpaceSettingsChanged),
    typeof(SpacesChanged),
    typeof(WorkspaceChanged),
    typeof(WorkspaceClosed),
    typeof(WorkspaceOpened))]
public sealed record SettingsSearchIndex(Guid WorkspaceId, IReadOnlyList<OperatingSystemFeature> SystemFeatures,
    Guid? SpaceId = null) : Query<SettingsSearchIndexAnswer> {
    #region Actions - Answering

    internal override SettingsSearchIndexAnswer Answer(CrestApp app) {
        var catalog = new SettingsCatalog().Answer(app);
        var context = SettingsPageContext.Create(app, WorkspaceId, SystemFeatures);
        IEnumerable<SettingsSearchEntry> entries = catalog.Offered.SelectMany(destination => destination.SearchEntries(context));
        if (SpaceId is { } spaceId) {
            var spaceContext = SettingsPageContext.Create(app, WorkspaceId, SystemFeatures, spaceId);
            entries = entries.Concat(catalog.SpaceTabs.SelectMany(tab => tab.SearchEntries(spaceContext)));
        }
        return new([.. entries]);
    }

    #endregion
}
