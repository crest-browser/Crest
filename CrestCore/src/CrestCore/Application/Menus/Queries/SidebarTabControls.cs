using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// A tab's trailing button and its middle-click action, when offered.
public sealed record SidebarTabControl(Guid TabId, SidebarTabAction? Button, SidebarTabAction? MiddleClick);

#endregion

/// The dismissal controls for the tabs shown in one sidebar. The shell
/// reports residency only for native views, which have no core engine page.
public sealed record SidebarTabControls(Guid WorkspaceId, Guid WindowId, Guid SpaceId, IReadOnlyList<Guid> ResidentNativeTabIds)
    : Query<IReadOnlyList<SidebarTabControl>> {
    #region Actions - Answering

    internal override IReadOnlyList<SidebarTabControl> Answer(CrestApp app) {
        if (MenuSpace.Presented(app, WorkspaceId, WindowId, SpaceId) is not { } space) return [];
        var loaded = app.Pages.LoadedTabs(WorkspaceId, WindowId);
        var native = ResidentNativeTabIds.ToHashSet();
        var preferences = space.Workspace.Preferences(space.Session);
        List<SidebarTabControl> controls = [];
        foreach (var tab in space.Space.Tabs) {
            var resident = loaded.Contains(tab.Id) || IsNativeResident(tab, native.Contains(tab.Id));
            var button = tab.Placement.Button(resident, preferences.UnloadedSavedTabsStay);
            var middle = tab.Placement.MiddleClick(resident);
            if (button is not null || middle is not null) controls.Add(new(tab.Id, button, middle));
        }
        return controls;
    }

    internal static bool IsNativeResident(TabState tab, bool resident) => resident && tab.NativeContent is not null;

    #endregion
}
