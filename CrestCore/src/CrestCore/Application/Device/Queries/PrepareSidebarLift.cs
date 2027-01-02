using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// The picks a sidebar lift carries after any pins released from a mixed
/// selection are taken out, the released pin ids in sidebar order, and the
/// targets the surviving selection can reach. Source is the row to lift,
/// null when the pressed row was let go. Rows are what leaves the list.
/// AfterRelease is the selection to keep even if the lift is cancelled.
public sealed record PreparedSidebarLift(SelectedTabs Picks, IReadOnlyList<Guid> ReleasedPinIds,
    DropTargetList Targets, SidebarLiftSource? Source, IReadOnlyList<CarryRowId> Rows, SidebarSelection? AfterRelease);

#endregion

/// Prepares one sidebar lift on a single captured session basis: previews the
/// picks, releases pinned tabs mixed with other tabs or folders, refuses a
/// pressed released pin with `PinnedTabsDragAlone`, and discovers the targets
/// the surviving lift can reach. Refresh after outline, tab, folder, Space
/// order, Space deletion, Space access or window changes.
[RefreshedBy(
    typeof(SidebarChanged),
    typeof(TabsChanged),
    typeof(FoldersChanged),
    typeof(SpacesChanged),
    typeof(WorkspaceChanged),
    typeof(SpaceSettingsChanged),
    typeof(SpaceLockChanged),
    typeof(WindowChanged),
    typeof(WindowClosed),
    typeof(WorkspaceClosed))]
public sealed record PrepareSidebarLift(Guid WorkspaceId, Guid WindowId, Guid SpaceId, Guid ProfileId,
    CarriedItem Pressed, SidebarSelection? Picks = null) : Query<PreparedSidebarLift> {
    #region Actions - Answering

    internal override PreparedSidebarLift Answer(CrestApp app) => app.Device.PrepareLift(this, app.Pages);

    /// Pressing an unselected row takes only that row. Every selected
    /// member of a split still names its own tab.
    internal SelectedTabs Preview(SpaceState space) {
        var rows = Picks?.Picked ?? Pressed.Picks;
        return SelectionPreview.Answer(space, [.. rows.Where(row => !row.Kind.OpensList).Select(row => row.Id)],
            [.. rows.Where(row => row.Kind.OpensList).Select(row => row.Id)]);
    }

    #endregion
}
