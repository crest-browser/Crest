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

    /// `layout` with a second side open across from its sidebar, `extent`
    /// wide with `items` down it, its top corner `owner`'s.
    private static DeviceLayout WithFarSide(DeviceLayout layout, double extent, LayoutCornerOwner owner, params LayoutItem[] items) => layout with {
        Regions = [.. layout.Regions.Select(region => region.Edge == LayoutEdge.Trailing ? new LayoutRegion(region.Edge, extent, false, items) : region)],
        Corners = [.. layout.Corners, new LayoutCornerRegion(LayoutCorner.TopTrailing, owner, [])]
    };

    /// `layout` in a window 1280 by 800 that keeps the standard sidebar.
    private static WindowPlacement Placed(CrestApp app, DeviceLayout layout, bool shown = true, bool docked = true, bool pageOnly = false,
        bool fullScreen = false, double width = 1280) =>
        app.Query(new PlaceWindow(layout, new WindowFacts(width, 800, LayoutEdge.StandardSideWidth, shown, docked, pageOnly,
            LayoutGrid.DesignedGap, Drawing, fullScreen)));

    private static string Text(LayoutFrame frame) => FormattableString.Invariant($"{frame.X},{frame.Y} {frame.Width}x{frame.Height}");

    /// Everything a window's own buttons move: where they stand, the band
    /// they stand in, each edge with what it gives them, and the page.
    private static string Told(WindowPlacement placed) => string.Join("; ", new[] {
        placed.Buttons is { } buttons ? $"buttons {Text(buttons.Frame)}{(buttons.Hides ? " hiding" : "")}" : "no buttons",
        placed.Buttons?.Band is { } band ? $"band {Text(band.Frame)} takes {band.Reserve} holds {band.Lead.Count}" : "no band"
    }.Concat(placed.Edges.Select(edge =>
        $"{edge.Edge.Name} {Text(edge.Frame)} takes {edge.Reserve}{(edge.HeadEndInset > 0 ? $" gives {edge.HeadEndInset}" : "")}"))
        .Append($"page {Text(placed.Stage.Page)}"));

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

    [Theory]
    [InlineData(false, false, true, true, false, false,
        "buttons 1142,0 138x48; band 289,0 991x48 takes 48 holds 0; leading 0,0 289x800 takes 289; page 289,48 991x752")]
    [InlineData(false, false, true, false, false, false,
        "buttons 1142,0 138x48; band 0,0 1280x48 takes 48 holds 0; leading 0,48 289x752 takes 0; page 0,48 1280x752")]
    [InlineData(false, false, false, false, false, false,
        "buttons 1142,0 138x48; band 0,0 1280x48 takes 48 holds 1; leading 0,48 289x752 takes 0; page 0,48 1280x752")]
    [InlineData(false, false, true, false, true, false,
        "buttons 1142,0 138x48 hiding; band 0,0 1280x48 takes 0 holds 0; leading 0,0 289x800 takes 0; page 0,0 1280x800")]
    [InlineData(false, false, true, true, false, true,
        "no buttons; no band; leading 0,0 289x800 takes 289; page 289,0 991x800")]
    [InlineData(false, false, false, false, false, true,
        "no buttons; no band; leading 0,0 289x800 takes 0; page 0,0 1280x800")]
    [InlineData(false, true, true, true, false, false,
        "buttons 1142,0 138x52; no band; top 0,0 1142x52 takes 52; leading 0,52 289x748 takes 289; page 289,52 991x748")]
    [InlineData(false, true, true, false, false, false,
        "buttons 1142,0 138x52; no band; top 0,0 1142x52 takes 52; leading 0,52 289x748 takes 0; page 0,52 1280x748")]
    [InlineData(false, true, false, false, false, false,
        "buttons 1142,0 138x52; no band; top 0,0 1142x52 takes 52; leading 0,52 289x748 takes 0; page 0,52 1280x748")]
    [InlineData(false, true, true, false, true, false,
        "buttons 1142,0 138x52 hiding; no band; top 0,0 1142x52 takes 0; leading 0,0 289x800 takes 0; page 0,0 1280x800")]
    [InlineData(false, true, true, true, false, true,
        "no buttons; no band; top 0,0 1280x52 takes 52; leading 0,52 289x748 takes 289; page 289,52 991x748")]
    [InlineData(false, true, false, false, false, true,
        "no buttons; no band; top 0,0 1280x52 takes 52; leading 0,52 289x748 takes 0; page 0,52 1280x748")]
    [InlineData(true, false, true, true, false, false,
        "buttons 1142,0 138x48; band 0,0 991x48 takes 48 holds 0; trailing 991,0 289x800 takes 289 gives 138; page 0,48 991x752")]
    [InlineData(true, false, true, false, false, false,
        "buttons 1142,0 138x48; band 0,0 1280x48 takes 48 holds 0; trailing 991,48 289x752 takes 0; page 0,48 1280x752")]
    [InlineData(true, false, false, false, false, false,
        "buttons 1142,0 138x48; band 0,0 1280x48 takes 48 holds 1; trailing 991,48 289x752 takes 0; page 0,48 1280x752")]
    [InlineData(true, false, true, false, true, false,
        "buttons 1142,0 138x48 hiding; band 0,0 1280x48 takes 0 holds 0; trailing 991,0 289x800 takes 0 gives 138; page 0,0 1280x800")]
    [InlineData(true, false, true, true, false, true,
        "no buttons; no band; trailing 991,0 289x800 takes 289; page 0,0 991x800")]
    [InlineData(true, false, false, false, false, true,
        "no buttons; no band; trailing 991,0 289x800 takes 0; page 0,0 1280x800")]
    [InlineData(true, true, true, true, false, false,
        "buttons 1142,0 138x52; no band; top 0,0 1142x52 takes 52; trailing 991,52 289x748 takes 289; page 0,52 991x748")]
    [InlineData(true, true, true, false, false, false,
        "buttons 1142,0 138x52; no band; top 0,0 1142x52 takes 52; trailing 991,52 289x748 takes 0; page 0,52 1280x748")]
    [InlineData(true, true, false, false, false, false,
        "buttons 1142,0 138x52; no band; top 0,0 1142x52 takes 52; trailing 991,52 289x748 takes 0; page 0,52 1280x748")]
    [InlineData(true, true, true, false, true, false,
        "buttons 1142,0 138x52 hiding; no band; top 0,0 1142x52 takes 0; trailing 991,0 289x800 takes 0; page 0,0 1280x800")]
    [InlineData(true, true, true, true, false, true,
        "no buttons; no band; top 0,0 1280x52 takes 52; trailing 991,52 289x748 takes 289; page 0,52 991x748")]
    [InlineData(true, true, false, false, false, true,
        "no buttons; no band; top 0,0 1280x52 takes 52; trailing 991,52 289x748 takes 0; page 0,52 1280x748")]
    public void TodaysLayoutLeavesTheCornerToTheWindowButtons(bool onRight, bool fieldOnTop, bool shown, bool docked, bool pageOnly,
        bool fullScreen, string expected) {
        using var app = WindowsApp();
        var placed = Placed(app, Today(app, onRight, fieldOnTop), shown, docked, pageOnly, fullScreen);
        Assert.Equal(expected, Told(placed));
        // Every piece a hidden sidebar gives the band has a size there.
        Assert.All(placed.Buttons?.Band?.Lead ?? [], piece => Assert.Contains(placed.Sizings, sizing => sizing.ComponentId == piece.Id));
    }

    [Fact]
    public void WhateverElseReachesTheCornerMakesRoomThere() {
        using var app = WindowsApp();
        var bar = Today(app, onRight: false, fieldOnTop: true);
        var plain = Today(app, onRight: false, fieldOnTop: false);
        LayoutItem share = new LayoutRow(Guid.NewGuid(), [LayoutPiece.Running(Guid.NewGuid(), BrowserCommand.SharePage)]);
        void Stands(string expected, DeviceLayout layout) {
            Assert.Null(layout.Problem(WindowButtonsRule.Caption));
            Assert.Equal(expected, Told(Placed(app, layout)));
        }
        // A side's first row stops short of them, and is wide enough to.
        Stands("buttons 1142,0 138x52; no band; top 0,0 991x52 takes 52; leading 0,52 289x748 takes 289; "
            + "trailing 991,0 289x800 takes 289 gives 138; page 289,52 702x748", WithFarSide(bar, 289, LayoutCornerOwner.Side, share));
        Stands("buttons 1142,0 138x48; band 289,0 772x48 takes 48 holds 0; leading 0,0 289x800 takes 289; "
            + "trailing 1061,0 219x800 takes 219 gives 138; page 289,48 772x752", WithFarSide(plain, 100, LayoutCornerOwner.Side, share));
        // A rail has no row to give them, so it stands under the bar or the band.
        Stands("buttons 1142,0 138x52; no band; top 0,0 1142x52 takes 52; leading 0,52 289x748 takes 289; "
            + "trailing 1228,52 52x748 takes 52; page 289,52 939x748", WithFarSide(bar, 52, LayoutCornerOwner.Side));
        Stands("buttons 1142,0 138x48; band 289,0 991x48 takes 48 holds 0; leading 0,0 289x800 takes 289; "
            + "trailing 1228,48 52x752 takes 52; page 289,48 939x752", WithFarSide(plain, 52, LayoutCornerOwner.Side));
        // A corner of its own keeps its row clear of them.
        var own = Placed(app, WithFarSide(bar, 289, LayoutCornerOwner.Own));
        Assert.Equal(138, own.Corners.Single(corner => corner.Corner == LayoutCorner.TopTrailing).EndInset);
        Assert.Equal(new LayoutFrame(0, 0, 991, 52), own.Edges.Single(edge => edge.Edge == LayoutEdge.Top).Frame);

        // Beside a side on show they stay, though the bar hides.
        var hiding = WithFarSide(bar, 289, LayoutCornerOwner.Side, share);
        hiding = hiding with { Regions = [.. hiding.Regions.Select(region => region.Edge == LayoutEdge.Top ? region with { AutoHides = true } : region)] };
        Assert.False(Placed(app, hiding).Buttons!.Hides);
        Assert.True(Placed(app, hiding, pageOnly: true).Buttons!.Hides);

        // A bar that hides gives the side its corner back, so a narrow side
        // under one is wide enough for its row beside them too, at all times.
        var under = WithFarSide(bar, 100, LayoutCornerOwner.Bar, share);
        DeviceLayout Top(Func<LayoutRegion, LayoutRegion> change) => under with {
            Regions = [.. under.Regions.Select(region => region.Edge == LayoutEdge.Top ? change(region) : region)]
        };
        foreach (var (layout, shown, pageOnly) in new[] {
            (under, true, false), (under, true, true), (Top(region => region with { AutoHides = true }), true, false),
            (Top(region => region with { HidesWithSidebar = true }), true, false), (Top(region => region with { HidesWithSidebar = true }), false, false)
        }) {
            Assert.Null(layout.Problem(WindowButtonsRule.Caption));
            var far = Placed(app, layout, shown, pageOnly: pageOnly).Edges.Single(edge => edge.Edge == LayoutEdge.Trailing);
            Assert.Equal(219, far.Frame.Width);
            Assert.Equal(pageOnly || layout.Region(LayoutEdge.Top).AutoHides || !shown ? 138 : 0, far.HeadEndInset);
        }
    }
}
