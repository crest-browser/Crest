using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

using static CrestCore.Tests.JournalContractFixtures;
using static CrestCore.Tests.SessionFixtures;

namespace CrestCore.Tests;

/// Tidy files loose open tabs into groups it marks as its own, fills those
/// groups again on any device rather than making a second of the same name,
/// never fills a group a person made, and refuses any other tab without
/// changing anything.
public sealed class TidyIntentTests {
    #region Actions - Tests

    /// Description starts before the menu enables. Both the menu and its
    /// choice follow only the remaining loose pages, even if a menu is stale.
    [Fact]
    public void TidyOffersOnlyLooseWebPagesAndRechecksTheSuggestedPagesOnCommit() {
        var f = new BatchSpace();
        var blank = Guid.NewGuid();
        f.Session["spaces"]![0]!["tabs"]!.AsArray().Add(TabOf(blank, url: "about:blank"));
        using var device = new TestDevice(f.Session);
        var window = device.Open(f.Space, (f.Space, f.Open));
        var profile = device.Authority.Current.Spaces[0].ProfileId;
        var query = new TidyCandidates(device.Workspace, f.Space, profile);
        var menu = new SpaceHeaderMenu(device.Workspace, f.Space, ContextFor(window), TidyIsReady: true);
        MenuActionRow Tidy() => Assert.Single(device.Query(menu).Rows.OfType<MenuActionRow>(),
            row => row.Choice is SpaceMenuChoice choice && choice.Action == SpaceMenuAction.TidyOpenTabs);

        Assert.Empty(device.Query(query).TabIds);
        var first = Opened(device, window, f.Space, 2);
        Assert.Equal(4, device.Query(query).TabIds.Count);
        Assert.False(Tidy().IsEnabled);
        var last = Opened(device, window, f.Space, 2);
        var choice = new ChooseMenuEntry(Tidy().Choice, menu.Context);
        Assert.True(Tidy().IsEnabled);
        Assert.Equal([new TidyOpenTabs(f.Space)], PlatformActionsIn(device.Send(choice)));

        var candidates = device.Query(query);
        var pages = device.Authority.Current.Spaces[0].Tabs.Where(tab => candidates.TabIds.Contains(tab.Id))
            .Select(tab => new TidyPage(tab.Id, tab.Title, tab.Url!)).ToArray();
        Assert.Equal(6, candidates.TidiedCount);
        Assert.Equal(pages.Select(page => page.TabId), candidates.TabIds);
        Assert.Empty(device.Query(query with { ProfileId = Guid.NewGuid() }).TabIds);
        Assert.IsType<TabCannotBeTidied>(Assert.Throws<Rejected>(() => device.Send(
            new TidyTabs(device.Workspace, f.Space, [new("Blank", [blank, f.Open])]))).Rejection);

        // A title and even the query of an address changed while the model
        // worked. Leave both out and drop the topic left with only one tab.
        var snapshot = new TidySnapshot(profile, [.. pages.Select(page => page.TabId == first[0] ? page with { Title = "Old" }
            : page.TabId == last[0] ? page with { Address = page.Address + "?old" } : page)]);
        device.Send(new TidyTabs(device.Workspace, f.Space,
            [new("Reading", [f.Open, first[0], f.Last]), new("Recipes", last)], snapshot));
        var result = device.Authority.Current.Spaces[0];
        Assert.Equal([f.Open, f.Last], Filed(result, Assert.Single(result.Folders, folder => folder.MadeByTidy).Id));
        Assert.False(Tidy().IsEnabled);
        Assert.Empty(PlatformActionsIn(device.Send(choice)));
    }

    /// A run sorts the first 200 pages only. Private and locked Spaces
    /// disclose no candidates and refuse even a direct request to file them.
    [Fact]
    public void TidyLimitsLargeSpacesAndProtectsPrivateAndLockedTabs() {
        var (space, profile) = (Guid.NewGuid(), Guid.NewGuid());
        var ids = Enumerable.Range(0, 201).Select(_ => Guid.NewGuid()).ToArray();
        var session = SessionOf(SpaceOf(space, profile, tabs: [.. ids.Select(id => TabOf(id))]));
        using var device = new TestDevice(session);
        var query = new TidyCandidates(device.Workspace, space, profile);
        var edit = new TidyTabs(device.Workspace, space, [new("Reading", ids[..2])]);
        var selection = device.Query(query);
        Assert.Equal(ids, selection.TabIds);
        Assert.Equal(200, selection.TidiedCount);

        device.Send(new SetSpaceAccess(device.Workspace, space, SpaceAccessPolicy.DeviceOwnerAuthentication));
        Assert.Empty(device.Query(query).TabIds);
        Assert.IsType<SpaceLocked>(Assert.Throws<Rejected>(() => device.Send(edit)).Rejection);

        using var secret = new TestDevice(session, WorkspaceKind.Private);
        Assert.Empty(secret.Query(query with { WorkspaceId = secret.Workspace }).TabIds);
        Assert.IsType<UnavailableWhilePrivate>(Assert.Throws<Rejected>(() =>
            secret.Send(edit with { WorkspaceId = secret.Workspace })).Rejection);
    }

    /// Each topic becomes a group Tidy made, where its first tab was. A later
    /// Tidy fills that group, opening it, but makes its own group beside one a
    /// person made of the same name, and beside one that became a folder.
    [Fact]
    public void TidyFillsOnlyTheGroupsItMade() {
        var f = new BatchSpace();
        using var device = new TestDevice(f.Session);
        var core = device.Authority;
        var window = device.Open(f.Space, (f.Space, f.Open));
        var opened = Opened(device, window, f.Space, 7);
        var personal = Guid.NewGuid();
        device.Send(new CreateFolder(device.Workspace, f.Space, personal, TabPlacement.Current, null, "Recipes",
            FolderState.DefaultColor, "folder", [opened[5]], LeavesSplits: false, IsGroup: true));

        device.Send(new TidyTabs(device.Workspace, f.Space, [new("Reading", [f.Open, f.Last]), new("Recipes", [opened[0], opened[1]])]));

        var space = core.Current.Spaces[0];
        var reading = Assert.Single(space.Folders, folder => folder.Title == "Reading");
        var recipes = Assert.Single(space.Folders, folder => folder.Title == "Recipes" && folder.Id != personal);
        Assert.All(new[] { reading, recipes }, made =>
            Assert.Equal((true, true, TabPlacement.Current, (Guid?)null), (made.IsGroup, made.MadeByTidy, made.Location, made.ParentId)));
        Assert.False(space.Folders.Single(folder => folder.Id == personal).MadeByTidy);
        Assert.Equal([f.Open, f.Last], Filed(space, reading.Id));
        Assert.Equal(new HashSet<Guid> { opened[0], opened[1] }, Filed(space, recipes.Id).ToHashSet());
        Assert.Equal([opened[5]], Filed(space, personal));

        device.Send(new CollapseFolder(device.Workspace, f.Space, reading.Id, true));
        device.Send(new SetFolderGroup(device.Workspace, f.Space, recipes.Id, IsGroup: false));
        device.Send(new TidyTabs(device.Workspace, f.Space, [new("reading", [opened[2], opened[3]])]));
        device.Send(new TidyTabs(device.Workspace, f.Space, [new("RECIPES", [opened[4], opened[6]])]));

        space = core.Current.Spaces[0];
        var refilled = Assert.Single(space.Folders, folder => folder.Id == reading.Id);
        Assert.Equal(("Reading", false), (refilled.Title, refilled.IsCollapsed));
        var refiled = Filed(space, reading.Id);
        Assert.Equal([f.Open, f.Last], refiled[..2]);
        Assert.Equal(new HashSet<Guid> { opened[2], opened[3] }, refiled[2..].ToHashSet());
        Assert.Equal([opened[5]], Filed(space, personal));
        var made = Assert.Single(space.Folders, folder => folder.Id != personal && folder.Id != recipes.Id && folder.Title == "RECIPES");
        Assert.True(made.MadeByTidy);
    }

    /// Tidy files only an open tab outside every folder, group and split, once
    /// each, in topics of two or more; anything else is refused and nothing
    /// changes.
    [Fact]
    public void TidyRefusesAnyTabThatIsNotLooseAndOpen() {
        var f = new BatchSpace();
        using var device = new TestDevice(f.Session);
        var core = device.Authority;
        var window = device.Open(f.Space, (f.Space, f.Open));
        var loose = Opened(device, window, f.Space, 1)[0];
        var before = core.Current;

        foreach (var refused in new[] { f.Pinned, f.Saved, f.Left, f.Filed })
            Assert.IsType<TabCannotBeTidied>(Assert.Throws<Rejected>(() => device.Send(
                new TidyTabs(device.Workspace, f.Space, [new("Topic", [refused, loose])]))).Rejection);
        Assert.IsType<TabCannotBeTidied>(Assert.Throws<Rejected>(() => device.Send(new TidyTabs(device.Workspace, f.Space,
            [new("Topic", [f.Open, loose]), new("Other", [f.Last, loose])]))).Rejection);
        Assert.IsType<TidyTopicNeedsTwoTabs>(Assert.Throws<Rejected>(() => device.Send(
            new TidyTabs(device.Workspace, f.Space, [new("Topic", [f.Open, f.Last]), new("Alone", [loose])]))).Rejection);
        Assert.Same(before, core.Current);
    }

    /// A group Tidy makes on one device carries Tidy's mark in its record, so
    /// Tidy on another device fills it rather than making a second, and both
    /// devices end up with the one group holding every tab.
    [Fact]
    public void TidyOnAnotherDeviceFillsTheGroupTidyMadeHere() {
        var (space, first, second, third, fourth) = (Fixed(1_800), Fixed(1_801), Fixed(1_802), Fixed(1_803), Fixed(1_804));
        var start = SessionOf(SpaceOf(space, Fixed(1_805), tabs: [
            TabOf(first, "Pad thai", "https://example.com/pad-thai", activated: 500),
            TabOf(second, "Green curry", "https://example.com/green-curry", activated: 500),
            TabOf(third, "Tom yum", "https://example.org/tom-yum", activated: 500),
            TabOf(fourth, "Massaman", "https://example.org/massaman", activated: 500)
        ]));
        var merged = CloudHolding(start, 1_806);
        using var tidying = new SyncingDevice(start, merged(1_807));
        using var other = new SyncingDevice(start, merged(1_808));

        tidying.Edit(workspace => new TidyTabs(workspace, space, [new("Thai dishes", [first, second])]));
        var group = StoredSessionCodec.DecodeFolder(Assert.Single(SpaceIn(tidying.Session, space)!["folders"]!.AsArray())!).Id;
        Assert.True(tidying.Journal.Value(SyncRecordKind.Folder, group)!["madeByTidy"]!.GetValue<bool>());
        Settle(tidying, other);
        other.Edit(workspace => new TidyTabs(workspace, space, [new("thai dishes", [third, fourth])]));
        Settle(tidying, other);

        foreach (var device in new[] { tidying, other }) {
            var held = SpaceIn(device.Session, space)!;
            var folder = StoredSessionCodec.DecodeFolder(Assert.Single(held["folders"]!.AsArray())!);
            Assert.Equal((group, "Thai dishes", true, true), (folder.Id, folder.Title, folder.IsGroup, folder.MadeByTidy));
            Assert.Equal([first, second, third, fourth], held["tabs"]!.AsArray()
                .Where(tab => tab!["folderID"] is { } filed && StoredSessionCodec.Identity(filed) == group)
                .Select(tab => StoredSessionCodec.Identity(tab!["id"])));
        }
    }

    #endregion

    #region Actions - Fixtures

    /// Opens `count` web pages among the open tabs of `space` from `window`,
    /// each where a new tab goes.
    private static Guid[] Opened(TestDevice device, Guid window, Guid space, int count) {
        var tabs = Enumerable.Range(0, count).Select(_ => Guid.NewGuid()).ToArray();
        foreach (var (tab, index) in tabs.Select((tab, index) => (tab, index)))
            device.Send(new OpenTab(device.Workspace, window, space, tab,
                new TabContent($"https://example.org/{index}", null, $"Page {index}"), TabPlacement.Current, null, Shows: false, TabOpening.Beside));
        return tabs;
    }

    /// The tabs `folder` holds in `space`, in sidebar order.
    private static Guid[] Filed(SpaceState space, Guid folder) =>
        [.. space.Tabs.Where(tab => tab.FolderId == folder).Select(tab => tab.Id)];

    #endregion
}
