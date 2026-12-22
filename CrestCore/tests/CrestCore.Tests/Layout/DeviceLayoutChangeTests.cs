using System.Text.Json.Nodes;

using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

/// What an editor's named changes keep, and that a layout kept under other
/// rules survives this build's.
public sealed partial class BrowserContractsTests {
    private static readonly LayoutEditFacts LayoutFacts = new(ColumnGap: LayoutGrid.DesignedGap,
        new LayoutPinRows(Requested: 4, MinimumTileWidth: 48, TileSpacing: 8, TileInset: 0));

    private static LayoutPiece Piece(DeviceLayout layout, LayoutPieceKind kind) => layout.Pieces().Single(piece => piece.Kind == kind);

    /// Changes the layout `app` holds by `edit`, over the one it shows.
    private static DeviceLayout Changed(CrestCore.Application.CrestApp app, DeviceLayout shown, LayoutEdit edit) =>
        Layout(app.Send(new ChangeDeviceLayout(edit, LayoutFacts, shown.Revision)));

    [Fact]
    public void ALayoutKeptUnderOtherRulesIsRepairedAndNeverThrownAway() {
        using var directory = new StorageDirectory();
        DeviceLayout made;
        {
            var (app, _, _) = DeviceApp(directory);
            using var disposal = app;
            var shown = Layout(app.Send(new AdoptDeviceLayout()));
            made = Changed(app, shown, new SetLayoutEdgeAutoHides(LayoutEdge.Leading, AutoHides: true));
        }
        var stored = JsonNode.Parse(StoredLayout(directory))!.AsObject();
        var regions = stored["regions"]!.AsArray();
        // An edge this build added since, a side and a piece at sizes it no
        // longer allows, and a piece every layout must now keep.
        regions.Remove(regions.Single(region => (string?)region!["edge"] == "bottom"));
        var side = regions.Single(region => (string?)region!["edge"] == "leading")!.AsObject();
        side["extent"] = 520;
        var items = side["items"]!.AsArray();
        items.Remove(items.Single(item => (string?)item!["kind"] == "widgets"));
        items.Single(item => (string?)item!["kind"] == "pinnedTabs")!["units"] = 60;
        StoreLayout(directory, stored.ToJsonString());
        {
            var (relaunched, _, _) = DeviceApp(directory);
            using var disposal = relaunched;
            var kept = Layout(relaunched.Send(new AdoptDeviceLayout()));
            Assert.True(kept.IsCustomized);
            Assert.Null(kept.Problem());
            Assert.True(kept.Region(LayoutEdge.Leading).AutoHides);
            Assert.Equal(Piece(made, LayoutPieceKind.OpenTabs).Id, Piece(kept, LayoutPieceKind.OpenTabs).Id);
            Assert.Contains(kept.Pieces(), piece => piece.Kind == LayoutPieceKind.Widgets);
        }
    }

    [Fact]
    public void AnEditorsChangeKeepsEverythingItSetsAndUndoRedoAndTurningTheLayoutRoundTakeItBackWhole() {
        using var directory = new StorageDirectory();
        var (app, _, _) = DeviceApp(directory);
        using var disposal = app;
        var shown = Layout(app.Send(new AdoptDeviceLayout()));
        var pins = Piece(shown, LayoutPieceKind.PinnedTabs);
        // Only the columns left empty before it change.
        var narrowed = Changed(app, shown, new SizeLayoutPiece(pins.Id, pins.Units, pins.Grows, Breadth: 2, Lead: 0));
        var moved = Changed(app, narrowed, new SizeLayoutPiece(pins.Id, pins.Units, pins.Grows, Breadth: 2, Lead: 1));
        Assert.Equal(1, Piece(moved, LayoutPieceKind.PinnedTabs).Lead);

        var undone = Layout(app.Send(new UndoLayoutChange(moved.Revision)));
        Assert.Equal(narrowed.Regions, undone.Regions);
        var redone = Layout(app.Send(new RedoLayoutChange(undone.Revision)));
        Assert.Equal(moved.Regions, redone.Regions);

        var turned = Layout(app.Send(new MirrorDeviceLayout(redone.Revision)));
        Assert.Equal(redone.Region(LayoutEdge.Leading).Items, turned.Region(LayoutEdge.Trailing).Items);
        var back = Layout(app.Send(new UndoLayoutChange(turned.Revision)));
        Assert.Equal(redone.Regions, back.Regions);

        // A place the layout no longer has leaves the piece where it stands.
        var aimed = new MoveLayoutPiece(pins, new LayoutRowTarget(LayoutEdge.Leading, Guid.NewGuid(), 0));
        Assert.Empty(app.Send(new ChangeDeviceLayout(aimed, LayoutFacts, back.Revision)).OfType<DeviceLayoutChanged>());
    }

    [Fact]
    public void TodaysLayoutHoldsEveryPinAndACustomizedOneAsManyAsItsPiece() {
        using var directory = new StorageDirectory();
        var (app, _, _) = DeviceApp(directory);
        using var disposal = app;
        var shown = Layout(app.Send(new AdoptDeviceLayout()));
        Assert.Equal(TabPlacement.PinnedCapacity, app.Query(new CountPinsHeld(shown, LayoutFacts)));
        var pins = Piece(shown, LayoutPieceKind.PinnedTabs);
        var customized = Changed(app, shown, new SizeLayoutPiece(pins.Id, Units: 1, Grows: false, pins.Breadth, pins.Lead));
        Assert.Equal(4, app.Query(new CountPinsHeld(customized, LayoutFacts)));
        var growing = Changed(app, customized, new SizeLayoutPiece(pins.Id, Units: 1, Grows: true, pins.Breadth, pins.Lead));
        Assert.Equal(TabPlacement.PinnedCapacity, app.Query(new CountPinsHeld(growing, LayoutFacts)));
    }
}
