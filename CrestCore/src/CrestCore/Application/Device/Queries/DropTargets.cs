using CrestCore.Application;

namespace CrestCore.Contracts;

/// Where a lift of `Selection` in a window's sidebar may drop, answered once as
/// the lift begins: the rule that refuses the lift, the lists and Spaces it may
/// reach, those of other Spaces the window presents beside the lift's
/// included, and whether it may join the cards on show. Each list or Space drop is
/// checked as the lift reaches it. A drop may still be refused when it lands,
/// since the session can change while the lift is held; its commit decides.
public sealed record DropTargets(Guid WorkspaceId, Guid WindowId, Guid SpaceId, TabSelection Selection) : Query<DropTargetList> {
    #region Actions - Answering

    /// Where a lift in a window's sidebar may drop: the lists and Spaces it
    /// may reach, and the cards on show, whose join is checked now. The lists
    /// and Spaces are checked as the lift reaches them.
    internal override DropTargetList Answer(CrestApp app) {
        var window = app.Device.Opened(WindowId);
        var authority = app.Device.Workspace(WorkspaceId);
        SessionState basis;
        try {
            lock (NativeSessionAuthority.Gate) basis = authority.IntentBasis();
        } catch (Rejected refused) {
            return new(refused.Rejection, [], [], Split: null, [], []);
        }
        return Discover(app.Device, window, authority, basis, WorkspaceId, WindowId, SpaceId, Selection, app.Clock.Now, app.Pages);
    }

    /// Where `selection` lifted in `window`'s sidebar over `spaceId` may drop
    /// on the captured `basis`.
    internal static DropTargetList Discover(Device device, Window window, NativeSessionAuthority authority, SessionState basis,
        Guid workspaceId, Guid windowId, Guid spaceId, TabSelection selection, DateTimeOffset now, Pages pages) {
        try {
            authority.CheckLift(basis, windowId, spaceId, selection);
        } catch (Rejected refused) {
            return new(refused.Rejection, [], [], Split: null, [], []);
        }
        var space = basis.Viewed(basis.KnownSpace(spaceId));
        Guid[] spaces = [.. Window.Showable(basis).Where(other => other.Id != spaceId).Select(other => other.Id)];
        Guid? shown;
        Guid[] presented;
        lock (device.Gate) {
            shown = window.Tab(spaceId);
            presented = [.. spaces.Where(other => window.Presents(basis, other))];
        }
        // The lift's own lists first, then those of each other Space the
        // window lays out beside it.
        ListDropTarget[] lists = [
            .. space.Sidebar.Lists.Select(list => new ListDropTarget(list.Section, list.FolderId, space.Id)),
            .. presented.Select(other => basis.Viewed(basis.KnownSpace(other)))
                .SelectMany(other => other.Sidebar.Lists.Select(list => new ListDropTarget(list.Section, list.FolderId, other.Id)))
        ];
        var split = shown is { } target
            ? new SplitDropTarget(target, Device.Refusal(authority, basis,
                new DropIntoSplit(workspaceId, windowId, spaceId, selection, target, Index: null), now, pages))
            : null;
        // Every candidate passes the rule a drop checks of its tab, so the first
        // answers for all of them what the lift allows.
        var lifted = selection.MemberTabIds.ToHashSet();
        var tabs = space.Tabs.ToDictionary(tab => tab.Id);
        Guid[] around = [.. space.Sidebar.Lists.Where(list => list.FolderId is null && !list.Section.IsDurable)
            .SelectMany(list => list.Rows)
            .Where(row => row.Kind == SidebarRowKind.Tab && tabs[row.Id].SplitGroupId is null && !lifted.Contains(row.Id))
            .Select(row => row.Id)];
        if (around.Length > 0
            && Device.Refusal(authority, basis, new DropAroundTab(workspaceId, windowId, spaceId, selection, around[0]), now,
                pages) is not null)
            around = [];
        // Open tabs, alone or in a split with room, at any depth of the open
        // tabs, that the lift has none of. The first answers for the rest what
        // the lift allows; the split each joins is checked as it lands.
        Guid[] beside = [.. space.Sidebar.Lists.Where(list => !list.Section.IsDurable)
            .SelectMany(list => list.Rows)
            .Where(row => row.Kind != SidebarRowKind.Folder && row.Members.Count < SplitGroupState.MaximumMembers
                && !row.Members.Any(lifted.Contains))
            .SelectMany(row => row.Members)
            .Where(id => !tabs[id].IsStartPage)];
        if (beside.Length > 0
            && Device.Refusal(authority, basis, new DropIntoSplit(workspaceId, windowId, spaceId, selection, beside[0], Index: null),
                now, pages) is not null)
            beside = [];
        return new(Refusal: null, lists, spaces, split, around, beside);
    }

    #endregion
}
