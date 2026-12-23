using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

using static CrestCore.Tests.LayoutFixtures;
using static CrestCore.Tests.StorageFixtures;

namespace CrestCore.Tests;

/// A window whose platform keeps its buttons in the top right corner, as
/// Windows does: what its layout holds, and where everything stands round
/// buttons that are no piece of it.
public sealed class CaptionWindowTests {
    #region Static Variables

    private static readonly LayoutPart Menu = new(LayoutPieceKind.AppMenu);
    private static readonly LayoutPart Space = new(LayoutPieceKind.FlexibleSpace);
    private static readonly LayoutPart Field = new(LayoutPieceKind.AddressField);
    private static readonly LayoutPart Back = LayoutPart.Of(BrowserCommand.Back);
    private static readonly LayoutPart Forward = LayoutPart.Of(BrowserCommand.Forward);
    private static readonly LayoutPart Reload = LayoutPart.Of(BrowserCommand.ReloadOrStop);

    #endregion

    #region Actions - Reading

    private static CrestApp WindowsApp(StorageDirectory? directory = null) =>
        new(new AppConfiguration(directory?.Path, DevicePlatform.Windows));

    /// The layout today's settings describe there.
    private static DeviceLayout Today(CrestApp app, bool onRight, bool fieldOnTop) {
        app.Send(new SetAppearanceSwitch(AppearanceSwitch.SidebarOnRight, onRight));
        app.Send(new ChooseAddressBarPlacement(fieldOnTop ? AddressBarPlacement.Top : AddressBarPlacement.Sidebar));
        return Layout(app.Send(new AdoptDeviceLayout()));
    }

    private static List<LayoutPart> Parts(IEnumerable<LayoutItem> items) =>
        [.. items.SelectMany(item => item.Pieces()).SelectMany(piece => piece.Parts)];

    #endregion

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void TodaysLayoutStartsWithCrestsMenuAndHoldsNoWindowButtons(bool onRight) {
        using var app = WindowsApp();
        var side = onRight ? LayoutEdge.Trailing : LayoutEdge.Leading;
        LayoutPart[] foot = [LayoutPart.Of(BrowserCommand.ToggleLibrary), new(LayoutPieceKind.SpaceSwitcher), LayoutPart.Of(BrowserCommand.ToggleSidebar)];

        var inSidebar = Today(app, onRight, fieldOnTop: false);
        Assert.Null(inSidebar.Problem(WindowButtonsRule.Caption));
        Assert.Equal([side], inSidebar.Regions.Where(region => region.IsOpen).Select(region => region.Edge));
        var rows = inSidebar.Region(side).Items.OfType<LayoutRow>().ToList();
        Assert.Equal([Menu, Space, Back, Forward, Reload], Parts([rows[0]]));
        Assert.Equal(onRight ? foot.Reverse() : foot, Parts([rows[1]]));

        // Across the top it is one row the window's whole width, over a
        // sidebar whose head has nothing left to hold.
        var onTop = Today(app, onRight, fieldOnTop: true);
        Assert.Null(onTop.Problem(WindowButtonsRule.Caption));
        Assert.Equal([Menu, Back, Forward, Reload, Field, new(LayoutPieceKind.PinnedExtensions)], Parts(onTop.Region(LayoutEdge.Top).Items));
        Assert.Single(onTop.Region(side).Items.OfType<LayoutRow>());
        var corner = Assert.Single(onTop.Corners);
        Assert.Equal((side, LayoutEdge.Top, LayoutCornerOwner.Bar), (corner.Corner.Side, corner.Corner.Bar, corner.Owner));
    }

    [Fact]
    public void EachPlatformKeepsItsOwnWindowPieceAndRefusesTheOther() {
        using var windows = WindowsApp();
        using var mac = new CrestApp();
        var layout = Today(windows, onRight: false, fieldOnTop: false);
        var other = Layout(mac.Send(new AdoptDeviceLayout()));
        Assert.Equal(LayoutProblem.NoForm, layout.Problem(WindowButtonsRule.Leading));
        Assert.Equal(LayoutProblem.NoForm, other.Problem(WindowButtonsRule.Caption));

        var menu = layout.Pieces().Single(piece => piece.Kind == LayoutPieceKind.AppMenu);
        Assert.Equal(LayoutProblem.MissingAppMenu, layout.Removing(menu.Id).Layout.Problem(WindowButtonsRule.Caption));
        // Where the menu stands is the person's choice, as nothing draws over it.
        Assert.Null(layout.Repaired(WindowButtonsRule.Caption).Problem(WindowButtonsRule.Caption));

        // A layout of the other platform's keeps everything both offer.
        var repaired = other.Repaired(WindowButtonsRule.Caption);
        Assert.Null(repaired.Problem(WindowButtonsRule.Caption));
        Assert.Equal(other.Pieces().Where(piece => piece.Kind != LayoutPieceKind.WindowButtons).Select(piece => piece.Id).Order(),
            repaired.Pieces().Where(piece => piece.Kind != LayoutPieceKind.AppMenu).Select(piece => piece.Id).Order());
    }

    [Fact]
    public void AChangedLayoutSurvivesARelaunch() {
        using var directory = new StorageDirectory();
        DeviceLayout kept;
        using (var app = WindowsApp(directory)) {
            var shown = Today(app, onRight: false, fieldOnTop: true);
            kept = Layout(app.Send(new ApplyLayoutPreset(LayoutPreset.TabStrip, shown.Revision)));
        }
        using var again = WindowsApp(directory);
        var read = Layout(again.Send(new AdoptDeviceLayout()));
        Assert.True(read.IsCustomized);
        Assert.Equal(kept.Pieces().Select(piece => piece.Id), read.Pieces().Select(piece => piece.Id));
    }
}
