using CrestCore.Application;
using CrestCore.Contracts;
using CrestCore.Domain;

using Xunit;

namespace CrestCore.Tests;

public sealed partial class BrowserContractsTests {
    #region Actions - Typed palette

    /// The ranker still leads with its best match. Tab uses a shortcut before a suffix
    /// and a weaker match after it.
    [Fact]
    public void PaletteMatchesKeepsTheLeadAndChoosesTabForTheCurrentEdit() {
        var shown = Guid.NewGuid();
        var (session, space) = PaletteSession([
            OpenTab(shown, "Home", "https://home.example/"),
            OpenTab(Guid.NewGuid(), "Known address", "https://ytalk.example/")]);
        using var device = new TestDevice(session);
        var window = device.Open(space, (space, shown));
        var origin = new PaletteOrigin(window, space, shown, null, PaletteSurface.Location);

        var exact = device.Query(Matching(origin, "yt"));
        Assert.NotNull(exact.Continuation);
        Assert.IsType<PaletteTabTarget>(Assert.IsType<PaletteCommitMove>(Ranked(exact)[0].Primary.Move).Commit.Target);
        Assert.IsType<PaletteProviderMove>(exact.Tab.WithCompletion);
        Assert.IsType<PaletteProviderMove>(exact.Tab.WithoutCompletion);
        Assert.IsType<PaletteNextMove>(exact.Tab.AwayFromEnd);

        var prefix = device.Query(Matching(origin, "y"));
        Assert.IsType<PaletteAcceptMove>(prefix.Tab.WithCompletion);
        Assert.IsType<PaletteProviderMove>(prefix.Tab.WithoutCompletion);
        Assert.IsType<PaletteScopeMove>(device.Query(Matching(origin, "@history")).Tab.WithoutCompletion);

        var preferences = AppPreferences.Default with { Palette = PalettePreferences.Default with { SearchesSitesWithTab = false } };
        device.Send(new SetAppPreferences(device.Workspace, preferences));
        var tabOff = device.Query(Matching(origin, "yt"));
        Assert.NotEmpty(tabOff.ProviderChips);
        Assert.IsType<PaletteAcceptMove>(tabOff.Tab.WithCompletion);
        Assert.IsType<PaletteNextMove>(tabOff.Tab.WithoutCompletion);
        var entry = Assert.IsType<PaletteProviderMove>(device.Query(Matching(origin, "$yt cats")).Entry);
        Assert.Equal("cats", entry.Text);
    }

    /// A provider chip retains its action when the Space trigger is on and Tab does not enter it.
    [Fact]
    public void PaletteProviderChipNamesItsActionWhenTabIsOff() {
        var (session, space) = PaletteSession([]);
        using var device = new TestDevice(session, platform: DevicePlatform.Windows);
        var window = device.Open(space);
        var origin = new PaletteOrigin(window, space, device.Tab(window, space), null, PaletteSurface.NewTab);
        var preferences = AppPreferences.Default with {
            Palette = PalettePreferences.Default with {
                SearchesSitesWithTab = false,
                ProviderSpaceTrigger = SearchProviderSpaceTrigger.Shortcut
            }
        };
        device.Send(new SetAppPreferences(device.Workspace, preferences));

        var frame = device.Query(Matching(origin, "yt"));

        var chip = Assert.Single(frame.ProviderChips);
        Assert.Equal(BuiltInSearchProvider.YouTube, chip.Provider.BuiltIn);
        Assert.Equal("Search YouTube", chip.Title);
        Assert.Equal(chip.Provider, chip.Enter.Provider);
        Assert.Empty(chip.Enter.Text);
        Assert.IsType<PaletteNextMove>(frame.Tab.WithoutCompletion);
    }

    /// A provider or scope has its field words as soon as it is entered.
    [Fact]
    public void PaletteNarrowingMovesNameTheFieldBeforeRankingAgain() {
        var (session, space) = PaletteSession([]);
        using var device = new TestDevice(session, platform: DevicePlatform.Windows);
        var window = device.Open(space);
        var origin = new PaletteOrigin(window, space, device.Tab(window, space), null, PaletteSurface.NewTab);
        var legacy = new PaletteSuggestions(window, "yt", [], [], [], Provider: null, Scope: null,
            AllowsCompletion: false, Pasteboard: null);

        var providerOffer = device.Query(Matching(origin, "yt"));
        var provider = Assert.IsType<PaletteProviderMove>(providerOffer.Tab.WithoutCompletion);
        Assert.Equal(device.Query(legacy).OfferedSearch?.Provider, provider.Provider);
        Assert.Equal(provider, Assert.Single(providerOffer.ProviderChips).Enter);
        Assert.Equal("Search YouTube…", provider.Field.Placeholder);
        Assert.Equal("Stop searching YouTube", provider.Field.LeaveSearchLabel);
        Assert.Equal(provider.Field, device.Query(Matching(origin, "") with {
            Narrowing = new PaletteProviderFilter(provider.Provider.Name)
        }).Field);

        var scope = Assert.IsType<PaletteScopeMove>(device.Query(Matching(origin, "@history")).Tab.WithoutCompletion);
        Assert.Equal(device.Query(legacy with { Text = "@history" }).OfferedScope, scope.Scope);
        Assert.Equal("Search History…", scope.Field.Placeholder);
        Assert.Equal("Show all results", scope.Field.LeaveSearchTitle);
        Assert.Equal("Stop searching History", scope.Field.LeaveSearchLabel);
        Assert.Equal(scope.Field, device.Query(Matching(origin, "") with {
            Narrowing = new PaletteScopeFilter(scope.Scope)
        }).Field);
    }

    /// A preview ranks the Space's remembered card, and cannot activate or learn a result.
    [Fact]
    public void PalettePreviewRanksTheRememberedSpaceWithoutChangingIt() {
        var shown = Guid.NewGuid();
        var remembered = Guid.NewGuid();
        var otherTab = Guid.NewGuid();
        var (session, from) = PaletteSession([
            OpenTab(shown, "Shown", "https://shown.example/"),
            OpenTab(Guid.NewGuid(), "First Space result", "https://first.example/")]);
        var (neighbor, to) = PaletteSession([
            OpenTab(remembered, "Remembered", "https://remembered.example/"),
            OpenTab(otherTab, "Neighbor result", "https://neighbor.example/")]);
        session["spaces"]!.AsArray().Add(neighbor["spaces"]![0]!.DeepClone());
        using var device = new TestDevice(session, platform: DevicePlatform.Windows);
        var window = device.Open(from, (from, shown), (to, remembered));
        var origin = new PaletteOrigin(window, to, remembered, null, PaletteSurface.Preview);
        var question = Matching(origin, "") with { AllowsCompletion = false };

        var rows = Ranked(device.Query(question));

        Assert.DoesNotContain(rows, row => row.Row.Title == "First Space result");
        var result = Assert.Single(rows, row => row.Row.Title == "Neighbor result");
        var move = Assert.IsType<PaletteCommitMove>(result.Primary.Move);
        Assert.IsType<PaletteSourceChanged>(Assert.Throws<Rejected>(() =>
            device.Query(question with { Origin = origin with { Surface = PaletteSurface.Embedded } })).Rejection);

        var before = device.Authority.Current;
        Assert.IsType<PaletteSourceChanged>(Assert.Throws<Rejected>(() => device.Send(move.Commit)).Rejection);
        Assert.IsType<PaletteSourceChanged>(Assert.Throws<Rejected>(() => device.Send(move.Commit.Remember!)).Rejection);
        Assert.IsType<PaletteSourceChanged>(Assert.Throws<Rejected>(() =>
            device.Send(new ForgetPalettePick(origin, move.Commit.Remember!.Destination, null))).Rejection);
        Assert.Same(before, device.Authority.Current);
        Assert.Equal(from, device.Space(window));
        Assert.Equal(remembered, device.Tab(window, to));

        device.Send(new ShowSpace(window, to));
        Assert.Contains(device.Send(new ShowTab(window, to, otherTab)), change => change is WindowChanged);
        device.Send(new ShowSpace(window, from));
        Assert.IsType<PaletteSourceChanged>(Assert.Throws<Rejected>(() => device.Query(question)).Rejection);
        Assert.Contains(Ranked(device.Query(question with { Origin = origin with { TabId = otherTab } })),
            row => row.Row.Title == "Remembered");
    }

    /// Both palette paths learn the same accepted command, even if it archives the source tab.
    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void PaletteCommandLearnsInItsOriginSpaceAfterAcceptance(bool archivesTab) {
        var command = archivesTab ? ShortcutCommand.ArchiveTab : ShortcutCommand.ShowHistory;
        var tab = Guid.NewGuid();
        var (session, spaceId) = PaletteSession([OpenTab(tab, "Notes", "https://notes.example/")]);
        var clock = new TestClock(DateTimeOffset.UtcNow);

        PaletteMemory Learn(bool typed) {
            using var app = new CrestApp(new AppConfiguration(null, DevicePlatform.Windows), clock, new TestIds());
            app.RegisterEngine(new EngineRegistration(EngineKind.Chromium, EngineCapability.Required, IsDefault: true), _ => { });
            var workspace = TestWorkspaces.Open(app, session);
            var window = Guid.NewGuid();
            app.Send(new OpenWindow(window, workspace, Saved: false, CopyingWindowId: null, ShowingSpaceId: spaceId,
                [new ShownTab(spaceId, tab)], RestoresTabs: true));
            var origin = new PaletteOrigin(window, spaceId, tab, null, PaletteSurface.NewTab);
            string text = command.Title;
            Intent intent;
            if (typed) {
                var row = Ranked(app.Query(Matching(origin, text))).Single(result => result.Row.Command == command);
                intent = Assert.IsType<PaletteCommandMove>(row.Primary.Move).Remember!;
            } else {
                var row = app.Query(new PaletteSuggestions(window, text, [new PaletteCommand(command, text, command.Section.Title)], [], [],
                    Provider: null, Scope: null, AllowsCompletion: true, Pasteboard: null))
                    .Groups.SelectMany(group => group.Rows).Single(result => result.Command == command);
                intent = new RecordPaletteChoice(window, text, row);
            }

            var changes = app.Send(new PerformCommand(command, ContextFor(window)));
            var space = app.Workspace(workspace).Current.Space(spaceId)!;
            if (archivesTab) {
                Assert.DoesNotContain(space.Tabs, entry => entry.Id == tab);
                Assert.Contains(space.ArchivedTabs, entry => entry.Tab.Id == tab);
            } else {
                Assert.Contains(space.Tabs, entry => entry.Id == tab);
                Assert.Contains(new ToggleUtility(UtilitySurface.History), PlatformActionsIn(changes));
            }
            app.Send(intent);
            return app.Device.MemoryOf(spaceId);
        }

        var legacy = Learn(typed: false);
        var typed = Learn(typed: true);
        Assert.Single(typed.Choices);
        Assert.Equal(legacy.Choices.ToArray(), typed.Choices.ToArray());
        Assert.Equal(legacy.Places, typed.Places);
    }

    /// A move to another Space learns in the Space that ranked the row.
    [Fact]
    public void PaletteSpaceCommitLearnsWhereItStarted() {
        var (session, from, shown) = RankingSpace();
        var (other, to) = PaletteSession([]);
        var target = other["spaces"]![0]!.DeepClone();
        target["name"] = "Destination";
        session["spaces"]!.AsArray().Add(target);
        using var device = new TestDevice(session);
        var window = device.Open(from, (from, shown));
        var origin = new PaletteOrigin(window, from, shown, null, PaletteSurface.Location);
        var question = Matching(origin, "Destination");
        var row = Assert.Single(Ranked(device.Query(question)), row => row.Row.SubjectId == to);
        var move = Assert.IsType<PaletteSpaceMove>(row.Primary.Move);
        var before = row.Row.Reason;

        device.Send(move.Commit);

        Assert.Equal(to, device.Space(window));
        var fromAgain = device.Open(from, (from, shown));
        var learned = Ranked(device.Query(Matching(origin with { WindowId = fromAgain }, "Destination")))
            .Single(row => row.Row.SubjectId == to);
        Assert.NotEqual(PaletteReason.Learned, before);
        Assert.Equal(PaletteReason.Learned, learned.Row.Reason);
    }

    /// A row from a source that was replaced cannot select a tab or record a pick.
    [Fact]
    public void RefusedPaletteCommitLeavesTheWindowAndMemoryAlone() {
        var (session, space, shown) = RankingSpace();
        using var device = new TestDevice(session);
        var window = device.Open(space, (space, shown));
        var origin = new PaletteOrigin(window, space, shown, null, PaletteSurface.Location);
        var commit = Assert.IsType<PaletteCommitMove>(Ranked(device.Query(Matching(origin, "parl")))[0].Primary.Move).Commit;
        var before = device.Authority.Current;

        var stale = origin with { PageId = Guid.NewGuid() };
        Assert.IsType<PaletteSourceChanged>(Assert.Throws<Rejected>(() =>
            device.Send(commit with { Origin = stale, Remember = commit.Remember! with { Origin = stale } })).Rejection);

        Assert.Same(before, device.Authority.Current);
        Assert.Equal(shown, device.Tab(window, space));
        var history = device.Query(Matching(origin, "parl") with { AllowsCompletion = false });
        Assert.DoesNotContain(Ranked(history), row => row.Row.Reason == PaletteReason.Learned);
    }

    /// History and its learned picks disappear together when the displayed row is forgotten.
    [Fact]
    public void PaletteForgetRemovesHistoryAndItsRememberedChoice() {
        var (session, space) = PaletteSession([], ("https://news.example.org/today", "Today News", 1, 2, 1));
        using var device = new TestDevice(session);
        var window = device.Open(space);
        var origin = new PaletteOrigin(window, space, device.Tab(window, space), null, PaletteSurface.NewTab);
        var question = Matching(origin, "today news");
        var row = Assert.Single(Ranked(device.Query(question)), row => row.Row.Kind == PaletteRowKind.History);
        var commit = Assert.IsType<PaletteCommitMove>(row.Primary.Move).Commit;
        // Leave the history row in the list while recording its destination.
        device.Send(commit.Remember!);
        var learned = Assert.Single(Ranked(device.Query(question)), candidate => candidate.Id == row.Id);
        Assert.Equal(PaletteReason.Learned, learned.Row.Reason);

        device.Send(learned.Forget!);

        Assert.Empty(device.Authority.Current.Space(space)!.History);
        device.Authority.Apply(new NavigationRecord(Guid.NewGuid(), space, device.Clock.Now, null, "https://news.example.org/today",
            "Today News", null, Guid.NewGuid()));
        Assert.DoesNotContain(Ranked(device.Query(question)), row => row.Row.Reason == PaletteReason.Learned);
    }

    /// Learning changes the ordering of tied scoped history results, while the subject's key remains the same.
    [Fact]
    public void AResultKeepsItsIdentityWhenLearningMovesIt() {
        var (session, space) = PaletteSession([], ("https://first.example.org/", "News one", 1, 2, 1),
            ("https://second.example.org/", "News two", 1, 2, 1));
        using var device = new TestDevice(session);
        var window = device.Open(space);
        var origin = new PaletteOrigin(window, space, device.Tab(window, space), null, PaletteSurface.NewTab);
        var question = Matching(origin, "news") with { Narrowing = new PaletteScopeFilter(PaletteScope.History) };
        var before = Ranked(device.Query(question));
        var second = before[1];
        var commit = Assert.IsType<PaletteCommitMove>(second.Primary.Move).Commit;

        device.Send(commit.Remember!);

        var after = Ranked(device.Query(question));
        Assert.Equal(second.Id, after[0].Id);
        Assert.Equal(PaletteReason.Learned, after[0].Row.Reason);
        Assert.NotEqual(second.Row.Reason, after[0].Row.Reason);
    }

    /// A fallback survives page creation and belongs only to the tab the commit opened.
    [Fact]
    public void PaletteFallbackWaitsForThePickedTabsFirstLoad() {
        var shown = Guid.NewGuid();
        var (session, space) = PaletteSession([OpenTab(shown, "Home", "https://home.example/")]);
        using var device = new TestDevice(session);
        var binding = new RecordingEngine();
        device.Register(binding);
        var window = device.Open(space, (space, shown));
        var origin = new PaletteOrigin(window, space, shown, null, PaletteSurface.NewTab);
        var row = Ranked(device.Query(Matching(origin, "unreachable.example")))[0];
        var commit = Assert.IsType<PaletteCommitMove>(row.Primary.Move).Commit;
        var target = Assert.IsType<PaletteAddressTarget>(commit.Target);
        Assert.NotNull(target.HttpFallback);

        device.Send(commit);
        var picked = device.Tab(window, space);
        Assert.NotNull(picked);
        Assert.NotEqual(shown, picked);
        var otherPage = device.ShowPage(window, space, shown, PageSnapshot.Blank);
        device.Send(new LoadAddress(otherPage, target.Address));
        var failure = new PageFailure(NavigationError.SecureConnectionFailed, target.Address, ReplacedDocument: true, "net", -113);
        int commands = binding.Commands.Count;
        device.Report(new NavigationFailed(otherPage, failure));
        Assert.Equal(commands, binding.Commands.Count);

        var pickedPage = device.ShowPage(window, space, picked, PageSnapshot.Blank);
        device.Send(new LoadAddress(pickedPage, target.Address));
        device.Report(new NavigationFailed(pickedPage, failure));
        Assert.Equal(new LoadPage(pickedPage, target.HttpFallback), binding.Commands[^1]);
    }

    /// Asks the typed palette to rank an ordinary edit.
    private static PaletteMatches Matching(PaletteOrigin origin, string text) =>
        new(origin, text, new PaletteUnfiltered(), AllowsCompletion: true, Pasteboard: null, Remote: null);

    /// The rows in their keyboard order.
    private static IReadOnlyList<PaletteRankedRow> Ranked(PaletteFrame frame) =>
        [.. frame.Groups.SelectMany(group => group.Rows)];

    #endregion
}
