using CrestCore.Application;
using CrestCore.Contracts;
using CrestCore.Domain;

using Xunit;

namespace CrestCore.Tests;

/// Address and retention rules the core applies wherever an address is typed
/// or records expire.
public sealed class BrowsingPolicyTests {
    #region Actions - Navigation

    private static SearchProvider Kagi() =>
        CustomSearchProvider.Carried(Guid.Parse("00000000-0000-0000-0000-000000000264"), "Kagi", "https://kagi.com/search?q=%s", null).Admitted()
            .Provider;

    [Theory]
    [InlineData("apple.com", "https://apple.com", null)]
    [InlineData("GLM-5.2", "https://kagi.com/search?q=GLM-5.2", "GLM-5.2")]
    [InlineData("v1.2.3.", "https://kagi.com/search?q=v1.2.3.", "v1.2.3.")]
    [InlineData("example.0xFF", "https://kagi.com/search?q=example.0xFF", "example.0xFF")]
    [InlineData("GLM-5.2/notes", "https://kagi.com/search?q=GLM-5.2%2Fnotes", "GLM-5.2/notes")]
    [InlineData("server.1:8080", "https://kagi.com/search?q=server.1%3A8080", "server.1:8080")]
    [InlineData("1.2.3.4.5", "https://kagi.com/search?q=1.2.3.4.5", "1.2.3.4.5")]
    [InlineData("c#.net", "https://kagi.com/search?q=c%23.net", "c#.net")]
    [InlineData("user@server.2", "https://user@server.2", null)]
    [InlineData("example.com?v=1.2", "https://example.com?v=1.2", null)]
    [InlineData("wiki/page.html", "https://wiki/page.html", null)]
    [InlineData("intranet/reports/2026.pdf", "https://intranet/reports/2026.pdf", null)]
    [InlineData("2027", "https://kagi.com/search?q=2027", "2027")]
    [InlineData("127.1", "https://127.1", null)]
    [InlineData("example.com/v1.2", "https://example.com/v1.2", null)]
    [InlineData("user:password@server.2", "https://user:password@server.2", null)]
    [InlineData("localhost:3000", "http://localhost:3000", null)]
    [InlineData("192.168.0.1", "http://192.168.0.1", null)]
    [InlineData("[fe80::1]:8080/setup", "http://[fe80::1]:8080/setup", null)]
    [InlineData("[0:0:0:0:0:0:0:1]:8080", "http://[0:0:0:0:0:0:0:1]:8080", null)]
    [InlineData("printer.local:631", "http://printer.local:631", null)]
    [InlineData("http://192.168.0.1", "http://192.168.0.1", null)]
    [InlineData("https://webkit.org/blog/", "https://webkit.org/blog/", null)]
    [InlineData("  Café + Swift/URL & WebKit  ", "https://kagi.com/search?q=Caf%C3%A9%20%2B%20Swift%2FURL%20%26%20WebKit", "Café + Swift/URL & WebKit")]
    [InlineData("   ", null, null)]
    public void ExistingAddressCallSitesKeepTheirIntentAndURLSpelling(string input, string? url, string? query) {
        var resolved = AddressResolution.Resolve(input, Kagi());
        Assert.Equal(resolved, AddressResolution.Resolve(input, Kagi()));
        Assert.Equal(url, resolved?.Url);
        Assert.Equal(query, resolved?.SearchQuery);
    }

    /// A site typed without a scheme tries https and falls back to http; a
    /// host only this network answers loads over http; a typed scheme is kept.
    [Theory]
    [InlineData("httpforever.com", "https://httpforever.com", "http://httpforever.com")]
    [InlineData("example.org:8443/setup", "https://example.org:8443/setup", "http://example.org:8443/setup")]
    [InlineData("nas.lan:5000", "http://nas.lan:5000", null)]
    [InlineData("nas:5000/admin", "http://nas:5000/admin", null)]
    [InlineData("router.local", "http://router.local", null)]
    [InlineData("10.0.0.2:8080", "http://10.0.0.2:8080", null)]
    [InlineData("169.254.1.1", "http://169.254.1.1", null)]
    [InlineData("https://example.org", "https://example.org", null)]
    [InlineData("http://example.org", "http://example.org", null)]
    public void ASiteTypedWithoutASchemeTriesHttpsFirstAndALocalHostLoadsOverHttp(string input, string url, string? fallback) {
        var resolved = AddressResolution.Resolve(input, Kagi());
        Assert.Equal((url, fallback), (resolved?.Url, resolved?.HttpFallback));
        Assert.Equal("nas", AddressResolution.Resolve("nas", Kagi())?.SearchQuery);
    }

    [Fact]
    public void AnAddressCrestHoldsLoadsAsItIsWhereTypedTheSameWordsWouldSearch() {
        string page = "data:text/html;charset=utf-8," + string.Concat(Enumerable.Repeat("%3Cp%3EShowcase%3C%2Fp%3E", 400));
        Assert.Equal(page, AddressResolution.Held(page, default));
        Assert.IsType<UnsupportedAddress>(Assert.Throws<Rejected>(() => AddressResolution.Resolve(page, Kagi())).Rejection);
        Assert.Equal("blob:https://example.com/0f1e", AddressResolution.Held("blob:https://example.com/0f1e", default));
        Assert.Null(AddressResolution.Held("javascript:alert(1)", default));
        Assert.Null(AddressResolution.Held("mailto:crest@example.com", default));
        Assert.Null(AddressResolution.Held("view-source:https://example.com/", default));
        const string extension = "view-source:chrome-extension://abcdefghijklmnopabcdefghijklmnop/a";
        const string file = "view-source:file:///tmp/My%20Page.html";
        Assert.Equal(extension, AddressResolution.Held(extension, NavigationCapabilities.All));
        Assert.Equal(file, AddressResolution.Held(file, NavigationCapabilities.All));
        Assert.Null(AddressResolution.Held("chrome://extensions/", default));
        Assert.Equal("chrome://extensions/", AddressResolution.Held("chrome://extensions/", NavigationCapabilities.All));
    }

    [Theory]
    [InlineData("view-source:")]
    [InlineData("view-source:javascript:alert(1)")]
    [InlineData("view-source:data:text/html,test")]
    [InlineData("view-source:view-source:https://example.com/")]
    [InlineData("view-source:https://name:password@example.com/")]
    [InlineData("view-source:file://server/share/test.html")]
    [InlineData("view-source:/tmp/document.html")]
    [InlineData("view-source:chrome-extension://invalid/page.html")]
    public void UnsupportedSourceTargetsNeverBecomeSearchesOrLoads(string input) {
        Assert.Null(AddressResolution.Held(input, NavigationCapabilities.All));
        var rejected = Assert.Throws<Rejected>(() => AddressResolution.Typed(input, Kagi(), NavigationCapabilities.All));
        Assert.IsType<UnsupportedAddress>(rejected.Rejection);
    }

    #endregion

    #region Actions - Retention

    [Fact]
    public void RetentionExcludesAnExactCutoffAndFutureRecords() {
        // `SweepExpiredRecords` applies this rule.
        Assert.Equal([0], DataRetention.Expired([9, 10, 11, 21], 20, 10));
    }

    #endregion
}
