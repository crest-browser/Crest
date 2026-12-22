using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

/// Where a carried row aims over a sidebar as a platform measures it, where a
/// wrong answer drops a tab in another list without a word.
public sealed partial class BrowserContractsTests {
    private const double CarryRowHeight = 40;

    private static CarryRow CarriedRow(Guid space, Guid tab, TabPlacement placement, double y, double x = 0, double width = 200, Guid? split = null) =>
        new(new(SidebarRowKind.Tab, tab), space, new CarryTabsSection(placement, null), new(x, y, width, CarryRowHeight),
            split is { } parent ? new(SidebarRowKind.Split, parent) : null, ScrollRegionId: null, Shown: true, Holder: null,
            placement == TabPlacement.Pinned ? CarryArrangement.Grid : CarryArrangement.ListDown);

    private static CarryZone Zone(Guid space, TabPlacement placement, double y, double height) => new(
        new CarrySectionZone(new CarryTabsSection(placement, null)), new(0, y, 200, height), MinimumHeight: 12, space, ScrollRegionId: null,
        ViewportId: null, Holder: null, placement == TabPlacement.Pinned ? CarryArrangement.Grid : CarryArrangement.ListDown,
        placement == TabPlacement.Pinned
            ? new CarryTiles(0, FillsLastLine: false, Scale: 1, TileHeight: 47, TileSpacing: 8, MinimumTileWidth: 44, Run: null, Holds: null,
                ShowsPlaces: false, OpensPlace: false)
            : null, ArrivingLength: null);

    private static CarryScene Scene(Guid space, IReadOnlyList<CarryRow> rows, IReadOnlyList<CarryZone> zones) => new(rows, Marks: [], zones,
        [new CarryColumn(space, new(0, 0, 200, 800), ViewportId: null)], Viewports: [], ScrollRegions: [], Cards: [],
        [new CarryHolder(null, LayoutEdge.Leading)], new(0, 0, 200, 800),
        new CarryMetrics(CarryRowHeight, 16, CarryRowHeight, 90, 24, 40, 8));

    /// Carries the tab `tab` of `scene` through `points`, from the first.
    private static CarryState Carry(TestDevice device, Guid window, Guid space, Guid tab, CarryScene scene, params CarryPoint[] points) {
        var selection = Picking(tab);
        var row = scene.Rows.Single(row => row.Key.Id == tab);
        var lift = new CarryLift(new CarriedTab(tab), space, row.Section, row.Holder, row.Arrangement, Picks: null, selection,
            device.Query(new DropTargets(device.Workspace, window, space, selection)));
        CarryState? state = null;
        foreach (var point in points)
            state = device.Query(new AimCarry(device.Workspace, window, lift, scene, point, ContentMoved: false, Rests: false, state));
        return state!;
    }

    [Fact]
    public void ASpaceWithNoPinsTakesItsFirstByDragAtTheRoomItKeepsForIt() {
        var f = new OrderSpace();
        using var device = new TestDevice(f.Session);
        var window = device.Open(f.Second, (f.Second, f.SecondTab));
        // The pinned section draws nothing while the Space has no pins.
        var scene = Scene(f.Second, [CarriedRow(f.Second, f.SecondTab, TabPlacement.Current, y: 100)],
            [Zone(f.Second, TabPlacement.Pinned, y: 40, height: 0), Zone(f.Second, TabPlacement.Current, y: 100, height: CarryRowHeight)]);

        var state = Carry(device, window, f.Second, f.SecondTab, scene, new(50, 120), new(50, 80), new(50, 46));

        var insertion = Assert.IsType<CarryInsert>(state.Target);
        Assert.Equal(new CarryTabsSection(TabPlacement.Pinned, null), insertion.Section);
        Assert.Null(state.Refusal);
    }

    [Fact]
    public void ATabLiftedFromASplitInOneRowLeavesTheRowsBelowWhereTheyAre() {
        var f = new OrderSpace();
        using var device = new TestDevice(f.Session);
        var window = device.Open(f.Space, (f.Space, f.C1));
        var split = new CarryRow(new(SidebarRowKind.Split, f.Split), f.Space, new CarryTabsSection(TabPlacement.Current, null),
            new(0, 140, 200, CarryRowHeight), Parent: null, ScrollRegionId: null, Shown: true, Holder: null, CarryArrangement.ListDown);
        var scene = Scene(f.Space, [
            CarriedRow(f.Space, f.C1, TabPlacement.Current, y: 100), split,
            CarriedRow(f.Space, f.A, TabPlacement.Current, y: 140, width: 98, split: f.Split),
            CarriedRow(f.Space, f.B, TabPlacement.Current, y: 140, x: 102, width: 98, split: f.Split),
            CarriedRow(f.Space, f.C2, TabPlacement.Current, y: 180), CarriedRow(f.Space, f.C5, TabPlacement.Current, y: 220)
        ], [Zone(f.Space, TabPlacement.Current, y: 100, height: 160)]);

        // Just into the row under the split, above its middle: before it.
        var state = Carry(device, window, f.Space, f.A, scene, new(40, 160), new(40, 172), new(40, 184));

        var insertion = Assert.IsType<CarryInsert>(state.Target);
        Assert.Equal(new CarryRowId(SidebarRowKind.Tab, f.C2), insertion.Before);
    }
}
