using System.Text.Json.Nodes;

using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

/// A window's layout is device state: it follows today's settings until the
/// person customizes it, survives a relaunch, refuses a stale or broken edit,
/// never drops a conditional piece, and keeps whatever a later build added.
public sealed partial class BrowserContractsTests {
    private static DeviceLayout Layout(IReadOnlyList<Change> changes) => changes.OfType<DeviceLayoutChanged>().Last().Layout;

    /// `layout` with its top bar holding a row of `pieces` added to the end.
    private static DeviceLayout WithTopRow(DeviceLayout layout, params LayoutItem[] pieces) => layout with {
        Regions = [.. layout.Regions.Select(region => region.Edge == LayoutEdge.Top
            ? region with { Extent = region.Items.Count + 1, Items = [.. region.Items, new LayoutRow(Guid.NewGuid(), pieces)] }
            : region)]
    };

    [Fact]
    public void TheLayoutFollowsTodaysSettingsUntilItIsCustomizedAndACustomizedLayoutSurvivesARelaunch() {
        using var directory = new StorageDirectory();
        DeviceLayout customized;
        {
            var (app, _, _) = DeviceApp(directory);
            using var disposal = app;
            var compatible = Layout(app.Send(new AdoptDeviceLayout()));
            Assert.False(compatible.IsCustomized);
            Assert.Null(compatible.Problem());
            Assert.Empty(compatible.Region(LayoutEdge.Top).Items);

            var onTop = Layout(app.Send(new ChooseAddressBarPlacement(AddressBarPlacement.Top)));
            Assert.Single(onTop.Region(LayoutEdge.Top).Items);
            Assert.Null(onTop.Problem());

            var spacer = new LayoutPiece(Guid.NewGuid(), LayoutPieceKind.FlexibleSpace, 1, true);
            customized = Layout(app.Send(new ReviseDeviceLayout(WithTopRow(onTop, spacer), onTop.Revision)));
            Assert.True(customized.IsCustomized);
            Assert.Equal(onTop.Revision + 1, customized.Revision);

            // A customized layout no longer follows the settings.
            Assert.Empty(app.Send(new ChooseAddressBarPlacement(AddressBarPlacement.Sidebar)).OfType<DeviceLayoutChanged>());
        }
        {
            var (relaunched, _, _) = DeviceApp(directory);
            using var disposal = relaunched;
            Assert.Equal(customized, Layout(relaunched.Send(new AdoptDeviceLayout())));
            var reset = Layout(relaunched.Send(new ResetDeviceLayout(customized.Revision)));
            Assert.False(reset.IsCustomized);
            Assert.Equal(customized.Revision + 1, reset.Revision);
        }
    }

    [Fact]
    public void EveryPresetIsALayoutTheDeviceKeepsOnEitherSide() {
        using var app = new CrestApp();
        foreach (var onRight in new[] { false, true }) {
            app.Send(new SetAppearanceSwitch(AppearanceSwitch.SidebarOnRight, onRight));
            foreach (var preset in LayoutPreset.All) {
                var shown = Layout(app.Send(new AdoptDeviceLayout()));
                var applied = Layout(app.Send(new ApplyLayoutPreset(preset, shown.Revision)));
                Assert.True(applied.IsCustomized);
                Assert.Null(applied.Problem());
            }
        }
    }

    [Fact]
    public void AStaleOrBrokenLayoutIsRefusedAndNothingChanges() {
        using var app = new CrestApp();
        var shown = Layout(app.Send(new AdoptDeviceLayout()));
        var pieces = shown.Pieces().ToList();
        Assert.IsType<LayoutOutdated>(Assert.Throws<Rejected>(() => app.Send(new ReviseDeviceLayout(shown, shown.Revision + 3))).Rejection);

        // Removing the open tabs, or placing a second address field, breaks a rule.
        var withoutTabs = shown with {
            Regions = [.. shown.Regions.Select(region => region with {
                Items = [.. region.Items.Where(item => item is not LayoutPiece { Kind: var kind } || kind != LayoutPieceKind.OpenTabs)]
            })]
        };
        var refused = Assert.Throws<Rejected>(() => app.Send(new ReviseDeviceLayout(withoutTabs, shown.Revision)));
        Assert.Equal(LayoutProblem.MissingOpenTabs, Assert.IsType<LayoutRefused>(refused.Rejection).Problem);
        var twoFields = WithTopRow(shown, new LayoutPiece(Guid.NewGuid(), LayoutPieceKind.AddressField, 6, true));
        Assert.Equal(LayoutProblem.RepeatedPiece, app.Query(new CheckDeviceLayout(twoFields)).Problem);

        // A spacer ahead of the window buttons pushes them off the top edge.
        var spacerFirst = WithTopRow(shown, new LayoutPiece(Guid.NewGuid(), LayoutPieceKind.FlexibleSpace, 1, true));
        var side = spacerFirst.Region(LayoutEdge.Leading);
        var moved = spacerFirst with {
            Regions = [.. spacerFirst.Regions.Select(region => region.Edge == LayoutEdge.Leading
                ? region with { Items = [new LayoutRow(Guid.NewGuid(), [new LayoutPiece(Guid.NewGuid(), LayoutPieceKind.NewTab, 1, false)]), .. side.Items] }
                : region)]
        };
        Assert.Equal(LayoutProblem.WindowButtonsPlace, app.Query(new CheckDeviceLayout(moved)).Problem);
        Assert.Equal(shown, Layout(app.Send(new AdoptDeviceLayout())));
    }

    [Fact]
    public void DoneDropsOnlyEmptyRowsAndKeepsAConditionalOnlyBar() {
        using var app = new CrestApp();
        var shown = Layout(app.Send(new AdoptDeviceLayout()));
        var update = shown.Pieces().Single(piece => piece.Kind == LayoutPieceKind.SoftwareUpdate);
        var withoutUpdate = shown with {
            Regions = [.. shown.Regions.Select(region => region with {
                Items = [.. region.Items.Where(item => item.Id != update.Id)]
            })]
        };
        var conditional = WithTopRow(withoutUpdate, update with { Units = 3 }, new LayoutPiece(Guid.NewGuid(), LayoutPieceKind.FlexibleSpace, 1, true));
        var draft = conditional with {
            Regions = [.. conditional.Regions.Select(region => region.Edge == LayoutEdge.Bottom
                ? region with { Extent = 1, Items = [new LayoutRow(Guid.NewGuid(), [])] }
                : region)]
        };
        var kept = Layout(app.Send(new ReviseDeviceLayout(draft, shown.Revision)));
        Assert.Empty(kept.Region(LayoutEdge.Bottom).Items);
        Assert.Equal(0, kept.Region(LayoutEdge.Bottom).Extent);
        var bar = Assert.Single(kept.Region(LayoutEdge.Top).Items);
        Assert.Contains(((LayoutRow)bar).Items, item => item.Id == update.Id);
    }

    [Fact]
    public void ALayoutKeepsWhatALaterBuildAddedAndALaterShapeIsNeverOverwritten() {
        using var memory = new CrestApp();
        var shown = Layout(memory.Send(new AdoptDeviceLayout())) with { IsCustomized = true };
        var later = Guid.NewGuid();

        // A later build adds a piece this build does not know, an edge and a member.
        var document = JsonNode.Parse(DeviceLayoutDocument.Write(shown, kept: null))!.AsObject();
        var leading = document["regions"]!.AsArray().First(region => (string?)region!["edge"] == "leading")!;
        leading["items"]!.AsArray().Add(new JsonObject { ["id"] = later.ToString(), ["kind"] = "weather", ["city"] = "Lisbon" });
        document["regions"]!.AsArray().Add(new JsonObject { ["edge"] = "notch", ["items"] = new JsonArray() });
        document["theme"] = "dusk";
        var written = document.ToJsonString();

        var read = DeviceLayoutDocument.Read(written)!;
        var kept = Assert.Single(read.Region(LayoutEdge.Leading).Items.OfType<LayoutKeptItem>());
        Assert.Equal(later, kept.Id);
        Assert.Null(read.Problem());

        // A kept item cannot stand ahead of the window buttons either.
        var side = read.Region(LayoutEdge.Leading);
        var first = read with {
            Regions = [.. read.Regions.Select(region => region.Edge == LayoutEdge.Leading
                ? region with { Items = [kept, .. side.Items.Where(item => item.Id != later)] }
                : region)]
        };
        Assert.Equal(LayoutProblem.WindowButtonsPlace, first.Problem());

        // Saving a moved layout over it gives back what this build did not read.
        var moved = read with {
            Regions = [.. read.Regions.Select(region => region.Edge == LayoutEdge.Leading
                ? region with { Items = [side.Items[0], kept, .. side.Items.Skip(1).Where(item => item.Id != later)] }
                : region)]
        };
        var rewritten = DeviceLayoutDocument.Write(moved, written);
        Assert.Contains("Lisbon", rewritten, StringComparison.Ordinal);
        Assert.Contains("notch", rewritten, StringComparison.Ordinal);
        Assert.Contains("dusk", rewritten, StringComparison.Ordinal);
        Assert.Equal(later, DeviceLayoutDocument.Read(rewritten)!.Region(LayoutEdge.Leading).Items[1].Id);

        using var directory = new StorageDirectory();
        {
            var (app, _, _) = DeviceApp(directory);
            using var disposal = app;
            var adopted = Layout(app.Send(new AdoptDeviceLayout()));
            app.Send(new ReviseDeviceLayout(adopted, adopted.Revision));
        }
        using (var store = SqliteConnection.Open(directory.File, Sqlite.OpenReadWrite))
            store.Execute("UPDATE device_layout SET document = json_set(document, '$.schema', 2)");
        {
            var (relaunched, _, _) = DeviceApp(directory);
            using var disposal = relaunched;
            var future = Layout(relaunched.Send(new AdoptDeviceLayout()));
            Assert.True(future.IsReadOnly);
            Assert.False(future.IsCustomized);
            Assert.IsType<LayoutReadOnly>(Assert.Throws<Rejected>(() => relaunched.Send(new ResetDeviceLayout(future.Revision))).Rejection);
        }
    }
}
