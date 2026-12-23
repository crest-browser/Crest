using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

using static CrestCore.Tests.LayoutFixtures;

namespace CrestCore.Tests;

/// A layout as its editor shows it: every piece stands once, in the edge that
/// holds it, whatever the window that draws the layout hides, moves or folds.
public sealed class StandingLayoutTests {
    #region Actions - Reading

    /// `layout` in the editor of a window 800 tall that shows its page only,
    /// while `stretch` is dragged.
    private static StandingLayout Standing(CrestApp app, DeviceLayout layout, double width, LayoutStretch? stretch = null) =>
        app.Query(new StandLayout(layout,
            new WindowFacts(width, 800, LayoutEdge.StandardSideWidth, SidebarShown: false, SidebarDocked: false, PageOnly: true,
                LayoutGrid.DesignedGap, Drawing),
            new LayoutColumnFacts(LayoutGrid.DesignedGap, Drawing.TabRowPitch, PinnedHeight: 48, TileInset: 4, Drawing.WidgetsHeight,
                PinCount: 3, ExtensionPins: 2, StretchId: null, StretchLength: 0, Drawing.SpaceCount),
            new LayoutEditorFacts(BlockGap: 8, TitleLine: null, MostPins: 3, PinnedPitch: 56, PinnedGap: 8,
                new LayoutPinRows(Requested: 4, MinimumTileWidth: 48, TileSpacing: 8, TileInset: 4),
                new LayoutGripFacts(RingLine: 3, Thickness: 7, Length: 24, Least: 10, Reach: 4, Clearance: 2, PlateInset: 1, GrabberReach: 6,
                    HandleLength: 64, HandleDepth: 16, CornerHandle: 28, Badge: 18, BadgeReach: 11)),
            stretch, Carried: null));

    /// Whether two pieces stand the same, the buttons of a group among them,
    /// whose list a record tells apart by which list it is.
    private static bool StandAlike(StandingPiece one, StandingPiece other) =>
        one with { Buttons = other.Buttons } == other && one.Buttons.SequenceEqual(other.Buttons);

    private static IEnumerable<Guid> Pieces(LayoutRegion region) => region.Items.SelectMany(item => item.Pieces()).Select(piece => piece.Id);

    #endregion

    [Theory]
    [InlineData(false, 1280)]
    [InlineData(false, 640)]
    [InlineData(true, 1280)]
    [InlineData(true, 640)]
    public void EveryPieceStandsOnceInTheEdgeThatHoldsIt(bool onWindows, double width) {
        using var app = onWindows ? new CrestApp(new AppConfiguration(null, DevicePlatform.Windows)) : new CrestApp();
        var layout = Layout(app.Send(new AdoptDeviceLayout()));
        foreach (var preset in LayoutPreset.All) {
            layout = Layout(app.Send(new ApplyLayoutPreset(preset, layout.Revision)));
            var standing = Standing(app, layout, width);
            Assert.Equal(layout.Pieces().Select(piece => piece.Id).Order(), standing.Pieces.Select(piece => piece.Id).Order());
            Assert.Equal(layout.Regions.Where(region => region.IsOpen).Select(region => region.Edge.Name).Order(),
                standing.Window.Edges.Select(edge => edge.Edge.Name).Order());
            foreach (var edge in standing.Window.Edges) {
                Assert.False(edge.Hides);
                var held = Pieces(layout.Region(edge.Edge)).ToHashSet();
                foreach (var piece in standing.Pieces.Where(piece => held.Contains(piece.Id) && !piece.IsFolded)) {
                    Assert.InRange(piece.Frame.X, edge.Frame.X - 0.5, edge.Frame.MaxX);
                    Assert.InRange(piece.Frame.MaxX, edge.Frame.X, edge.Frame.MaxX + 0.5);
                    // Nothing stands under a Windows window's own buttons.
                    Assert.False(standing.Window.Buttons is { } buttons && buttons.Frame.Intersects(piece.Frame));
                }
            }
        }
    }

    [Fact]
    public void ADraggedEdgeReachesAsFarAsThePointerAndLaysOutAtItsStop() {
        using var app = new CrestApp();
        var layout = Layout(app.Send(new AdoptDeviceLayout()));
        var settled = Standing(app, layout, 1280);
        var dragged = Standing(app, layout, 1280, new LayoutStretch(LayoutEdge.Leading, Reach: 310, Stop: LayoutEdge.StandardSideWidth));
        Assert.Equal(310, dragged.Window.Edges.Single().Frame.Width);
        Assert.Equal(310, dragged.Window.Stage.Page.X);
        Assert.Equal(settled.Pieces, dragged.Pieces, StandAlike);

        // A closed bar pulled open takes its room before it holds a row.
        var opening = Standing(app, layout, 1280, new LayoutStretch(LayoutEdge.Top, Reach: 20, Stop: 0));
        Assert.Equal(20, opening.Window.Stage.Page.Y);
        Assert.Empty(opening.Window.Corners);
        Assert.Equal(settled.Pieces, opening.Pieces, StandAlike);
    }
}
