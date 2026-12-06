using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

/// The groups Settings search opens: on every page the core describes,
/// exactly the groups the page shows, each found by its rows' titles, and on
/// the pages a platform still draws, every group of their outline, which the
/// platform then shows or hides itself; and that the command palette finds a
/// Settings page by the words of its groups too.
public sealed partial class BrowserContractsTests {
    #region Actions - Search Index

    [Theory]
    [MemberData(nameof(SettingsPlatforms))]
    public void SettingsSearchOpensExactlyTheGroupsEachCorePageShows(string platformName) {
        using var device = SettingsDevice(DevicePlatform.Named(platformName)!);
        var space = FirstSpace(device);
        var entries = device.Query(new SettingsSearchIndex(device.Workspace, OperatingSystemFeature.All, space)).Entries;
        var catalog = device.Query(new SettingsCatalog());

        foreach (var destination in catalog.Offered) {
            if (CorePage(() => SettingsPage(device, destination)) is not { } page) continue;
            AssertSearchFinds(page, [.. entries.Where(entry => entry.Target.Destination == destination && entry.Target.SpaceTab is null)]);
        }
        foreach (var tab in catalog.SpaceTabs) {
            if (CorePage(() => SpaceTab(device, tab, space)) is not { } page) continue;
            AssertSearchFinds(page, [.. entries.Where(entry => entry.Target.SpaceTab == tab)]);
        }
    }

    [Fact]
    public void SettingsSearchListsEveryGroupOfAPageTheMacDrawsItself() {
        using var device = SettingsDevice(DevicePlatform.Desktop);
        var entries = device.Query(new SettingsSearchIndex(device.Workspace, OperatingSystemFeature.All)).Entries;

        // No agent is connected, yet the group that lists connected agents
        // is there for the Mac to show when one is.
        Assert.Equal([
            SettingsSection.AgentAccess, SettingsSection.AgentConnection, SettingsSection.AgentSpaces, SettingsSection.AgentScripts,
            SettingsSection.AgentSessions, SettingsSection.AllowedAgents
        ], entries.Where(entry => entry.Target.Destination == SettingsDestination.Agents).Select(entry => entry.Target.Section));
        Assert.Contains(new SettingsItemTitleText(SettingsItem.StopAllAgents),
            Assert.Single(entries, entry => entry.Target.Section == SettingsSection.AgentSessions).Terms);
        Assert.DoesNotContain(entries, entry => entry.Target.SpaceTab is not null);
    }

    [Fact]
    public void ThePaletteFindsASettingsPageByTheWordsOfItsSections() {
        var (session, space) = PaletteSession([]);
        using var device = new TestDevice(session, platform: DevicePlatform.Desktop);
        var window = device.Open(space);
        var origin = new PaletteOrigin(window, space, device.Tab(window, space), null, PaletteSurface.Location);
        PaletteTextAliases noAliases = new([], []);

        // Tidy is a group of Tabs, and Material a row of More Customization,
        // which the Mac's palette finds through Appearance.
        foreach (var (query, page) in new[] { ("Tidy", SettingsDestination.Tabs), ("Material", SettingsDestination.LookAndFeel) }) {
            var rows = Ranked(device.Query(new LocalizedPaletteMatches(Matching(origin, query), noAliases)));
            Assert.Contains(rows, row => row.Row.SettingsPage == page.Name);
        }
    }

    /// The page `answer` gives, or null for one the platform draws itself.
    private static SettingsPageContentAnswer? CorePage(Func<SettingsPageContentAnswer> answer) {
        try {
            return answer();
        } catch (InvalidOperationException) {
            return null;
        }
    }

    /// Asserts that `entries` open each group of `page` that has rows, in
    /// order, and that each is found by every row's title.
    private static void AssertSearchFinds(SettingsPageContentAnswer page, IReadOnlyList<SettingsSearchEntry> entries) {
        var groups = page.Sections.Where(section => section.Rows.Count > 0).ToList();
        Assert.Equal(groups.Select(section => section.Section), entries.Select(entry => entry.Target.Section));
        Assert.All(groups.Zip(entries), pair => Assert.All(pair.First.Rows,
            row => Assert.Contains(row.Title, pair.Second.Terms.Prepend(pair.Second.Title))));
    }

    #endregion
}
