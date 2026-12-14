using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

public sealed partial class BrowserContractsTests {
    #region Actions - External URL schemes

    /// A registered custom URL scheme leads the palette with a direct external
    /// handoff move, no alternate tab openings, no search suggestions, and a
    /// web search fallback row right below it.
    [Theory]
    [InlineData("cleanshot://capture-fullscreen", "CleanShot X", "Open in CleanShot X")]
    [InlineData("slack://", "Slack", "Open in Slack")]
    [InlineData("mailto:user@example.com", "Mail", "Open in Mail")]
    public void PaletteOffersRegisteredExternalSchemeWithSearchFallback(string input, string appName, string expectedTitle) {
        var (session, space) = PaletteSession([]);
        session["spaces"]![0]!["browsingPreferences"]!["searchSuggestionsEnabled"] = true;
        using var device = new TestDevice(session, platform: DevicePlatform.Desktop);
        var window = device.Open(space);
        var origin = new PaletteOrigin(window, space, device.Tab(window, space), null, PaletteSurface.Location);

        var frame = device.Query(new PaletteMatches(origin, input, new PaletteUnfiltered(), AllowsCompletion: true,
            Pasteboard: null, Remote: null, ExternalApplicationName: appName));
        var rows = Ranked(frame);

        Assert.True(rows.Count >= 2);
        Assert.Equal(PaletteRowKind.OpenExternalApplication, rows[0].Row.Kind);
        Assert.Equal(expectedTitle, rows[0].Row.Title);
        Assert.Equal(input, rows[0].Row.Subtitle);
        var move = Assert.IsType<PaletteOpenExternalMove>(rows[0].Primary.Move);
        Assert.Equal(origin, move.Origin);
        Assert.Equal(input, move.Address);
        Assert.Empty(rows[0].Alternates);
        Assert.Equal(PaletteRowKind.Search, rows[1].Row.Kind);
        Assert.Null(frame.SuggestionAddress);
        Assert.Null(frame.Continuation);
    }

    /// On platforms that verify handlers, search operators and unregistered
    /// schemes stay web searches, and Paste and Go ignores external schemes.
    [Theory]
    [InlineData("site:example.com")]
    [InlineData("filetype:pdf")]
    [InlineData("httpp://example.com")]
    public void PaletteFallsBackToSearchForUnregisteredSchemes(string input) {
        var (session, space) = PaletteSession([]);
        using var device = new TestDevice(session, platform: DevicePlatform.Desktop);
        var window = device.Open(space);
        var origin = new PaletteOrigin(window, space, device.Tab(window, space), null, PaletteSurface.Location);

        var frame = device.Query(new PaletteMatches(origin, input, new PaletteUnfiltered(), AllowsCompletion: true,
            Pasteboard: null, Remote: null, ExternalApplicationName: null));
        var rows = Ranked(frame);

        Assert.NotEmpty(rows);
        Assert.Equal(PaletteRowKind.Search, rows[0].Row.Kind);

        var resting = device.Query(new PaletteMatches(origin, "", new PaletteUnfiltered(), AllowsCompletion: true,
            Pasteboard: "mailto:user@example.com", Remote: null));
        Assert.DoesNotContain(Ranked(resting), row => row.Row.Kind == PaletteRowKind.PasteAndGo);
    }

    /// Schemeless addresses that embed another URL in their path or query still
    /// resolve as web addresses rather than falling back to search.
    [Theory]
    [InlineData("example.com/?next=https://other.com", "https://example.com/?next=https://other.com")]
    [InlineData("localhost:3000/?redirect=https://other.com", "http://localhost:3000/?redirect=https://other.com")]
    public void SchemelessAddressAllowsEmbeddedSchemeInPathOrQuery(string input, string expectedUrl) {
        var (session, space) = PaletteSession([]);
        using var device = new TestDevice(session, platform: DevicePlatform.Desktop);
        var window = device.Open(space);
        var origin = new PaletteOrigin(window, space, device.Tab(window, space), null, PaletteSurface.Location);

        var frame = device.Query(new PaletteMatches(origin, input, new PaletteUnfiltered(), AllowsCompletion: true,
            Pasteboard: null, Remote: null, ExternalApplicationName: null));
        var rows = Ranked(frame);

        Assert.NotEmpty(rows);
        Assert.Equal(PaletteRowKind.OpenAddress, rows[0].Row.Kind);
        Assert.Equal(expectedUrl, rows[0].Row.Address);
    }

    /// Blocked, browser-owned, and internal schemes never produce an external
    /// handoff row even when the host passes an application name.
    [Theory]
    [InlineData("javascript:alert(1)")]
    [InlineData("data:text/html,<h1>test</h1>")]
    [InlineData("blob:https://example.com/0f1e")]
    [InlineData("about:settings")]
    [InlineData("chrome://settings")]
    [InlineData("crest://settings")]
    [InlineData("chrome-extension://abcdefghijklmnopabcdefghijklmnop/popup.html")]
    [InlineData("file:///tmp/example.txt")]
    [InlineData("https://example.com")]
    public void PaletteNeverHandsOffBlockedOrBrowserOwnedSchemes(string input) {
        var (session, space) = PaletteSession([]);
        using var device = new TestDevice(session, platform: DevicePlatform.Desktop);
        var window = device.Open(space);
        var origin = new PaletteOrigin(window, space, device.Tab(window, space), null, PaletteSurface.Location);

        var frame = device.Query(new PaletteMatches(origin, input, new PaletteUnfiltered(), AllowsCompletion: true,
            Pasteboard: null, Remote: null, ExternalApplicationName: "Example App"));

        Assert.DoesNotContain(Ranked(frame), row => row.Row.Kind == PaletteRowKind.OpenExternalApplication);
    }

    /// Mobile qualifies hierarchical custom schemes and standard
    /// non-hierarchical schemes syntactically without a host lookup, while
    /// keeping search operators, host:port, and bare schemes out.
    [Fact]
    public void MobilePaletteQualifiesExternalSchemesSyntactically() {
        var (session, space) = PaletteSession([]);
        using var device = new TestDevice(session, platform: DevicePlatform.Mobile);
        var window = device.Open(space);
        var origin = new PaletteOrigin(window, space, device.Tab(window, space), null, PaletteSurface.Location);

        foreach (var (input, expectedTitle) in new[] {
            ("cleanshot://capture-fullscreen", "Open cleanshot"),
            ("slack://", "Open slack"),
            ("mailto:user@example.com", "Open mailto"),
            ("tel:+15551234567", "Open tel")
        }) {
            var frame = device.Query(new PaletteMatches(origin, input, new PaletteUnfiltered(), AllowsCompletion: true,
                Pasteboard: null, Remote: null));
            var rows = Ranked(frame);
            Assert.Equal(PaletteRowKind.OpenExternalApplication, rows[0].Row.Kind);
            Assert.Equal(expectedTitle, rows[0].Row.Title);
            Assert.IsType<PaletteOpenExternalMove>(rows[0].Primary.Move);
        }

        foreach (var nonExternal in new[] { "site:example.com", "localhost:3000", "mailto:" }) {
            var frame = device.Query(new PaletteMatches(origin, nonExternal, new PaletteUnfiltered(), AllowsCompletion: true,
                Pasteboard: null, Remote: null));
            Assert.DoesNotContain(Ranked(frame), row => row.Row.Kind == PaletteRowKind.OpenExternalApplication);
        }
    }

    #endregion
}
