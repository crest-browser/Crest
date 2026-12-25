using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

using static CrestCore.Tests.LayoutFixtures;

namespace CrestCore.Tests;

/// What the editor of a window arranged by touch learns of the pieces it
/// draws, and what it offers to set of them.
public sealed class TouchEditorTests {
    #region Static Variables

    private static readonly LayoutFrame Window = new(0, 0, 1210, 834);

    #endregion

    #region Actions - Standing

    /// `layout` in its editor beside a sidebar 280 wide and between bars 60
    /// deep, its pieces drawn at `frames`.
    private static StandTouchLayout Drawn(DeviceLayout layout, IReadOnlyList<TouchFrame> frames, bool readsRightToLeft = false) => new(layout,
        new TouchWindowFacts(Window.Width, SidebarWidth: 280, SidebarShown: true, LayoutEdge.Leading, HasSystemColumn: false, WindowButtons: null,
            LayoutEdge.Leading, PlaysMedia: false, PinnedTabs: 2, Spaces: 2, IsArranging: true),
        new TouchEditorFacts(Window, new(readsRightToLeft ? 0 : 280, 60, 930, 714), Column: null, frames, readsRightToLeft, MostPins: 2,
            PinnedPitch: 56, PinnedGap: 8, EditFacts.PinRows));

    /// `shown` with its bottom bar holding `pieces` alone, each it holds
    /// elsewhere taken out.
    private static DeviceLayout WithBar(DeviceLayout shown, params LayoutPiece[] pieces) => shown with {
        Regions = [.. shown.Regions.Select(region => region.Edge == LayoutEdge.Bottom
            ? region with { Extent = 1, Items = [new LayoutRow(Guid.NewGuid(), pieces)] }
            : region with { Items = [.. region.Items.Select(item => item is LayoutRow row
                ? row with { Items = [.. row.Items.Where(held => pieces.All(piece => piece.Id != held.Id))] } : item)
                .Where(item => pieces.All(piece => piece.Id != item.Id) && item is not LayoutRow { Items.Count: 0 })] })]
    };

    private static LayoutPiece Field(DeviceLayout layout) => layout.Pieces().Single(piece => piece.Kind == LayoutPieceKind.AddressField);

    #endregion

    #region Actions - Testing

    [Fact]
    public void AnAddressFieldInABarGoesDownToThreeCellsAndKeepsThem() {
        using var app = new CrestApp(new AppConfiguration(null, DevicePlatform.Mobile));
        var shown = Layout(app.Send(new AdoptTouchLayout(HasSystemColumn: false)));
        var field = Field(shown);
        shown = Layout(app.Send(new ChangeDeviceLayout(new MoveLayoutPiece(field, new LayoutOpenEdgeTarget(LayoutEdge.Bottom)), EditFacts,
            shown.Revision)));
        var described = app.Query(new DescribeTouchLayoutPiece(Drawn(shown, [new(field.Id, new(284, 780, 922, 44))]), EditFacts, field.Id, null));
        var size = Assert.IsType<LayoutSizeControl>(described.Rows.Single(row => row.Setting == LayoutPieceSetting.Size).Control);
        Assert.Equal(3, size.Columns!.Least);

        shown = Layout(app.Send(new ChangeDeviceLayout(new SizeLayoutPiece(field.Id, 3, Grows: false, 0, 0), EditFacts, shown.Revision)));
        Assert.Null(app.Query(new CheckDeviceLayout(shown)).Problem);
        var saved = DeviceLayoutDocument.Write(shown, DeviceLayoutItems.None, kept: null, WindowButtonsRule.System);
        Assert.Equal(3, Field(DeviceLayoutDocument.Read(saved!, WindowButtonsRule.System).Layout!).Units);
        var row = Assert.IsType<LayoutRow>(shown.Region(LayoutEdge.Bottom).Items.Single());
        shown = Layout(app.Send(new ChangeDeviceLayout(new MoveLayoutPiece(LayoutPiece.Running(Guid.NewGuid(), BrowserCommand.SharePage),
            new LayoutRowTarget(LayoutEdge.Bottom, row.Id, 0)), EditFacts, shown.Revision)));
        shown = Layout(app.Send(new ChangeDeviceLayout(new MoveLayoutPiece(Field(shown), new LayoutRowTarget(LayoutEdge.Bottom, row.Id, 0)),
            EditFacts, shown.Revision)));
        Assert.Equal(3, Field(shown).Units);
        Assert.Equal(144, app.Query(Drawn(shown, [])).Window.Sizings.Single(sizing => sizing.PieceId == field.Id).Width);
    }

    /// The Mac's field keeps the least it always had.
    [Fact]
    public void AFieldForAPointerStillTakesFiveCells() {
        using var app = new CrestApp();
        var shown = Layout(app.Send(new ApplyLayoutPreset(LayoutPreset.TopBar, Layout(app.Send(new AdoptDeviceLayout())).Revision)));
        Assert.Equal(5, app.Query(LayoutFixtures.Drawn(shown, 1280)).Pieces.Single(piece => piece.Id == Field(shown).Id).Resizing.Span!.Minimum);
    }

    [Fact]
    public void AGroupsButtonsShareItsFrameInOneLineAndItOffersNoSplitNorSize() {
        using var app = new CrestApp(new AppConfiguration(null, DevicePlatform.Mobile));
        var shown = Layout(app.Send(new AdoptTouchLayout(HasSystemColumn: false)));
        var cells = new[] { BrowserCommand.Back, BrowserCommand.Forward, BrowserCommand.SharePage }
            .Select(command => new LayoutActionCell(Guid.NewGuid(), command, Hides: false)).ToList();
        var group = new LayoutPiece(Guid.NewGuid(), LayoutPieceKind.Actions, Units: 1, Grows: false) { Actions = new(LayoutSplit.Columns, cells) };
        var drawn = Drawn(WithBar(shown, group), [new(group.Id, new(292, 780, 144, 44))]);

        var stood = app.Query(drawn).Pieces.Single(piece => piece.Id == group.Id);
        Assert.Equal([292.0, 342, 392], stood.Buttons.Select(button => button.Frame.X));
        Assert.All(stood.Buttons, button => Assert.Equal((44.0, 44.0), (button.Frame.Width, button.Frame.Height)));
        var settings = app.Query(new DescribeTouchLayoutPiece(drawn, EditFacts, group.Id, null)).Rows.Select(row => row.Setting).ToList();
        Assert.Equal([LayoutPieceSetting.GroupButtons, LayoutPieceSetting.JoinsAction], settings);
    }

    /// A piece nobody sized reads as the size it is drawn at, and one that says
    /// no frame is folded away.
    [Fact]
    public void AnUnsizedPieceReadsAsTheSizeItIsDrawnAt() {
        using var app = new CrestApp(new AppConfiguration(null, DevicePlatform.Mobile));
        var shown = Layout(app.Send(new AdoptTouchLayout(HasSystemColumn: false)));
        var pins = new LayoutPiece(Guid.NewGuid(), LayoutPieceKind.PinnedTabs, Units: 5, Grows: false);
        var layout = WithBar(shown, pins);
        var drawn = Drawn(layout, [new(pins.Id, new(292, 780, 194, 44))]);
        var described = app.Query(new DescribeTouchLayoutPiece(drawn, EditFacts, pins.Id, null));
        Assert.Equal(4, Assert.IsType<LayoutSizeControl>(described.Rows.Single(row => row.Setting == LayoutPieceSetting.Size).Control).StandsColumns);
        Assert.True(app.Query(Drawn(layout, [])).Pieces.Single(piece => piece.Id == pins.Id).IsFolded);
    }

    /// The layout's leading side is the window's left, so where the window
    /// reads from the right it stands at the far end.
    [Fact]
    public void ASideStandsWhereTheWindowHasItWhicheverWayItReads() {
        using var app = new CrestApp(new AppConfiguration(null, DevicePlatform.Mobile));
        var shown = Layout(app.Send(new AdoptTouchLayout(HasSystemColumn: false)));
        var tabs = shown.Pieces().Single(piece => piece.Kind == LayoutPieceKind.OpenTabs);
        double Start(bool readsRightToLeft) => app.Query(Drawn(shown, [], readsRightToLeft)).Pieces.Single(piece => piece.Id == tabs.Id).Reach.X;
        Assert.Equal((8, 938), (Start(false), Start(true)));
    }

    #endregion
}
