using System.Text.Json.Nodes;

using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

/// Where a lift in a window's sidebar may drop, what each drop commits, and
/// the queries a window asks about a selection and "Split With Next Tab".
public sealed partial class BrowserContractsTests {
    /// The rule that refuses dropping `selection` at the end of the list of
    /// `section` or `folder`, as a lift reaching that list asks it.
    private static Rejection? ListRefusal(TestDevice device, Guid window, Guid space, TabSelection selection, TabPlacement section,
        Guid? folder) =>
        device.Query(new CanSend(new DropIntoList(device.Workspace, window, space, selection, section, folder, BeforeTabId: null,
            BeforeFolderId: null))).Refusal;

    /// The rule that refuses dropping `selection` on the Space `destination`.
    private static Rejection? SpaceRefusal(TestDevice device, Guid window, Guid space, TabSelection selection, Guid destination) =>
        device.Query(new CanSend(new DropOnSpace(device.Workspace, window, space, selection, destination))).Refusal;

    /// One tab lifted alone drops everywhere dragging one tab could: among the
    /// pinned tabs, on another Space, on the cards a window shows and around a
    /// saved or open tab, even from a split, which it leaves.
    [Fact]
    public void ALoneTabDropsWhereDraggingOneTabCouldAndLeavesItsSplit() {
        var f = new OrderSpace();
        using var device = new TestDevice(f.Session);
        var window = device.Open(f.Space, (f.Space, f.C1));

        var targets = device.Query(new DropTargets(device.Workspace, window, f.Space, Picking(f.A)));

        Assert.Null(targets.Refusal);
        Assert.Equal(3 + 3, targets.Lists.Count);
        Assert.All(targets.Lists, list => Assert.Null(ListRefusal(device, window, f.Space, Picking(f.A), list.Section, list.FolderId)));
        Assert.Equal([f.Second, f.Third], targets.SpaceIds);
        Assert.All(targets.SpaceIds, space => Assert.Null(SpaceRefusal(device, window, f.Space, Picking(f.A), space)));
        Assert.Equal(new SplitDropTarget(f.C1, Refusal: null), targets.Split);
        Assert.Equal([f.S2, f.C1, f.C2, f.C5], targets.FolderAroundTabIds);
        Assert.Equal([f.S2, f.C1, f.C2, f.C5, f.S1, f.C3, f.C4], targets.SplitBesideTabIds);

        device.Send(new DropAroundTab(device.Workspace, window, f.Space, Picking(f.A), f.C1));
        var space = device.Authority.Current.Spaces[0];
        var folder = space.Tabs.Single(tab => tab.Id == f.A).FolderId;
        Assert.NotNull(folder);
        Assert.Equal([f.C1, f.A], space.Tabs.Where(tab => tab.FolderId == folder).Select(tab => tab.Id));
        Assert.Null(space.Tabs.Single(tab => tab.Id == f.A).SplitGroupId);
    }

    /// Any other lift drops as the batch intents act on a selection, and the
    /// drag keeps pinned tabs apart: they lift only with pinned tabs, move one
    /// at a time into the pinned tabs, and several stay in their Space and out
    /// of the cards a window shows. A folder never drops into itself.
    [Fact]
    public void ASelectionDropsWhereTheBatchIntentsAndTheDragRulesAllow() {
        var f = new OrderSpace();
        using var device = new TestDevice(f.Session);
        var window = device.Open(f.Space, (f.Space, f.C5));
        DropTargetList Targets(TabSelection selection) => device.Query(new DropTargets(device.Workspace, window, f.Space, selection));

        var two = Picking(f.C1, f.C2);
        var open = Targets(two);
        Assert.IsType<PinsOneTabAtATime>(ListRefusal(device, window, f.Space, two, TabPlacement.Pinned, null));
        Assert.All(open.Lists.Where(list => list.Section != TabPlacement.Pinned),
            list => Assert.Null(ListRefusal(device, window, f.Space, two, list.Section, list.FolderId)));
        Assert.All(open.SpaceIds, space => Assert.Null(SpaceRefusal(device, window, f.Space, two, space)));
        Assert.Null(open.Split!.Refusal);
        Assert.Equal([f.S2, f.C5], open.FolderAroundTabIds);

        var pins = Picking(f.P1, f.P2);
        var pinned = Targets(pins);
        Assert.Null(ListRefusal(device, window, f.Space, pins, TabPlacement.Pinned, null));
        Assert.Null(ListRefusal(device, window, f.Space, pins, TabPlacement.Saved, null));
        Assert.All(pinned.SpaceIds, space => Assert.IsType<PinnedTabsStayPut>(SpaceRefusal(device, window, f.Space, pins, space)));
        Assert.IsType<PinnedTabsStayPut>(pinned.Split!.Refusal);

        var mixed = Targets(Picking(f.P1, f.C1));
        Assert.IsType<PinnedTabsDragAlone>(mixed.Refusal);
        Assert.Empty(mixed.Lists);

        TabSelection lifted = new([], [f.Open], [f.C3]);
        var folder = Targets(lifted);
        Assert.IsType<PinsOneTabAtATime>(ListRefusal(device, window, f.Space, lifted, TabPlacement.Pinned, null));
        Assert.Equal(new FolderCycle(f.Open), ListRefusal(device, window, f.Space, lifted, TabPlacement.Current, f.Open));
        Assert.Null(ListRefusal(device, window, f.Space, lifted, TabPlacement.Current, f.Shut));
        Assert.Null(ListRefusal(device, window, f.Space, lifted, TabPlacement.Saved, f.Kept));
        Assert.All(folder.SpaceIds, space => Assert.IsType<SelectionHoldsFolders>(SpaceRefusal(device, window, f.Space, lifted, space)));
        Assert.IsType<SelectionHoldsFolders>(folder.Split!.Refusal);
        Assert.Empty(folder.FolderAroundTabIds);

        // A window that no longer shows the Space refuses the lift itself.
        device.Send(new ShowSpace(window, f.Second));
        Assert.IsType<SelectionChanged>(Targets(Picking(f.C1)).Refusal);
    }

    /// A tab let go on a saved tab's row makes the split or the folder there,
    /// in Saved: the saved tab keeps its place, the lifted open tab is saved
    /// beside it, and nothing is copied. Joined through the cards a window
    /// shows instead, the saved tab stays a shortcut and an open copy joins.
    [Fact]
    public void ATabLetGoOnASavedTabsRowMakesItsSplitOrFolderInSaved() {
        var f = new OrderSpace();
        using (var device = new TestDevice(f.Session.DeepClone())) {
            var window = device.Open(f.Space, (f.Space, f.C1));
            var count = device.Authority.Current.Spaces[0].Tabs.Count;
            device.Send(new PlaceSidebarLift(device.Workspace, window, f.Space, Picking(f.C1), new SidebarTabSide(f.S2, Index: null)));
            var space = device.Authority.Current.Spaces[0];
            var split = space.Tabs.Single(tab => tab.Id == f.S2).SplitGroupId;
            Assert.NotNull(split);
            Assert.Equal([f.S2, f.C1], space.Tabs.Where(tab => tab.SplitGroupId == split).Select(tab => tab.Id));
            Assert.All(space.Tabs.Where(tab => tab.SplitGroupId == split), tab => Assert.Equal(TabPlacement.Saved, tab.Placement));
            Assert.Equal(count, space.Tabs.Count);
        }
        using (var device = new TestDevice(f.Session.DeepClone())) {
            var window = device.Open(f.Space, (f.Space, f.C1));
            device.Send(new PlaceSidebarLift(device.Workspace, window, f.Space, Picking(f.C2), new SidebarTabCentre(f.S2)));
            var space = device.Authority.Current.Spaces[0];
            var folder = space.Tabs.Single(tab => tab.Id == f.S2).FolderId;
            Assert.NotNull(folder);
            Assert.Equal(TabPlacement.Saved, space.Folders.Single(made => made.Id == folder).Location);
            Assert.Equal([f.S2, f.C2], space.Tabs.Where(tab => tab.FolderId == folder).Select(tab => tab.Id));
            Assert.All(space.Tabs.Where(tab => tab.FolderId == folder), tab => Assert.Equal(TabPlacement.Saved, tab.Placement));
        }
        using (var device = new TestDevice(f.Session.DeepClone())) {
            var window = device.Open(f.Space, (f.Space, f.C1));
            var count = device.Authority.Current.Spaces[0].Tabs.Count;
            device.Send(new DropIntoSplit(device.Workspace, window, f.Space, Picking(f.C1), f.S2, Index: null));
            var space = device.Authority.Current.Spaces[0];
            Assert.Null(space.Tabs.Single(tab => tab.Id == f.S2).SplitGroupId);
            Assert.Equal(count + 1, space.Tabs.Count);
        }
    }

    /// A whole split dropped on a collapsed folder's row goes to the end of its
    /// inside and stays one split row there, hidden while the folder is collapsed.
    [Fact]
    public void AWholeSplitDropsOntoACollapsedFolderAndStaysOneSplitRow() {
        var f = new OrderSpace();
        using var device = new TestDevice(f.Session);
        var window = device.Open(f.Space, (f.Space, f.A));
        var split = Picking(f.A, f.B);

        Assert.Null(ListRefusal(device, window, f.Space, split, TabPlacement.Current, f.Shut));
        device.Send(new DropIntoList(device.Workspace, window, f.Space, split, TabPlacement.Current, f.Shut, BeforeTabId: null,
            BeforeFolderId: null));

        var space = device.Authority.Current.Spaces[0];
        var inside = space.Sidebar.Lists.Single(list => list.FolderId == f.Shut).Rows;
        Assert.Equal([f.C4, f.Split], inside.Select(row => row.Id));
        Assert.Same(SidebarRowKind.Split, inside[1].Kind);
        Assert.Equal([f.A, f.B], inside[1].Members);
        Assert.True(space.Folders.Single(folder => folder.Id == f.Shut).IsCollapsed);
        Assert.DoesNotContain(space.Stops(), stop => stop.Id == f.Split);
    }

    /// Preparing a mixed selection of a pin and a folder releases the pin in
    /// sidebar order and keeps the folder; pressing a released pin prepares no
    /// destinations and refuses with `PinnedTabsDragAlone`, while a pin alone
    /// lifts freely.
    [Fact]
    public void PreparingASidebarLiftReleasesMixedPinsAndRefusesAPressedReleasedPin() {
        var f = new OrderSpace();
        using var device = new TestDevice(f.Session);
        var window = device.Open(f.Space, (f.Space, f.C5));

        var mixedFolder = device.Query(new PrepareSidebarLift(device.Workspace, window, f.Space, PressedRowId: f.Open,
            TabIds: [f.P2, f.P1], FolderIds: [f.Open]));
        Assert.Equal([f.P1, f.P2], mixedFolder.ReleasedPinIds);
        Assert.Equal([new SelectedRoot(f.Open, SidebarRowKind.Folder)], mixedFolder.Picks.Roots);
        Assert.Equal([f.C3], mixedFolder.Picks.Members.Select(tab => tab.Id));
        Assert.Equal([f.Open], mixedFolder.Picks.FolderIds);
        Assert.Null(mixedFolder.Targets.Refusal);
        Assert.Equal([f.Second, f.Third], mixedFolder.Targets.SpaceIds);

        var pressedPin = device.Query(new PrepareSidebarLift(device.Workspace, window, f.Space, PressedRowId: f.P1,
            TabIds: [f.P1], FolderIds: [f.Open]));
        Assert.Equal([f.P1], pressedPin.ReleasedPinIds);
        Assert.Equal([f.C3], pressedPin.Picks.Members.Select(tab => tab.Id));
        Assert.IsType<PinnedTabsDragAlone>(pressedPin.Targets.Refusal);
        Assert.Empty(pressedPin.Targets.Lists);
        Assert.Empty(pressedPin.Targets.SpaceIds);
        Assert.Null(pressedPin.Targets.Split);
        Assert.Empty(pressedPin.Targets.FolderAroundTabIds);

        var alone = device.Query(new PrepareSidebarLift(device.Workspace, window, f.Space, PressedRowId: f.P1,
            TabIds: [f.P1], FolderIds: []));
        Assert.Empty(alone.ReleasedPinIds);
        Assert.Equal([f.P1], alone.Picks.Selection.MemberTabIds);
        Assert.Null(alone.Targets.Refusal);
        Assert.NotEmpty(alone.Targets.Lists);
        Assert.NotNull(alone.Targets.Split);
        Assert.Null(alone.Targets.Split!.Refusal);
    }

    /// Every `SidebarLandingPlace` case commits the exact same session state as
    /// sending its underlying `SidebarDrop` intent directly.
    [Fact]
    public void EachSidebarLandingPlaceCommitsTheSameSessionAsItsDirectDropIntent() {
        var f = new OrderSpace();
        var at = new DateTimeOffset(2026, 11, 29, 12, 0, 0, TimeSpan.Zero);
        var generated = Enumerable.Range(0, 8).Select(_ => Guid.NewGuid()).ToArray();

        void Matches(Guid shown, Func<Guid, Guid, PlaceSidebarLift> place, Func<Guid, Guid, SidebarDrop> direct) {
            using var viaPlace = new TestDevice(f.Session.DeepClone());
            using var viaDirect = new TestDevice(f.Session.DeepClone());
            viaPlace.Clock.Now = at;
            viaDirect.Clock.Now = at;
            viaPlace.Ids.Supply(generated);
            viaDirect.Ids.Supply(generated);
            var w1 = viaPlace.Open(f.Space, (f.Space, shown));
            var w2 = viaDirect.Open(f.Space, (f.Space, shown));
            viaPlace.Send(place(viaPlace.Workspace, w1));
            viaDirect.Send(direct(viaDirect.Workspace, w2));
            Assert.Equal(viaDirect.Authority.Current, viaPlace.Authority.Current);
        }

        // Gap before a tab row.
        Matches(f.C1,
            (ws, w) => new PlaceSidebarLift(ws, w, f.Space, Picking(f.C5),
                new SidebarListGap(TabPlacement.Current, FolderId: null, BeforeRowId: f.C2)),
            (ws, w) => new DropIntoList(ws, w, f.Space, Picking(f.C5),
                TabPlacement.Current, FolderId: null, BeforeTabId: f.C2, BeforeFolderId: null));

        // Gap before a folder row.
        Matches(f.C1,
            (ws, w) => new PlaceSidebarLift(ws, w, f.Space, Picking(f.C5),
                new SidebarListGap(TabPlacement.Current, FolderId: null, BeforeRowId: f.Open)),
            (ws, w) => new DropIntoList(ws, w, f.Space, Picking(f.C5),
                TabPlacement.Current, FolderId: null, BeforeTabId: null, BeforeFolderId: f.Open));

        // Gap before a split row when lifting its first member alone resolves
        // to the first remaining split member, matching the Mac's anchor rule.
        Matches(f.A,
            (ws, w) => new PlaceSidebarLift(ws, w, f.Space, Picking(f.A),
                new SidebarListGap(TabPlacement.Current, FolderId: null, BeforeRowId: f.Split)),
            (ws, w) => new DropIntoList(ws, w, f.Space, Picking(f.A),
                TabPlacement.Current, FolderId: null, BeforeTabId: f.B, BeforeFolderId: null));

        // Append into a collapsed folder.
        Matches(f.A,
            (ws, w) => new PlaceSidebarLift(ws, w, f.Space, Picking(f.A, f.B),
                new SidebarListGap(TabPlacement.Current, FolderId: f.Shut, BeforeRowId: null)),
            (ws, w) => new DropIntoList(ws, w, f.Space, Picking(f.A, f.B),
                TabPlacement.Current, FolderId: f.Shut, BeforeTabId: null, BeforeFolderId: null));

        // Tab centre (new folder around an open tab).
        Matches(f.C1,
            (ws, w) => new PlaceSidebarLift(ws, w, f.Space, Picking(f.A), new SidebarTabCentre(f.C1)),
            (ws, w) => new DropAroundTab(ws, w, f.Space, Picking(f.A), f.C1));

        // A tab's side (a split with a tab in a folder, the lift first).
        Matches(f.C1,
            (ws, w) => new PlaceSidebarLift(ws, w, f.Space, Picking(f.C5), new SidebarTabSide(f.C3, Index: 0)),
            (ws, w) => new DropIntoSplit(ws, w, f.Space, Picking(f.C5), f.C3, Index: 0));

        // Space tile.
        Matches(f.C1,
            (ws, w) => new PlaceSidebarLift(ws, w, f.Space, Picking(f.C1, f.C2), new SidebarSpaceTile(f.Second)),
            (ws, w) => new DropOnSpace(ws, w, f.Space, Picking(f.C1, f.C2), f.Second));

        // Split slot on the window's shown tab.
        Matches(f.C1,
            (ws, w) => new PlaceSidebarLift(ws, w, f.Space, Picking(f.C5), new SidebarSplitSlot(f.C1, Index: 0)),
            (ws, w) => new DropIntoSplit(ws, w, f.Space, Picking(f.C5), f.C1, Index: 0));
    }

    /// Reordering inside one Space stages behind once drags pause, while
    /// dragging the last tab out of an open folder still stages its emptied
    /// mark before returning.
    [Fact]
    public void ReorderingInsideOneSpaceStagesBehindUnlessAFolderEmpties() {
        var f = new OrderSpace();
        using var device = new TestDevice(f.Session);
        var sync = Syncing(device.Authority);
        var window = device.Open(f.Space, (f.Space, f.C1));
        var beforeReorder = sync.Snapshot;

        device.Send(new PlaceSidebarLift(device.Workspace, window, f.Space, Picking(f.C5),
            new SidebarListGap(TabPlacement.Current, FolderId: null, BeforeRowId: f.C2)));
        Assert.Same(beforeReorder, sync.Snapshot);

        sync.Flush();
        var afterReorder = sync.Snapshot;
        Assert.NotSame(beforeReorder, afterReorder);

        // Moving C3 out of Open empties that open folder, which upgrades to a synchronous stage.
        device.Send(new PlaceSidebarLift(device.Workspace, window, f.Space, Picking(f.C3),
            new SidebarListGap(TabPlacement.Current, FolderId: null, BeforeRowId: f.C2)));
        Assert.NotSame(afterReorder, sync.Snapshot);
    }

    /// A landing place refuses a gone row, a split slot whose tab the window no
    /// longer shows, a locked Space, or several pins to another Space, and
    /// leaves the session unchanged.
    [Fact]
    public void PlaceSidebarLiftRefusesStaleRowsWrongSplitTabLockedSpaceAndMultiplePins() {
        var f = new OrderSpace();
        using var device = new TestDevice(f.Session);
        var window = device.Open(f.Space, (f.Space, f.C1));
        var before = device.Authority.Current;

        // Gone row.
        Assert.IsType<InvalidFolderPlacement>(Assert.Throws<Rejected>(() => device.Send(new PlaceSidebarLift(
            device.Workspace, window, f.Space, Picking(f.C5),
            new SidebarListGap(TabPlacement.Current, FolderId: null, BeforeRowId: Guid.NewGuid())))).Rejection);

        // Split slot naming a tab the window is not showing.
        Assert.IsType<SelectionChanged>(Assert.Throws<Rejected>(() => device.Send(new PlaceSidebarLift(
            device.Workspace, window, f.Space, Picking(f.C5),
            new SidebarSplitSlot(f.C2, Index: 1)))).Rejection);

        // Several pins to another Space.
        Assert.IsType<PinnedTabsStayPut>(Assert.Throws<Rejected>(() => device.Send(new PlaceSidebarLift(
            device.Workspace, window, f.Space, Picking(f.P1, f.P2),
            new SidebarSpaceTile(f.Second)))).Rejection);

        Assert.Equal(before, device.Authority.Current);

        // Locked Space refuses both preparation and placement without changing the session.
        device.Send(new SetSpaceAccess(device.Workspace, f.Space, SpaceAccessPolicy.DeviceOwnerAuthentication));
        var locked = device.Authority.Current;
        var prepared = device.Query(new PrepareSidebarLift(device.Workspace, window, f.Space, f.C1, [f.C1], []));
        Assert.IsType<SpaceLocked>(prepared.Targets.Refusal);
        Assert.Empty(prepared.Picks.Members);
        Assert.Empty(prepared.ReleasedPinIds);
        Assert.IsType<SpaceLocked>(Assert.Throws<Rejected>(() => device.Send(new PlaceSidebarLift(
            device.Workspace, window, f.Space, Picking(f.C5),
            new SidebarListGap(TabPlacement.Current, FolderId: null, BeforeRowId: f.C2)))).Rejection);
        Assert.Equal(locked, device.Authority.Current);
    }

    /// Every `Change` named in `PrepareSidebarLift`'s `[RefreshedBy]` list is
    /// emitted by a state change that alters the query's answer or availability.
    [Fact]
    public void PrepareSidebarLiftRefreshedByCoversEveryAffectingChange() {
        var f = new OrderSpace();
        using var device = new TestDevice(f.Session);
        var window = device.Open(f.Space, (f.Space, f.C1));
        PreparedSidebarLift Ask(Guid pressed, Guid[] tabs, Guid[] folders) =>
            device.Query(new PrepareSidebarLift(device.Workspace, window, f.Space, pressed, tabs, folders));

        // 1. SidebarChanged + TabsChanged: moving C2 into Open removes it from top-level FolderAroundTabIds.
        var baseline = Ask(f.C5, [f.C5], []);
        Assert.Contains(f.C2, baseline.Targets.FolderAroundTabIds);
        var moved = device.Send(new MoveTab(device.Workspace, f.Space, f.C2, TabPlacement.Current, f.Open, null, false));
        Assert.Contains(moved, change => change is SidebarChanged);
        Assert.Contains(moved, change => change is TabsChanged);
        Assert.DoesNotContain(f.C2, Ask(f.C5, [f.C5], []).Targets.FolderAroundTabIds);

        // 2. FoldersChanged: creating a folder adds a list target.
        int listsBefore = Ask(f.C5, [f.C5], []).Targets.Lists.Count;
        var foldered = device.Send(new CreateFolder(device.Workspace, f.Space, Guid.NewGuid(), TabPlacement.Current, null,
            "Extra", FolderState.DefaultColor, FolderState.DefaultSymbol, [f.C1], false));
        Assert.Contains(foldered, change => change is FoldersChanged);
        Assert.Equal(listsBefore + 1, Ask(f.C5, [f.C5], []).Targets.Lists.Count);

        // 3. SpacesChanged: reordering Spaces changes Targets.SpaceIds order.
        var reordered = device.Send(new ReorderSpaces(device.Workspace, [f.Space, f.Third, f.Second]));
        Assert.Contains(reordered, change => change is SpacesChanged);
        Assert.Equal([f.Third, f.Second], Ask(f.C5, [f.C5], []).Targets.SpaceIds);

        // 4. WorkspaceChanged: marking a Space pending deletion removes it from Targets.SpaceIds.
        var deleting = device.Send(new BeginDeletingSpace(device.Workspace, window, f.Third, Guid.NewGuid()));
        Assert.Contains(deleting, change => change is WorkspaceChanged);
        Assert.Equal([f.Second], Ask(f.C5, [f.C5], []).Targets.SpaceIds);

        // 5. SpaceSettingsChanged: requiring authentication locks the Space and refuses the lift.
        var guarded = device.Send(new SetSpaceAccess(device.Workspace, f.Space, SpaceAccessPolicy.DeviceOwnerAuthentication));
        Assert.Contains(guarded, change => change is SpaceSettingsChanged);
        Assert.IsType<SpaceLocked>(Ask(f.C5, [f.C5], []).Targets.Refusal);

        // 6. SpaceLockChanged: unlocking the Space restores lift targets.
        var request = Guid.NewGuid();
        var began = device.Send(new BeginUnlockingSpace(device.Workspace, f.Space, request));
        var unlocked = device.Send(new FinishUnlockingSpace(f.Space, request, Authenticated: true));
        Assert.Contains(began.Concat(unlocked), change => change is SpaceLockChanged);
        Assert.Null(Ask(f.C5, [f.C5], []).Targets.Refusal);

        // 7. WindowChanged: showing another tab changes Targets.Split.TabId, and showing another Space refuses with SelectionChanged.
        var shownTab = device.Send(new ShowTab(window, f.Space, f.C2));
        Assert.Contains(shownTab, change => change is WindowChanged);
        Assert.Equal(f.C2, Ask(f.C5, [f.C5], []).Targets.Split!.TabId);
        var shownSpace = device.Send(new ShowSpace(window, f.Second));
        Assert.Contains(shownSpace, change => change is WindowChanged);
        Assert.IsType<SelectionChanged>(Ask(f.C5, [f.C5], []).Targets.Refusal);

        // 8. WindowClosed: closing the window refuses the query with WindowNotOpen.
        var closedWindow = device.Send(new CloseWindow(window));
        Assert.Contains(closedWindow, change => change is WindowClosed);
        Assert.IsType<WindowNotOpen>(Assert.Throws<Rejected>(() => Ask(f.C5, [f.C5], [])).Rejection);

        // 9. WorkspaceClosed: closing the workspace refuses the query with UnknownWorkspace even from an open window.
        var otherWorkspace = device.Attach(new OrderSpace().Session);
        var otherWindow = device.OpenIn(otherWorkspace, device.Session(otherWorkspace).Current.Spaces[0].Id);
        var closedWorkspace = device.Send(new CloseWorkspace(device.Workspace));
        Assert.Contains(closedWorkspace, change => change is WorkspaceClosed);
        Assert.IsType<UnknownWorkspace>(Assert.Throws<Rejected>(() =>
            device.Query(new PrepareSidebarLift(device.Workspace, otherWindow, f.Space, f.C5, [f.C5], []))).Rejection);
    }

    /// While a window shows the Space manager it presents every Space: a lift
    /// in a Space it does not show begins there, drops reach the lists of
    /// every Space, and a drop in another Space's list moves the lift into its
    /// place there, a tab before a row and a folder whole at the list's end,
    /// while the window keeps the Space and the tab it shows.
    [Fact]
    public void TheSpaceManagerDropsBetweenSpacesInPlaceAndKeepsTheWindow() {
        var f = new OrderSpace();
        using var device = new TestDevice(f.Session);
        var window = device.Open(f.Space, (f.Space, f.C1));
        DropTargetList Targets(Guid space, TabSelection selection) =>
            device.Query(new DropTargets(device.Workspace, window, space, selection));

        Assert.IsType<SelectionChanged>(Targets(f.Second, Picking(f.SecondTab)).Refusal);
        Assert.All(Targets(f.Space, Picking(f.C2)).Lists, list => Assert.Equal(f.Space, list.SpaceId));

        device.Send(new PresentSpaceManager(window, Shows: true));
        var targets = Targets(f.Space, Picking(f.C2));
        Assert.Null(targets.Refusal);
        Assert.Contains(new ListDropTarget(TabPlacement.Current, null, f.Second), targets.Lists);
        Assert.Contains(new ListDropTarget(TabPlacement.Pinned, null, f.Third), targets.Lists);

        device.Send(new PlaceSidebarLift(device.Workspace, window, f.Space, Picking(f.C2),
            new SidebarListGap(TabPlacement.Current, null, f.SecondTab, f.Second)));
        device.Send(new PlaceSidebarLift(device.Workspace, window, f.Space, new([], [f.Open], [f.C3]),
            new SidebarListGap(TabPlacement.Current, null, f.ThirdTab, f.Third)));
        device.Send(new PlaceSidebarLift(device.Workspace, window, f.Second, Picking(f.SecondTab),
            new SidebarListGap(TabPlacement.Pinned, null, f.P2, f.Space)));

        var spaces = device.Authority.Current.Spaces;
        Assert.Equal([f.C2], spaces[1].Tabs.Select(tab => tab.Id));
        Assert.Equal([f.P1, f.SecondTab, f.P2], spaces[0].Tabs.Where(tab => tab.Placement == TabPlacement.Pinned).Select(tab => tab.Id));
        var moved = Assert.Single(spaces[2].Folders);
        Assert.Equal([moved.Id, f.ThirdTab], spaces[2].Sidebar.Lists.Single(list => list.Section == TabPlacement.Current
            && list.FolderId is null).Rows.Select(row => row.Id));
        Assert.Equal(moved.Id, spaces[2].Tabs.Single(tab => tab.Id == f.C3).FolderId);
        Assert.DoesNotContain(spaces[0].Folders, folder => folder.Id == f.Open);
        Assert.Equal(f.Space, device.Space(window));
        Assert.Equal(f.C1, device.Tab(window, f.Space));

        // Showing a tab takes the Space manager away, and the window presents
        // its own Space alone.
        device.Send(new ShowTab(window, f.Space, f.C1));
        Assert.IsType<SelectionChanged>(Targets(f.Second, Picking(f.C2)).Refusal);
    }

    /// A session whose first Space holds, in order: pinned tabs P1 and P2, a
    /// saved tab S1 in the collapsed saved folder Kept, a saved tab S2, open tabs
    /// C1, the split A B, the Start Page N, C2, C3 in the open folder Open, C4 in
    /// the collapsed open folder Shut, and C5. Its sidebar shows, in order: P1,
    /// P2, Kept, S2, C1, the split, C2, Open, C3, Shut, C5. Two more Spaces hold
    /// one tab each. `extraPinned` more pinned tabs follow P2, and `extraMembers`
    /// more tabs of the split follow B.
    private sealed class OrderSpace {
        public Guid Space { get; } = Guid.NewGuid();
        public Guid Second { get; } = Guid.NewGuid();
        public Guid Third { get; } = Guid.NewGuid();
        public Guid P1 { get; } = Guid.NewGuid();
        public Guid P2 { get; } = Guid.NewGuid();
        public Guid S1 { get; } = Guid.NewGuid();
        public Guid S2 { get; } = Guid.NewGuid();
        public Guid C1 { get; } = Guid.NewGuid();
        public Guid A { get; } = Guid.NewGuid();
        public Guid B { get; } = Guid.NewGuid();
        public Guid N { get; } = Guid.NewGuid();
        public Guid C2 { get; } = Guid.NewGuid();
        public Guid C3 { get; } = Guid.NewGuid();
        public Guid C4 { get; } = Guid.NewGuid();
        public Guid C5 { get; } = Guid.NewGuid();
        public Guid Kept { get; } = Guid.NewGuid();
        public Guid Open { get; } = Guid.NewGuid();
        public Guid Shut { get; } = Guid.NewGuid();
        public Guid Split { get; } = Guid.NewGuid();
        public Guid SecondTab { get; } = Guid.NewGuid();
        public Guid ThirdTab { get; } = Guid.NewGuid();
        public JsonNode Session { get; }

        /// The tab each stop shows, in order, while the saved section is expanded.
        public Guid[] Stops => [P1, P2, S2, C1, A, C2, C3, C5];

        public OrderSpace(bool savedExpanded = true, int extraPinned = 0, int extraMembers = 0) {
            Session = SavedSession().Document["session"]!;
            Session.AsObject().Remove("disposableSeedMarker");
            Session.AsObject().Remove("selectedSpaceID");
            var space = Session["spaces"]![0]!.AsObject();
            space["id"] = SwiftId(Space);
            space["isSavedTabsExpanded"] = savedExpanded;
            space["tabs"] = new JsonArray([Tab(P1, "pinned"), Tab(P2, "pinned"),
                .. Enumerable.Range(0, extraPinned).Select(_ => Tab(Guid.NewGuid(), "pinned")), Tab(S1, "saved", Kept), Tab(S2, "saved"),
                Tab(C1, "current"), Tab(A, "current", split: Split), Tab(B, "current", split: Split),
                .. Enumerable.Range(0, extraMembers).Select(_ => Tab(Guid.NewGuid(), "current", split: Split)),
                Tab(N, "current", startPage: true), Tab(C2, "current"), Tab(C3, "current", Open), Tab(C4, "current", Shut), Tab(C5, "current")]);
            space["folders"] = new JsonArray(Folder(Kept, "saved", collapsed: true), Folder(Open, "current", collapsed: false),
                Folder(Shut, "current", collapsed: true));
            space["splitGroups"] = new JsonArray();
            space.Remove("selectedTabID");
            Session["spaces"]!.AsArray().Add(Other(space, Second, SecondTab));
            Session["spaces"]!.AsArray().Add(Other(space, Third, ThirdTab));
        }

        private static JsonObject Other(JsonObject first, Guid id, Guid tab) {
            var other = first.DeepClone().AsObject();
            other["id"] = SwiftId(id);
            other["profile"] = new JsonObject { ["id"] = Guid.NewGuid().ToString() };
            other["tabs"] = new JsonArray(Tab(tab, "current"));
            other["folders"] = new JsonArray();
            other["history"] = new JsonArray();
            return other;
        }

        private static JsonObject Tab(Guid id, string placement, Guid? folder = null, Guid? split = null, bool startPage = false) => new() {
            ["id"] = SwiftId(id),
            ["title"] = "Page",
            ["url"] = startPage ? null : $"https://order.example/{id}",
            ["placement"] = placement,
            ["savedURL"] = placement == "current" || startPage ? null : $"https://order.example/{id}",
            ["folderID"] = folder is { } folderId ? SwiftId(folderId) : null,
            ["splitGroupID"] = split is { } group ? SwiftId(group) : null,
            ["symbol"] = "globe",
            ["lastActivatedAt"] = 800000000.0
        };

        private static JsonObject Folder(Guid id, string location, bool collapsed) => new() {
            ["id"] = SwiftId(id),
            ["title"] = "Folder",
            ["location"] = location,
            ["isCollapsed"] = collapsed
        };
    }
}
