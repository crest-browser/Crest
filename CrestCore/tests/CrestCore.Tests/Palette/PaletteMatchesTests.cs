using System.Text.Json.Nodes;

using CrestCore.Application;
using CrestCore.Contracts;
using CrestCore.Domain;

using Xunit;

using static CrestCore.Tests.PaletteFixtures;
using static CrestCore.Tests.SessionFixtures;

namespace CrestCore.Tests;

public sealed class PaletteMatchesTests {
    #region Actions - Private addresses

    [Theory]
    [InlineData("user:secret@printer", "https://user:secret@printer")]
    [InlineData("user:secret@example.org", "https://user:secret@example.org")]
    [InlineData("https://user:secret@printer", "https://user:secret@printer")]
    [InlineData("user:secret@", null)]
    [InlineData("user:pa/ss@host", null)]
    [InlineData("user:pa?ss@host", null)]
    [InlineData("user:pa#ss@host", null)]
    [InlineData("https://user:secret@printer:bad", null)]
    [InlineData("site:https://user:secret@host", null)]
    [InlineData("site:user:pa/ss@host", null)]
    [InlineData("intitle:user:pa/ss@host", null)]
    [InlineData("SITE:site:user:pa/ss@host", null)]
    [InlineData("site:example.com/user:secret@host", null)]
    [InlineData("site:https:/user:secret@host", null)]
    [InlineData("site:user:2024/secret@host", null)]
    [InlineData("https:///user:secret@example.com", null)]
    [InlineData("https:/user:secret@example.com", null)]
    [InlineData("https//user:secret@example.com", null)]
    [InlineData("https;//user:secret@example.com", null)]
    [InlineData("//user:secret@example.com", null)]
    [InlineData("\u200Ehttps://user:secret@host", null)]
    [InlineData("\uFEFFhttps://user:secret@example.com", null)]
    [InlineData("\u201Chttps://user:secret@host\u201D", null)]
    public void PasswordsNeverBecomeSearchesOrSuggestions(string input, string? expected) {
        var (session, space) = PaletteSession([]);
        session["spaces"]![0]!["browsingPreferences"]!["searchSuggestionsEnabled"] = true;
        using var device = new TestDevice(session);
        var window = device.Open(space);
        var question = Asking(device, window, input);
        var frame = device.Query(question);
        Assert.Null(frame.SuggestionAddress);
        if (expected is null) {
            Assert.Empty(Ranked(frame));
        } else {
            var pick = Assert.Single(Ranked(frame));
            Assert.Null(Assert.IsType<PaletteCommitMove>(pick.Primary.Move).Commit.Remember);
            var row = pick.Row;
            Assert.Equal(PaletteRowKind.OpenAddress, row.Kind);
            Assert.Equal(expected, row.Address);
            Assert.Null(row.HttpFallback);
        }
    }

    /// A password goes out unencrypted only to this device or its own network.
    [Theory]
    [InlineData("admin:pw@localhost:3000", "http://admin:pw@localhost:3000", null)]
    [InlineData("admin:pw@nas.local", "http://admin:pw@nas.local", null)]
    [InlineData("admin:pw@192.168.1.1", "https://admin:pw@192.168.1.1", "http://admin:pw@192.168.1.1")]
    [InlineData("admin:pw@[fe80::1]", "http://admin:pw@[fe80::1]", null)]
    [InlineData("admin:pw@[2001:db8::1]", "https://admin:pw@[2001:db8::1]", null)]
    [InlineData("admin:pw@203.0.113.7", "https://admin:pw@203.0.113.7", null)]
    [InlineData("admin:pw@example.org", "https://admin:pw@example.org", null)]
    [InlineData("admin:p.w@printer", "https://admin:p.w@printer", null)]
    [InlineData("admin:pw@printer/a.b", "https://admin:pw@printer/a.b", null)]
    [InlineData("printer:pw@printer", "https://printer:pw@printer", null)]
    [InlineData("admin:pw@example.", "https://admin:pw@example.", null)]
    public void ALoginKeepsHttpOnlyForALocalAddress(string input, string address, string? fallback) {
        var (session, space) = PaletteSession([]);
        session["spaces"]![0]!["browsingPreferences"]!["searchSuggestionsEnabled"] = true;
        using var device = new TestDevice(session);
        var frame = device.Query(Asking(device, device.Open(space), input));
        var row = Assert.Single(Ranked(frame)).Row;
        Assert.Equal((PaletteRowKind.OpenAddress, address, fallback), (row.Kind, row.Address, row.HttpFallback));
        Assert.Null(frame.SuggestionAddress);
    }

    [Theory]
    [InlineData("site:medium.com/@username")]
    [InlineData("npm:@types/node")]
    [InlineData("npm:@types/node@18")]
    public void WordsWithAnAtSignButNoPasswordSearchWithoutSuggestions(string text) {
        var (session, space) = PaletteSession([]);
        session["spaces"]![0]!["browsingPreferences"]!["searchSuggestionsEnabled"] = true;
        using var device = new TestDevice(session);
        var frame = device.Query(Asking(device, device.Open(space), text));
        Assert.Equal(PaletteRowKind.Search, Ranked(frame)[0].Row.Kind);
        Assert.Null(frame.SuggestionAddress);
    }

    /// The palette reads text of any length before it refuses what is too long.
    [Fact]
    public void AVeryLongChainOfSearchOperatorsIsRead() {
        string text = string.Concat(Enumerable.Repeat("site:", 40_000)) + "a/@";
        var (session, space) = PaletteSession([]);
        using var device = new TestDevice(session);
        Assert.Null(device.Query(Asking(device, device.Open(space), text)).SuggestionAddress);
    }

    [Fact]
    public void OnlyEligibleEditsReachTheDefaultOrSelectedSuggestionProvider() {
        var (session, space) = PaletteSession([]);
        session["spaces"]![0]!["browsingPreferences"]!["searchSuggestionsEnabled"] = true;
        using var device = new TestDevice(session);
        var window = device.Open(space);
        var question = Asking(device, window, "ordinary query");
        var provider = Assert.IsType<PaletteNarrowMove>(device.Query(question with { Text = "g" }).Tab.WithoutCompletion);
        foreach (var input in new[] { question, question with { Narrowing = new PaletteProviderFilter(provider.Provider!.Name) } }) {
            foreach (string text in new[] {
                "24/7", "AC/DC", "what is example.com?", "node.js?", "john:", "john: list", "john@example", "192.168.", "10.0", "10:",
                "printer.local", "example.com", "https://", "site:google", "why does user:", "what is https://example.com/private"
            }) {
                Assert.True(device.Query(input with { Text = text }).SuggestionAddress is not null, text);
            }
            foreach (string text in new[] {
                "john:p", "first_last:sec", "https://user:sec", "user:secret@printer", "john@example.com",
                "john:1", "ssh john:123456", "10:30", "16:9", "meeting 10:30 @office", "how to configure localhost:8080",
                "192.168.1.1", "[::1]", "localhost:8080", "https://example.com", "example.com/private",
                "file:///Users/alex/My Documents", "check (https://user:pass@host)",
                "debug https://example.com?token=secret", "open example.com/path#token", "why does user:p", "why does user:pass@host fail",
                "site:https://user:p", "site:user:p", "find site:user:p",
                "find //user:p", "find https://site:p", "find x/user:pass@host", "find https:///user:pass@host", "find user:pass@host/https://example.com"
            }) {
                Assert.True(device.Query(input with { Text = text }).SuggestionAddress is null, text);
            }
        }
    }

    [Theory]
    [InlineData("from:boss@company.com")]
    [InlineData("cc:team@example.com")]
    [InlineData("custom:value@example.com")]
    [InlineData("user:secret@printer")]
    public void SelectingAProviderAllowsExplicitSearchWithoutSendingSensitiveSuggestions(string text) {
        var (session, space) = PaletteSession([]);
        session["spaces"]![0]!["browsingPreferences"]!["searchSuggestionsEnabled"] = true;
        using var device = new TestDevice(session);
        var question = Asking(device, device.Open(space), "g");
        var provider = Assert.IsType<PaletteNarrowMove>(device.Query(question).Tab.WithoutCompletion).Provider!;
        var frame = device.Query(question with { Text = text, Narrowing = new PaletteProviderFilter(provider.Name) });
        Assert.Null(frame.SuggestionAddress);
        var pick = Assert.Single(Ranked(frame));
        Assert.Equal(PaletteRowKind.Search, pick.Row.Kind);
        var move = Assert.IsType<PaletteCommitMove>(pick.Primary.Move);
        device.Send(move.Commit);
        Assert.Equal(provider.Search(text), device.Authority.Current.ViewedSpace(space)!.Tabs.Single().Url);
    }

    [Fact]
    public void PickingALocalMatchDoesNotLearnAnEmbeddedPassword() {
        const string text = "check (https://user:pass@host)";
        var shown = Guid.NewGuid();
        var target = Guid.NewGuid();
        var (session, space) = PaletteSession([
            OpenTab(shown, "Home", "https://home.example/"),
            OpenTab(target, text, "https://example.org/")]);
        using var device = new TestDevice(session);
        var window = device.Open(space, (space, shown));
        CommitPalettePick Pick(string input) {
            var frame = device.Query(Asking(device, window, input));
            var choice = Assert.Single(Ranked(frame), pick => pick.Row.TabId == target);
            return Assert.IsType<PaletteCommitMove>(choice.Primary.Move).Commit;
        }
        Assert.NotNull(Pick("check").Remember);
        Assert.Null(Pick(text).Remember);
    }

    [Theory]
    [InlineData("note:call bob@noon")]
    [InlineData("TODO:email alex@example.com")]
    [InlineData("why does user:pass@host fail")]
    [InlineData("check (https://user:pass@host)")]
    public void SentencesWithAColonAndAtSignCanStillBeSearched(string text) {
        var (session, space) = PaletteSession([]);
        session["spaces"]![0]!["browsingPreferences"]!["searchSuggestionsEnabled"] = true;
        using var device = new TestDevice(session);
        var question = Asking(device, device.Open(space), text);
        var frame = device.Query(question);
        Assert.Equal(PaletteRowKind.Search, Ranked(frame)[0].Row.Kind);
        Assert.Null(frame.SuggestionAddress);
    }

    #endregion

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
        Assert.NotNull(Assert.IsType<PaletteNarrowMove>(exact.Tab.WithCompletion).Provider);
        Assert.NotNull(Assert.IsType<PaletteNarrowMove>(exact.Tab.WithoutCompletion).Provider);
        Assert.IsType<PaletteNextMove>(exact.Tab.AwayFromEnd);

        var prefix = device.Query(Matching(origin, "y"));
        Assert.IsType<PaletteAcceptMove>(prefix.Tab.WithCompletion);
        Assert.NotNull(Assert.IsType<PaletteNarrowMove>(prefix.Tab.WithoutCompletion).Provider);
        var history = device.Query(Matching(origin, "@history"));
        Assert.Equal(PaletteScope.History, Assert.IsType<PaletteNarrowMove>(history.Tab.WithoutCompletion).Scope);

        var preferences = AppPreferences.Default with { Palette = PalettePreferences.Default with { SearchesSitesWithTab = false } };
        device.Send(new SetAppPreferences(device.Workspace, preferences));
        var tabOff = device.Query(Matching(origin, "yt"));
        Assert.NotEmpty(tabOff.ProviderChips);
        Assert.IsType<PaletteAcceptMove>(tabOff.Tab.WithCompletion);
        Assert.IsType<PaletteNextMove>(tabOff.Tab.WithoutCompletion);
        var entry = device.Query(Matching(origin, "$yt cats"));
        Assert.Equal(BuiltInSearchProvider.YouTube, entry.Search?.Provider?.BuiltIn);
        Assert.Equal("cats", entry.EnteredText);
    }

    /// Keyboard movement wraps through both rows and sections. Return before the list opens
    /// is limited to the field's address, even when a clipboard offer leads the results.
    [Fact]
    public void PaletteKeyboardDestinationsBelongToTheDisplayedFrame() {
        var (session, space, shown) = RankingSpace();
        using var device = new TestDevice(session, platform: DevicePlatform.Desktop);
        var window = device.Open(space, (space, shown));
        device.Send(new SetPaletteSourceOffered(device.Workspace, PaletteSource.PasteAndGo, true));
        var question = Asking(device, window, "") with { Pasteboard = "https://clipboard.example/" };

        var resting = device.Query(question);
        var rows = Ranked(resting);
        Assert.Contains(rows, row => row.Row.Kind == PaletteRowKind.PasteAndGo);
        Assert.Null(resting.LocationIndex);
        Assert.True(resting.Groups.Count > 1);
        Assert.Equal(rows.Count - 1, rows[0].Previous);
        Assert.Equal(0, rows[^1].Next);
        Assert.Equal(resting.Groups[^1].Rows[0].Index, rows[0].PreviousSection);
        Assert.Equal(0, rows[^1].NextSection);
        Assert.Equal(resting.Groups[1].Rows[0].Index, rows[0].NextSection);

        var typed = device.Query(question with { Text = "https://typed.example/" });
        Assert.NotNull(typed.LocationIndex);
        var location = Ranked(typed)[typed.LocationIndex.Value];
        Assert.Equal("https://typed.example/", location.Row.Address);
        Assert.Null(location.EditableAddress);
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
        Assert.Equal(new PaletteProviderFilter(chip.Provider.Name), chip.Enter.Narrowing);
        Assert.IsType<PaletteNextMove>(frame.Tab.WithoutCompletion);
    }

    /// A provider or scope has its field words as soon as it is entered.
    [Fact]
    public void PaletteNarrowingMovesNameTheFieldBeforeRankingAgain() {
        var (session, space) = PaletteSession([]);
        using var device = new TestDevice(session, platform: DevicePlatform.Windows);
        var window = device.Open(space);
        var origin = new PaletteOrigin(window, space, device.Tab(window, space), null, PaletteSurface.NewTab);
        var providerOffer = device.Query(Matching(origin, "yt"));
        var provider = Assert.IsType<PaletteNarrowMove>(providerOffer.Tab.WithoutCompletion);
        Assert.Equal(BuiltInSearchProvider.YouTube, provider.Provider?.BuiltIn);
        Assert.Equal(provider, Assert.Single(providerOffer.ProviderChips).Enter);
        Assert.Equal("Search YouTube…", provider.Placeholder);
        Assert.Equal("Stop searching YouTube", provider.LeaveSearchLabel);
        Assert.Equal(provider, device.Query(Matching(origin, "") with { Narrowing = provider.Narrowing }).Search);

        var scope = Assert.IsType<PaletteNarrowMove>(device.Query(Matching(origin, "@history")).Tab.WithoutCompletion);
        Assert.Equal(PaletteScope.History, scope.Scope);
        Assert.Equal("Search History…", scope.Placeholder);
        Assert.Equal("Show all results", scope.LeaveSearchTitle);
        Assert.Equal("Stop searching History", scope.LeaveSearchLabel);
        Assert.Equal(scope, device.Query(Matching(origin, "") with { Narrowing = scope.Narrowing }).Search);
    }

    [Theory]
    [InlineData("g", "google", "https://www.google.com/", "https://www.google.com/search?q=fresh%20coffee")]
    [InlineData("gm", "googleMaps", "https://www.google.com/maps", "https://www.google.com/maps/search/?api=1&query=fresh%20coffee")]
    [InlineData("gi", "googleImages", "https://images.google.com/", "https://www.google.com/search?udm=2&q=fresh%20coffee")]
    [InlineData("aimode", "googleAIMode", "https://www.google.com/aimode", "https://www.google.com/search?udm=50&q=fresh%20coffee")]
    [InlineData("duckai", "duckAI", "https://duck.ai/", "https://duckduckgo.com/?q=fresh%20coffee&ia=chat")]
    [InlineData("copilot", "copilotSearch", "https://www.bing.com/copilotsearch", "https://www.bing.com/copilotsearch?q=fresh%20coffee")]
    [InlineData("kagiai", "kagiAssistant", "https://kagi.com/assistant", "https://kagi.com/assistant?q=fresh%20coffee")]
    [InlineData("figma", "figmaCommunity", "https://www.figma.com/community",
        "https://www.figma.com/community/search?query=fresh%20coffee&resource_type=mixed&sort_by=relevancy&editor_type=all")]
    public void EnteringASearchProviderOffersItsHomeUntilTypingAQuery(string shortcut, string provider, string homeAddress,
        string resultsAddress) {
        var (session, space) = PaletteSession([]);
        using var device = new TestDevice(session);
        device.Send(new SetSearchProviderEnabled(BuiltInSearchProvider.Named(provider)!, true));
        var window = device.Open(space);
        var origin = new PaletteOrigin(window, space, device.Tab(window, space), null, PaletteSurface.NewTab);
        var tab = Assert.IsType<PaletteNarrowMove>(device.Query(Matching(origin, shortcut)).Tab.WithoutCompletion);
        Assert.Equal(BuiltInSearchProvider.Named(provider), tab.Provider?.BuiltIn);
        var entered = Matching(origin, "") with { Narrowing = tab.Narrowing };

        var home = device.Query(entered);
        var move = Assert.IsType<PaletteCommitMove>(Assert.Single(Ranked(home)).Primary.Move);
        Assert.Equal(homeAddress, Assert.IsType<PaletteAddressTarget>(move.Commit.Target).Address);
        Assert.Null(home.SuggestionAddress);
        device.Send(move.Commit);
        Assert.Equal(homeAddress, device.Authority.Current.ViewedSpace(space)!.Tabs.Single().Url);

        var typed = device.Query(entered with {
            Origin = origin with { TabId = device.Tab(window, space) },
            Text = "fresh coffee"
        });
        var search = Assert.IsType<PaletteCommitMove>(Ranked(typed)[0].Primary.Move);
        Assert.Equal(resultsAddress, Assert.IsType<PaletteAddressTarget>(search.Commit.Target).Address);
    }

    /// The words a platform hands over once rename and find entries in every
    /// search beside their English names, but cannot offer an unavailable
    /// command.
    [Fact]
    public void WordsHandedOverOnceNameAndFindTheOfferedCatalog() {
        var (session, space) = PaletteSession([]);
        using var device = new TestDevice(session);
        var window = device.Open(space);
        var origin = new PaletteOrigin(window, space, device.Tab(window, space), null, PaletteSurface.Location);
        device.Send(new UseCatalogWords(new([
            new(BrowserCommand.ShowHistory, "Afficher le journal", "Bibliothèque", "pages visitées"),
            new(BrowserCommand.FindNext, "Journal suivant", "Page", "")
        ], [new(CommandTag.CleanUp, "Nettoyage", "ranger")], [new(KeyName.Command, "commande")], [new(FixedShortcut.Quit, "Quitter Crest")], "aucun",
            [new(SettingsDestination.Search, "Recherche", "commandes de recherche")])));

        IReadOnlyList<PaletteRankedRow> Found(string text) => Ranked(device.Query(Matching(origin, text)));
        foreach (var text in new[] { "journal", "visitees", "show history" })
            Assert.Contains(Found(text), row => row.Row.Command == BrowserCommand.ShowHistory && row.Row.Title == "Afficher le journal");
        Assert.DoesNotContain(Found("journal"), row => row.Row.Command == BrowserCommand.FindNext);
        var destination = Assert.Single(Found("commandes de recherche"), row => row.Row.SettingsPage == SettingsDestination.Search.Name);
        Assert.Equal(SettingsDestination.Search, Assert.IsType<PaletteSettingsMove>(destination.Primary.Move).Destination);

        IReadOnlyList<CommandMatch> Shortcuts(string text) => device.Query(new ReadShortcutSettings(text, ShortcutFilter.Everything, Keys: null, Keeping: null)).Matches.Matches;
        Assert.Contains(new CommandMatch(BrowserCommand.ClearOtherTabs, "Nettoyage"), Shortcuts("nettoyage"));
        Assert.Equal([BrowserCommand.SelectTab3], Shortcuts("select tab 3").Select(match => match.Command));
        Assert.Equal([BrowserCommand.ShowHistory], Shortcuts("commande y").Select(match => match.Command));
        Assert.Equal([FixedShortcut.Quit], device.Query(new ReadShortcutSettings("quitter", ShortcutFilter.SetBySystem, Keys: null, Keeping: null)).Matches.Fixed);
    }

    /// A section's name lists the whole section among the shortcuts, without
    /// a note on each row, and a key is found by its short form.
    [Fact]
    public void AShortcutIsFoundByItsSectionAndByAKeysShortForm() {
        using var app = new CrestApp();
        IReadOnlyList<CommandMatch> Listed(string text) => app.Query(new ReadShortcutSettings(text, ShortcutFilter.Everything, Keys: null, Keeping: null)).Matches.Matches;
        var offered = Listed("").Select(match => match.Command).ToList();
        foreach (var section in new[] { CommandSection.Library, CommandSection.CopyAndShare, CommandSection.Privacy }) {
            var found = Listed(section.Title.ToLowerInvariant()).Where(match => match.Command.Section == section).ToList();
            Assert.Equal(offered.Where(command => command.Section == section), found.Select(match => match.Command));
            Assert.All(found, match => Assert.Null(match.FoundBy));
        }
        Assert.Equal(Listed("command y"), Listed("cmd y"));
    }

    /// Every search of commands leaves out a name that only holds the letters
    /// typed scattered, once another is named, and finds it where none is.
    [Fact]
    public void LettersScatteredInANameFindItOnlyWhereNothingIsNamed() {
        using var app = new CrestApp();
        var layout = LayoutFixtures.Layout(app.Send(new AdoptDeviceLayout()));
        IEnumerable<BrowserCommand> Offered(string text) =>
            app.Query(new OfferLayoutActions(layout, text)).Sections.SelectMany(section => section.Actions).Select(offer => offer.Command);
        IEnumerable<BrowserCommand> Listed(string text) =>
            app.Query(new ReadShortcutSettings(text, ShortcutFilter.Everything, Keys: null, Keeping: null)).Matches.Matches.Select(match => match.Command);
        foreach (var found in new[] { Offered("histor"), Listed("histor") }) Assert.Equal([BrowserCommand.ShowHistory], found);
        foreach (var found in new[] { Offered("htlbr"), Listed("htlbr") }) Assert.Contains(BrowserCommand.ToggleTranslationToolbar, found);
        // The best found leads, whatever its section's place.
        Assert.Equal(BrowserCommand.ShowDownloads, Offered("down").First());
    }

    /// A preview ranks for the Space's remembered card, which it lists as the Start Page shown in its place does, and cannot
    /// activate or learn a result.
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
        Assert.Contains(rows, row => row.Row.Title == "Remembered");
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

    /// A palette pick remembers an accepted command even if it archives its source tab.
    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void PaletteCommandLearnsInItsOriginSpaceAfterAcceptance(bool archivesTab) {
        var command = archivesTab ? BrowserCommand.ArchiveTab : BrowserCommand.ShowHistory;
        var tab = Guid.NewGuid();
        var (session, spaceId) = PaletteSession([OpenTab(tab, "Notes", "https://notes.example/")]);
        var clock = new TestClock(DateTimeOffset.UtcNow);

        PaletteMemory Learn() {
            using var app = new CrestApp(new AppConfiguration(null, DevicePlatform.Windows), clock, new TestIds());
            app.RegisterEngine(new EngineRegistration(EngineKind.Chromium, EngineCapability.Required, IsDefault: true), _ => { });
            var workspace = TestWorkspaces.Open(app, session);
            var window = Guid.NewGuid();
            app.Send(new OpenWindow(window, workspace, Saved: false, CopyingWindowId: null, ShowingSpaceId: spaceId,
                [new ShownTab(spaceId, tab)], RestoresTabs: true));
            var origin = new PaletteOrigin(window, spaceId, tab, null, PaletteSurface.NewTab);
            string text = command.Title;
            var row = Ranked(app.Query(Matching(origin, text))).Single(result => result.Row.Command == command);
            var intent = Assert.IsType<PaletteCommandMove>(row.Primary.Move).Remember!;

            var changes = app.Send(new PerformCommand(command, ContextFor(window)));
            var space = app.Workspace(workspace).Current.Space(spaceId)!;
            if (archivesTab) {
                Assert.DoesNotContain(space.Tabs, entry => entry.Id == tab);
                Assert.Contains(space.ArchivedTabs, entry => entry.Tab.Id == tab);
            } else {
                Assert.Contains(space.Tabs, entry => entry.Id == tab);
                Assert.Contains(new SetLibraryView(UtilitySurface.History, IsOpen: true), PlatformActionsIn(changes));
            }
            app.Send(intent);
            return app.Device.MemoryOf(spaceId);
        }

        var learned = Learn();
        var choice = Assert.Single(learned.Choices);
        Assert.Equal(PaletteDestination.Named(PaletteDestinationKind.Command, command.Name), choice.Destination);
        var saved = PaletteMemoryDocument.Write(learned);
        Assert.Equal(saved, PaletteMemoryDocument.Write(PaletteMemoryDocument.Read(saved)!));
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
        var quick = origin with { TabId = null, Surface = PaletteSurface.Detached };
        var handoff = Assert.Single(Ranked(device.Query(Matching(quick, "Destination"))), item => item.Row.SubjectId == to);
        Assert.Equal(to, Assert.IsType<PaletteNativeSpaceMove>(handoff.Primary.Move).SpaceId);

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

    [Fact]
    public void NewTabPaletteCanOpenAnAddressWhileAnotherWindowHostsTheSourcePage() {
        var shown = Guid.NewGuid();
        var (session, space) = PaletteSession([OpenTab(shown, "Home", "https://home.example/")]);
        using var device = new TestDevice(session);
        var host = device.Open(space, (space, shown));
        var page = device.ShowPage(host, space, shown, PageSnapshot.Blank);
        var window = device.Open(space, (space, shown));
        var origin = new PaletteOrigin(window, space, shown, page, PaletteSurface.NewTab);
        var question = Matching(origin, "destination.example");

        var result = Ranked(device.Query(question))[0];
        var move = Assert.IsType<PaletteCommitMove>(result.Primary.Move);
        device.Send(move.Commit);

        Assert.Equal(shown, device.Tab(host, space));
        var opened = device.Authority.Current.ViewedSpace(space)!.Tabs.Single(tab => tab.Id == device.Tab(window, space));
        Assert.Equal("https://destination.example", opened.Url);
        Assert.IsType<PaletteSourceChanged>(Assert.Throws<Rejected>(() => device.Send(move.Commit)).Rejection);
    }

    [Fact]
    public void LocationPaletteNavigatesTheSelectedTabAfterItsPageChanges() {
        var shown = Guid.NewGuid();
        var (session, space) = PaletteSession([OpenTab(shown, "Home", "https://home.example/")]);
        using var device = new TestDevice(session);
        var binding = new RecordingEngine();
        device.Register(binding);
        var window = device.Open(space, (space, shown));
        var original = device.ShowPage(window, space, shown, PageSnapshot.Blank);
        var origin = new PaletteOrigin(window, space, shown, null, PaletteSurface.Location);
        var row = Ranked(device.Query(Matching(origin, "destination.example")))[0];
        var move = Assert.IsType<PaletteCommitMove>(row.Primary.Move);

        device.Send(new ReleasePage(original, KeepsState: false));
        var host = device.Open(space, (space, shown));
        var replacement = device.ShowPage(host, space, shown, PageSnapshot.Blank);
        device.Send(move.Commit);

        Assert.Equal(new LoadPage(replacement, "https://destination.example"), binding.Commands[^1]);
        Assert.Equal(shown, device.Tab(window, space));
        Assert.Single(device.Authority.Current.ViewedSpace(space)!.Tabs);
    }

    [Theory]
    [InlineData(true, true, "https://www.example.test/fr/", "https://example.test/fr/")]
    [InlineData(true, false, "http://www.example.test:8080/fr/?lang=fr#intro", "http://example.test:8080/fr/?lang=fr#old")]
    [InlineData(false, true, "https://www.example.test/fr/", "https://example.test/fr/")]
    [InlineData(false, false, "http://www.example.test:8080/fr/?lang=fr#intro", "http://example.test:8080/fr/?lang=fr#old")]
    public void DefaultPalettePickOpensTheExplicitWwwAddress(bool editsLocation, bool allowsCompletion, string typed, string visited) {
        var shown = Guid.NewGuid();
        var (session, space) = PaletteSession([OpenTab(shown, "Visited page", visited)], (visited, "Visited page", 3, 2, 1));
        using var device = new TestDevice(session);
        var binding = new RecordingEngine();
        device.Register(binding);
        var window = device.Open(space, (space, shown));
        var page = device.ShowPage(window, space, shown, PageSnapshot.Blank);
        var origin = new PaletteOrigin(window, space, shown, null, editsLocation ? PaletteSurface.Location : PaletteSurface.NewTab);

        var frame = device.Query(Matching(origin, typed) with { AllowsCompletion = allowsCompletion });
        var rows = Ranked(frame);
        Assert.Equal(PaletteRowKind.OpenAddress, rows[0].Row.Kind);
        Assert.Equal(typed, rows[0].Row.Address);
        Assert.Equal(PaletteRowKind.Search, rows[1].Row.Kind);
        var pick = Assert.IsType<PaletteCommitMove>(rows[0].Primary.Move).Commit;
        device.Send(pick);

        if (editsLocation) {
            Assert.Equal(new LoadPage(page, typed), binding.Commands[^1]);
        } else {
            var opened = device.Authority.Current.ViewedSpace(space)!.Tabs.Single(tab => tab.Id == device.Tab(window, space));
            Assert.NotEqual(shown, opened.Id);
            Assert.Equal(typed, opened.Url);
        }
    }

    /// A Start Page's field loads the address in the blank page a window keeps behind that Start Page, as iOS does,
    /// and the tab takes the address once the page starts loading it, so the window stops showing the Start Page
    /// before the load lands without laying out the page before the load may start.
    [Fact]
    public void StartPagePaletteLoadsInThePageKeptBehindItsStartPage() {
        var shown = Guid.NewGuid();
        var (session, space) = PaletteSession([OpenTab(shown, "Home", "https://home.example/")]);
        using var device = new TestDevice(session);
        var binding = new RecordingEngine();
        device.Register(binding);
        var window = device.Open(space, (space, shown));
        var start = Guid.NewGuid();
        device.Send(new ShowStartPage(device.Workspace, window, space, start, OutsideSplits: true));
        var blank = device.ShowPage(window, space, start, PageSnapshot.Blank);
        var origin = new PaletteOrigin(window, space, start, null, PaletteSurface.Embedded);
        var row = Ranked(device.Query(Matching(origin, "destination.example")))[0];
        var move = Assert.IsType<PaletteCommitMove>(row.Primary.Move);

        device.Send(move.Commit);

        Assert.Equal(new LoadPage(blank, "https://destination.example"), binding.Commands[^1]);
        Assert.Equal(start, device.Tab(window, space));
        Assert.True(device.Authority.Current.ViewedSpace(space)!.Tabs.Single(candidate => candidate.Id == start).IsStartPage);
        Assert.Contains(BrowserCommand.DuplicateTab, device.Shown(window).UnavailableCommands);

        device.Report(new NavigationStarted(blank, "https://destination.example/", SameDocument: false));

        var tab = device.Authority.Current.ViewedSpace(space)!.Tabs.Single(candidate => candidate.Id == start);
        Assert.False(tab.IsStartPage);
        Assert.Equal("https://destination.example/", tab.Url);
        Assert.Single(binding.Commands, command => command is LoadPage);
        // New tabs go on top, wherever the Start Page stood.
        Assert.Equal(start, device.Authority.Current.ViewedSpace(space)!.Tabs[0].Id);
        // The commands follow the page as soon as the tab has it.
        Assert.DoesNotContain(BrowserCommand.DuplicateTab, device.Shown(window).UnavailableCommands);
    }

    /// The Start Page gives its tab only the address its pick loads, at the page's first start. A document the page
    /// starts on its own leaves the Start Page up and ends the wait, a failed pick ends it, a pick that falls back to
    /// http waits for the http start, and a second pick's address replaces the first's.
    [Fact]
    public void StartPageTakesOnlyTheAddressItsPickStartsLoading() {
        var shown = Guid.NewGuid();
        var (session, space) = PaletteSession([OpenTab(shown, "Home", "https://home.example/")]);
        using var device = new TestDevice(session);
        var binding = new RecordingEngine();
        device.Register(binding);
        var window = device.Open(space, (space, shown));
        var start = Guid.NewGuid();
        device.Send(new ShowStartPage(device.Workspace, window, space, start, OutsideSplits: true));
        var blank = device.ShowPage(window, space, start, PageSnapshot.Blank);
        var origin = new PaletteOrigin(window, space, start, null, PaletteSurface.Embedded);
        TabState Tab() => device.Authority.Current.ViewedSpace(space)!.Tabs.Single(candidate => candidate.Id == start);
        void Pick(string text) =>
            device.Send(Assert.IsType<PaletteCommitMove>(Ranked(device.Query(Matching(origin, text)))[0].Primary.Move).Commit);

        Pick("first.example");
        device.Report(new NavigationStarted(blank, "https://elsewhere.example/", SameDocument: false));
        device.Report(new NavigationStarted(blank, "https://first.example/", SameDocument: false));
        Assert.True(Tab().IsStartPage);

        Pick("failing.example");
        device.Report(new NavigationFailed(blank, new PageFailure(NavigationError.CannotFindServer, "https://failing.example/",
            ReplacedDocument: false, "net", -105)));
        device.Report(new NavigationStarted(blank, "https://failing.example/", SameDocument: false));
        Assert.True(Tab().IsStartPage);

        Pick("plain.example");
        device.Report(new NavigationFailed(blank, new PageFailure(NavigationError.SecureConnectionFailed, "https://plain.example/",
            ReplacedDocument: false, "net", -113)));
        Assert.Equal(new LoadPage(blank, "http://plain.example"), binding.Commands[^1]);
        Assert.True(Tab().IsStartPage);
        device.Report(new NavigationStarted(blank, "http://plain.example/", SameDocument: false));
        Assert.Equal("http://plain.example/", Tab().Url);
    }

    /// A second pick on a Start Page before the first's load starts replaces the first's address.
    [Fact]
    public void StartPageTakesTheAddressOfItsLatestPick() {
        var shown = Guid.NewGuid();
        var (session, space) = PaletteSession([OpenTab(shown, "Home", "https://home.example/")]);
        using var device = new TestDevice(session);
        var binding = new RecordingEngine();
        device.Register(binding);
        var window = device.Open(space, (space, shown));
        var start = Guid.NewGuid();
        device.Send(new ShowStartPage(device.Workspace, window, space, start, OutsideSplits: true));
        var blank = device.ShowPage(window, space, start, PageSnapshot.Blank);
        var origin = new PaletteOrigin(window, space, start, null, PaletteSurface.Embedded);
        void Pick(string text) =>
            device.Send(Assert.IsType<PaletteCommitMove>(Ranked(device.Query(Matching(origin, text)))[0].Primary.Move).Commit);

        Pick("second.example");
        Pick("third.example");
        device.Report(new NavigationStarted(blank, "https://third.example/", SameDocument: false));

        Assert.Equal("https://third.example/", device.Authority.Current.ViewedSpace(space)!.Tabs.Single(candidate => candidate.Id == start).Url);
    }

    /// A new tab in a second window opens a Start Page of its own rather than the one another window shows, so what is
    /// typed in its field opens there instead of being refused, and the other window keeps its Start Page and page.
    [Fact]
    public void NewTabInAnotherWindowOpensItsOwnStartPage() {
        var shown = Guid.NewGuid();
        var (session, space) = PaletteSession([OpenTab(shown, "Home", "https://home.example/")]);
        using var device = new TestDevice(session);
        var binding = new RecordingEngine();
        device.Register(binding);
        var first = device.Open(space, (space, shown));
        var start = Guid.NewGuid();
        device.Send(new ShowStartPage(device.Workspace, first, space, start, OutsideSplits: false, PlacesAsNewTab: true));
        var behind = device.ShowPage(first, space, start, PageSnapshot.Blank);
        var second = device.Open(space, (space, shown));
        var own = Guid.NewGuid();

        device.Send(new ShowStartPage(device.Workspace, second, space, own, OutsideSplits: false, PlacesAsNewTab: true));
        var origin = new PaletteOrigin(second, space, device.Tab(second, space), null, PaletteSurface.Embedded);
        var row = Ranked(device.Query(Matching(origin, "destination.example")))[0];
        device.Send(Assert.IsType<PaletteCommitMove>(row.Primary.Move).Commit);

        Assert.Equal(start, device.Tab(first, space));
        Assert.Equal(own, device.Tab(second, space));
        var tabs = device.Authority.Current.ViewedSpace(space)!.Tabs;
        Assert.True(tabs.Single(tab => tab.Id == start).IsStartPage);
        Assert.Equal("https://destination.example", tabs.Single(tab => tab.Id == own).Url);
        Assert.DoesNotContain(binding.Commands, command => command is LoadPage load && load.PageId == behind);
    }

    /// An address picked after its window moved to another tab still opens, in a new tab of that window and Space, and
    /// the tabs it ranked beside keep their pages. The same pick sent again is refused, so a repeated Return opens one
    /// tab. An address for a tab that closed is refused, while one a new tab's palette picked over that tab opens, and
    /// a pick in a Space that locked after it ranked stays refused.
    [Fact]
    public void AnAddressPickedAfterItsWindowChangedTabsOpensInANewTab() {
        var shown = Guid.NewGuid();
        var other = Guid.NewGuid();
        var (session, space) = PaletteSession([
            OpenTab(shown, "Home", "https://home.example/"), OpenTab(other, "Other", "https://other.example/")]);
        using var device = new TestDevice(session);
        var window = device.Open(space, (space, shown));
        var origin = new PaletteOrigin(window, space, shown, null, PaletteSurface.Location);
        PaletteCommitMove Pick(string text, PaletteOrigin from) =>
            Assert.IsType<PaletteCommitMove>(Ranked(device.Query(Matching(from, text)))[0].Primary.Move);
        var move = Pick("destination.example", origin);
        var closed = Pick("closed.example", origin);
        var fresh = Pick("fresh.example", origin with { Surface = PaletteSurface.NewTab });
        var later = Pick("later.example", origin);

        device.Send(new ShowTab(window, space, other));
        device.Send(move.Commit);

        var tabs = device.Authority.Current.ViewedSpace(space)!.Tabs;
        Assert.Equal("https://destination.example", tabs.Single(tab => tab.Id == device.Tab(window, space)).Url);
        Assert.Equal("https://home.example/", tabs.Single(tab => tab.Id == shown).Url);
        Assert.Equal("https://other.example/", tabs.Single(tab => tab.Id == other).Url);
        Assert.IsType<PaletteSourceChanged>(Assert.Throws<Rejected>(() => device.Send(move.Commit)).Rejection);
        Assert.Equal(3, device.Authority.Current.ViewedSpace(space)!.Tabs.Count);

        device.Send(new CloseTab(device.Workspace, window, space, shown));
        Assert.IsType<UnknownTab>(Assert.Throws<Rejected>(() => device.Send(closed.Commit)).Rejection);
        device.Send(fresh.Commit);
        Assert.Equal("https://fresh.example", device.Authority.Current.ViewedSpace(space)!.Tabs
            .Single(tab => tab.Id == device.Tab(window, space)).Url);

        device.Send(new SetSpaceAccess(device.Workspace, space, SpaceAccessPolicy.DeviceOwnerAuthentication));
        device.Send(new LockSpace(space));
        Assert.IsType<SpaceLocked>(Assert.Throws<Rejected>(() => device.Send(later.Commit)).Rejection);
    }

    /// A Start Page two windows already share, as an older session could leave them, opens what the window without its
    /// page types in a new tab of that window, and the other window keeps its Start Page and page.
    [Fact]
    public void AStartPageSharedWithAnotherWindowOpensItsFieldInANewTab() {
        var shown = Guid.NewGuid();
        var (session, space) = PaletteSession([OpenTab(shown, "Home", "https://home.example/")]);
        using var device = new TestDevice(session);
        var binding = new RecordingEngine();
        device.Register(binding);
        var first = device.Open(space, (space, shown));
        var start = Guid.NewGuid();
        device.Send(new ShowStartPage(device.Workspace, first, space, start, OutsideSplits: false, PlacesAsNewTab: true));
        var behind = device.ShowPage(first, space, start, PageSnapshot.Blank);
        var second = device.Open(space, (space, start));
        var origin = new PaletteOrigin(second, space, start, null, PaletteSurface.Embedded);
        var move = Assert.IsType<PaletteCommitMove>(Ranked(device.Query(Matching(origin, "destination.example")))[0].Primary.Move);

        device.Send(move.Commit);

        Assert.Equal(start, device.Tab(first, space));
        var tabs = device.Authority.Current.ViewedSpace(space)!.Tabs;
        Assert.True(tabs.Single(tab => tab.Id == start).IsStartPage);
        Assert.Equal("https://destination.example", tabs.Single(tab => tab.Id == device.Tab(second, space)).Url);
        Assert.DoesNotContain(binding.Commands, command => command is LoadPage load && load.PageId == behind);
        Assert.IsType<PaletteSourceChanged>(Assert.Throws<Rejected>(() => device.Send(move.Commit)).Rejection);
    }

    /// A history address longer than typing allows still opens from a Start Page with a page behind it: the tab takes
    /// the chosen address as it is, as its page loads it.
    [Fact]
    public void StartPagePaletteOpensHistoryAddressLongerThanTypingAllows() {
        var shown = Guid.NewGuid();
        var address = "https://long.example/report?q=" + new string('a', AddressResolution.MaximumTypedLength);
        var (session, space) = PaletteSession([OpenTab(shown, "Home", "https://home.example/")], (address, "Quarterly Report", 1, 2, 1));
        using var device = new TestDevice(session);
        var binding = new RecordingEngine();
        device.Register(binding);
        var window = device.Open(space, (space, shown));
        var start = Guid.NewGuid();
        device.Send(new ShowStartPage(device.Workspace, window, space, start, OutsideSplits: true));
        var blank = device.ShowPage(window, space, start, PageSnapshot.Blank);
        var origin = new PaletteOrigin(window, space, start, null, PaletteSurface.Embedded);
        var row = Assert.Single(Ranked(device.Query(Matching(origin, "quarterly report"))), row => row.Row.Kind == PaletteRowKind.History);

        device.Send(Assert.IsType<PaletteCommitMove>(row.Primary.Move).Commit);

        Assert.Equal(new LoadPage(blank, address), binding.Commands[^1]);
        device.Report(new NavigationStarted(blank, address, SameDocument: false));
        var tab = device.Authority.Current.ViewedSpace(space)!.Tabs.Single(candidate => candidate.Id == start);
        Assert.False(tab.IsStartPage);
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

    /// The primary search action keeps its key across edits and runs the current text.
    [Fact]
    public void SearchActionKeepsItsIdentityWhileItsQueryChanges() {
        var (session, space) = PaletteSession([]);
        using var device = new TestDevice(session);
        var window = device.Open(space);
        var origin = new PaletteOrigin(window, space, device.Tab(window, space), null, PaletteSurface.NewTab);

        var first = Assert.Single(Ranked(device.Query(Matching(origin, "qxz"))), row => row.Row.Kind == PaletteRowKind.Search);
        var next = Assert.Single(Ranked(device.Query(Matching(origin, "qxzv"))), row => row.Row.Kind == PaletteRowKind.Search);

        Assert.Equal(first.Id, next.Id);
        var commit = Assert.IsType<PaletteCommitMove>(next.Primary.Move).Commit;
        var target = Assert.IsType<PaletteAddressTarget>(commit.Target);
        var provider = Assert.IsType<SearchProvider>(next.Row.Provider);
        Assert.Equal(provider.Search("qxzv"), target.Address);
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

    /// URL-bearing palette rows carry the full address to fill into the field for editing;
    /// pinned and saved tabs use their current page before their saved home, and non-page rows carry none.
    [Fact]
    public void PaletteRankedRowsCarryEditableAddressesOnlyForPageRows() {
        var shown = Guid.NewGuid();
        var pinned = OpenTab(Guid.NewGuid(), "Docs Issue", "https://docs.example/issues/703?view=raw");
        pinned["placement"] = "pinned";
        pinned["savedURL"] = "https://docs.example/";

        var savedUnloaded = OpenTab(Guid.NewGuid(), "Guide", "https://guide.example/start");
        savedUnloaded["placement"] = "saved";
        savedUnloaded["savedURL"] = "https://guide.example/start";
        savedUnloaded.AsObject().Remove("url");

        var nativeTabId = Guid.NewGuid();
        var nativeTab = OpenTab(nativeTabId, "Settings", "https://unused.example/");
        nativeTab.AsObject().Remove("url");
        nativeTab["nativeContent"] = new JsonObject { ["kind"] = "settings" };

        var toArchive = Guid.NewGuid();
        var (session, spaceId) = PaletteSession([
            OpenTab(shown, "Home", "https://home.example/"),
            pinned,
            savedUnloaded,
            nativeTab
        ], ("https://history.example/path?q=1#top", "History Match", 3, 2, 1));
        session["spaces"]![0]!["archivedTabs"] = new JsonArray(new JsonObject {
            ["archivedAt"] = (DateTimeOffset.UtcNow - StoredSessionCodec.ReferenceEpoch).TotalSeconds - 60,
            ["reason"] = "closed",
            ["tab"] = OpenTab(toArchive, "Archived Match", "https://archived.example/old")
        });

        using var device = new TestDevice(session);
        var sources = AppPreferences.Default.Palette.Sources
            .Select(source => source.Source == PaletteSource.ArchivedTabs ? source with { IsEnabled = true } : source)
            .ToArray();
        device.Send(new SetAppPreferences(device.Workspace, AppPreferences.Default with {
            Palette = AppPreferences.Default.Palette with { Sources = sources }
        }));
        var window = device.Open(spaceId, (spaceId, shown));
        var origin = new PaletteOrigin(window, spaceId, shown, null, PaletteSurface.NewTab);

        var historyRow = Assert.Single(Ranked(device.Query(Matching(origin, "history.example"))),
            row => row.Row.Kind == PaletteRowKind.History);
        Assert.Equal("https://history.example/path?q=1#top", historyRow.EditableAddress);

        var pinnedRow = Assert.Single(Ranked(device.Query(Matching(origin, "Docs Issue"))),
            row => row.Row.Kind == PaletteRowKind.PinnedTab);
        Assert.Equal("https://docs.example/issues/703?view=raw", pinnedRow.EditableAddress);

        var savedRow = Assert.Single(Ranked(device.Query(Matching(origin, "Guide"))),
            row => row.Row.Kind == PaletteRowKind.SavedTab);
        Assert.Equal("https://guide.example/start", savedRow.EditableAddress);

        var archivedRow = Assert.Single(Ranked(device.Query(Matching(origin, "Archived Match"))),
            row => row.Row.Kind == PaletteRowKind.ArchivedTab);
        Assert.Equal("https://archived.example/old", archivedRow.EditableAddress);

        var quick = origin with { TabId = null, Surface = PaletteSurface.Detached };
        var tab = Assert.Single(Ranked(device.Query(Matching(quick, "Guide"))), row => row.Row.Kind == PaletteRowKind.SavedTab);
        var archive = Assert.Single(Ranked(device.Query(Matching(quick, "Archived Match"))),
            row => row.Row.Kind == PaletteRowKind.ArchivedTab);
        Assert.Equal(savedRow.Row.TabId, Assert.IsType<PaletteNativeTabMove>(tab.Primary.Move).TabId);
        Assert.Equal(toArchive, Assert.IsType<PaletteNativeArchiveMove>(archive.Primary.Move).TabId);

        var searchRows = Ranked(device.Query(Matching(origin, "plain query")));
        Assert.Contains(searchRows, row => row.Row.Kind == PaletteRowKind.Search && row.EditableAddress is null);

        var resting = Ranked(device.Query(Matching(origin, "")));
        var nativeRow = resting.FirstOrDefault(row => row.Row.TabId == nativeTabId);
        if (nativeRow is not null) Assert.Null(nativeRow.EditableAddress);
    }

    #endregion
}
