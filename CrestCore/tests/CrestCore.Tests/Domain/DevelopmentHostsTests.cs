using System.Text.Json.Nodes;

using CrestCore.Application;
using CrestCore.Contracts;
using CrestCore.Domain;

using Xunit;

namespace CrestCore.Tests;

/// The sites a person names as development work: what a name covers, and
/// that the list survives the stored session.
public sealed class DevelopmentHostsTests {
    [Fact]
    public void ANamedSiteCoversItsSubdomainsAndSurvivesStorage() {
        var preferences = AppPreferences.Default.WithDevelopmentSite("https://Dev.Example.com:3000/app", isListed: true);
        Assert.NotNull(preferences);
        Assert.Equal(["dev.example.com"], preferences.DevelopmentHosts);

        var restored = StoredSessionCodec.DecodeAppPreferences(StoredSessionCodec.Encode(preferences));
        Assert.Equal(preferences, restored);
        var hosts = restored.DevelopmentHosts;
        Assert.True(new LocalDevelopmentAddress("https", "dev.example.com", hosts).IsLocal);
        Assert.True(new LocalDevelopmentAddress("http", "Feature.dev.example.com", hosts).IsLocal);
        Assert.False(new LocalDevelopmentAddress("https", "notdev.example.com", hosts).IsLocal);
        Assert.False(new LocalDevelopmentAddress("https", "example.com", hosts).IsLocal);
        Assert.False(new LocalDevelopmentAddress("https", "dev.example.com").IsLocal);

        Assert.Null(AppPreferences.Default.WithDevelopmentSite("not a site", isListed: true));
        Assert.Null(restored.WithDevelopmentSite("dev.example.com", isListed: false)?.DevelopmentHosts);
        Assert.Null(StoredSessionCodec.DecodeAppPreferences(new JsonObject()).DevelopmentHosts);
    }

    /// Text IDNA refuses parses as an address but has no host, and a stored
    /// list read before the rules existed comes back to them.
    [Fact]
    public void TheListRefusesWhatNamesNoHostAndKeepsNoSiteUnderAnother() {
        Assert.Null(AppPreferences.Default.WithDevelopmentSite("a\u200D.com", isListed: true));
        var stored = new JsonObject {
            ["developmentHosts"] = new JsonArray("a\u200D.com", "z.dev.example.com", "https://dev.example.com:8000/path?q=1", "DEV.example.com.")
        };
        Assert.Equal(["dev.example.com"], StoredSessionCodec.DecodeAppPreferences(stored).DevelopmentHosts);

        var hosts = DevelopmentHosts.Restore(["z.dev.example.com", "8.8.8.8"]).Setting("dev.example.com", isListed: true);
        Assert.NotNull(hosts);
        Assert.Equal(["8.8.8.8", "dev.example.com"], hosts.Hosts);
        Assert.Same(hosts, hosts.Setting("z.dev.example.com", isListed: true));
        Assert.Null(hosts.Covering("cdn.8.8.8.8"));
    }
}
