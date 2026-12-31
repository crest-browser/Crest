using CrestCore.Contracts;

using Xunit;

using static CrestCore.Tests.JournalContractFixtures;

namespace CrestCore.Tests;

/// How clicks and arrow keys take rows of a sidebar, which every platform asks.
public sealed class SidebarSelectionTests : IDisposable {
    #region Static Variables

    private static readonly CarryRowId First = Tab(1), Second = Tab(2), Third = Tab(3), Fourth = Tab(4);

    #endregion

    #region Variables

    private readonly TestDevice device = new(SessionOf(SpaceOf(Fixed(3_600), Fixed(3_601))));

    #endregion

    #region Actions - Fixture

    private static CarryRowId Tab(int id) => new(SidebarRowKind.Tab, Fixed(3_610 + id));

    private static SelectableRow[] Rows(params CarryRowId[][] rows) => [.. rows.Select(row => new SelectableRow(row, TabPlacement.Current))];

    private SidebarSelection Stepped(SelectableRow[] rows, CarryRowId? shown, SidebarSelection? from, params SelectionStep[] steps) =>
        steps.Aggregate(from ?? new([], null, null, false, null),
            (current, step) => device.Query(new StepSidebarSelection(rows, current, step, shown)));

    public void Dispose() => device.Dispose();

    #endregion

    #region Tests

    [Fact]
    public void SelectingSectionsTakesTabsTogetherWithoutTheirFoldersAndAReselectionCanPrecedeItsRows() {
        var folder = new CarryRowId(SidebarRowKind.Folder, Fixed(3_620));
        var rows = Rows([First], [folder], [Second], [Third, Fourth]);
        rows[0] = rows[0] with { Section = TabPlacement.Saved };
        var selected = Stepped(rows, null, null, new PickEveryRow([TabPlacement.Current]));
        Assert.Equal([Second, Third, Fourth], selected.Picked);
        Assert.Equal((Second, Third), (selected.Anchor, selected.Focus));

        var copy = Tab(5);
        var landed = Stepped([], null, selected, new ReselectRows([folder, copy]));
        Assert.Equal([folder, copy], landed.Picked);
        Assert.Equal((folder, copy), (landed.Anchor, landed.Focus));
    }

    [Fact]
    public void TouchPicksTakeWholeSplitsAndFoldersAndSweepsUseTheOriginalPicks() {
        var f = new BatchSpace();
        var nested = f.Nest();
        using var mobile = new TestDevice(f.Session, platform: DevicePlatform.Mobile);
        var window = mobile.Open(f.Space, (f.Space, f.Open));
        var profile = mobile.Authority.Current.Spaces[0].ProfileId;
        var outer = new CarryRowId(SidebarRowKind.Folder, f.OpenFolder);
        var inner = new CarryRowId(SidebarRowKind.Folder, nested.Folder);
        var filed = new CarryRowId(SidebarRowKind.Tab, f.Filed);
        var left = new CarryRowId(SidebarRowKind.Tab, nested.Left);
        var right = new CarryRowId(SidebarRowKind.Tab, nested.Right);
        var saved = new CarryRowId(SidebarRowKind.Tab, f.Saved);
        var start = new SidebarSelection([], null, null, true, null);
        SidebarSelection Pick(SidebarSelection current, SidebarPick pick) =>
            mobile.Query(new PickSidebarItems(mobile.Workspace, window, f.Space, profile, current, pick));

        var one = Pick(start, new PickSidebarRow(left, Toggles: true));
        Assert.True(one.Picked.ToHashSet().SetEquals([left, right, inner]));
        var full = Pick(one, new PickSidebarRow(filed, Toggles: true));
        Assert.True(full.Picked.ToHashSet().SetEquals([filed, outer, inner, left, right]));
        var rows = Rows([outer], [filed], [inner], [left, right]);
        Assert.Empty(Pick(full, new PickSidebarRange(rows, filed, SweepStart: right)).Picked);
        Assert.Equal([filed], Pick(full, new PickSidebarRange(rows, inner, SweepStart: right)).Picked);
        Assert.True(Pick(one, new PickSidebarRange(rows, filed, SweepStart: null)).Picked.ToHashSet().SetEquals(full.Picked));

        Assert.False(Pick(one, new PickSidebarRange(rows, saved, SweepStart: left)).IsEngaged);
        Assert.True(Pick(start with { Picked = [outer] }, new IncludePickedContents()).Picked.ToHashSet().SetEquals(full.Picked));

        var taken = Pick(start, new PickSidebarRow(saved, Toggles: true));
        Assert.Equal([saved], taken.Picked);
        var all = Pick(taken, new ToggleOpenTabPicks());
        Assert.Contains(saved, all.Picked);
        Assert.True(mobile.Query(new SelectionBar(mobile.Workspace, window, f.Space,
            [.. all.Picked.Where(item => !item.Kind.OpensList).Select(item => item.Id)], [])).AllOpenTabsPicked);
        Assert.Empty(Pick(all, new ToggleOpenTabPicks()).Picked);

        var press = new PickSidebarItems(mobile.Workspace, window, f.Space, profile, start, new PickSidebarRow(outer, true));
        Assert.True(mobile.Query(press).Picked.ToHashSet().SetEquals(full.Picked));
        Assert.Empty(mobile.Query(press with { ProfileId = Guid.NewGuid() }).Picked);
        mobile.Send(new ShowSpace(window, f.Other));
        Assert.Empty(mobile.Query(press).Picked);
        mobile.Send(new ShowSpace(window, f.Space));
        mobile.Send(new SetSpaceAccess(mobile.Workspace, f.Space, SpaceAccessPolicy.DeviceOwnerAuthentication));
        Assert.Empty(mobile.Query(press).Picked);
    }

    [Fact]
    public void ASelectionExtendedToTheLeftEdgeFollowsTheReadingDirection() {
        var rows = Rows([First], [Second], [Third], [Fourth]);
        var marked = Stepped(rows, Second, null, new PickRow(Second, Toggles: false, Extends: false));
        var keys = new KeyCombination(ShortcutSpecialKey.LeftArrow.Name, true, ShortcutModifiers.Command | ShortcutModifiers.Shift);

        SidebarSelection ExtendedAfter(Intent intent) {
            var bindings = Assert.Single(device.Send(intent).OfType<ShortcutsChanged>());
            var action = Assert.Single(bindings.Sidebar, binding => binding.Keys == keys).Action;
            return Stepped(rows, Second, marked, Assert.IsType<MoveSidebarFocus>(action).Step);
        }

        Assert.Equal([First, Second], ExtendedAfter(new AdoptShortcuts(null)).Picked);
        Assert.Equal([Second, Third, Fourth], ExtendedAfter(new ReportLayoutDirection(InterfaceLayoutDirection.RightToLeft)).Picked);
    }

    [Fact]
    public void ARangeDoesNotBringBackPartOfASplitThatChanged() {
        var before = Stepped(Rows([First], [Second], [Third], [Fourth]), null, null,
            new PickRow(First, Toggles: true, Extends: false), new PickRow(Third, Toggles: true, Extends: false),
            new PickRow(Fourth, Toggles: true, Extends: true));
        Assert.Equal([First, Third, Fourth], before.Picked);

        var joined = Stepped(Rows([First, Second], [Third], [Fourth]), null, before, new PickRow(Third, Toggles: true, Extends: true));

        Assert.Equal([Third], joined.Picked);
    }

    /// A plain click only marks the tab it showed. Once another tab shows, a
    /// Command click takes its own row alone and a Shift click grows from the
    /// shown tab.
    [Fact]
    public void AMarkLeftOnATabThatNoLongerShowsIsForgotten() {
        var rows = Rows([First], [Second], [Third], [Fourth]);
        var marked = Stepped(rows, First, null, new PickRow(First, Toggles: false, Extends: false));

        Assert.Equal([First, Fourth], Stepped(rows, First, marked, new PickRow(Fourth, Toggles: true, Extends: false)).Picked);
        Assert.Equal([Fourth], Stepped(rows, Third, marked, new PickRow(Fourth, Toggles: true, Extends: false)).Picked);
        Assert.Equal([Third, Fourth], Stepped(rows, Third, marked, new PickRow(Fourth, Toggles: false, Extends: true)).Picked);
    }

    #endregion
}
