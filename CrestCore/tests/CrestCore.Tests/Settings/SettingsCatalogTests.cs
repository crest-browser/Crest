using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

/// The Settings catalog: the destinations and per-Space tabs that need an
/// engine capability, and the shipped accessibility identifier contract.
public sealed class SettingsCatalogTests {
    #region Actions - Native documents

    [Fact]
    public void SettingsUsesOneDocumentPerSpaceAndRejectsAnOldProfile() {
        var f = new OrderSpace();
        using var device = new TestDevice(f.Session);
        var first = device.Open(f.Space, (f.Space, f.C1));
        var other = device.Open(f.Space, (f.Space, f.C2));
        var profile = device.Authority.Current.Spaces[0].ProfileId;
        var request = new ShowNativeTab(first, f.Space, profile, NativeView.Settings);
        var shown = Assert.Single(device.Send(request).OfType<NativeTabShown>());
        var reused = Assert.Single(device.Send(request with { WindowId = other }).OfType<NativeTabShown>());
        Assert.Equal(shown with { WindowId = other }, reused);
        Assert.Empty(device.Send(request with { ProfileId = Guid.NewGuid() }));
        var guide = Assert.Single(device.Send(request with { View = NativeView.GettingStarted }).OfType<NativeTabShown>());
        var tabs = device.Authority.Current.Spaces[0].Tabs;
        Assert.Equal(shown.TabId, Assert.Single(tabs, tab => tab.NativeView == NativeView.Settings).Id);
        Assert.Equal(TabPlacement.Saved, tabs.Single(tab => tab.Id == guide.TabId).Placement);
    }

    #endregion

    #region Actions - Engine Capabilities

    [Fact]
    public void CapabilityGatedDestinationsAndSpaceTabsFollowRegisteredEngines() {
        using var withoutCapabilities = AppWithCapabilities(DevicePlatform.Desktop, EngineCapability.Required);
        var limited = withoutCapabilities.Query(new SettingsCatalog());

        Assert.DoesNotContain(limited.Leading, row => row.Destination == SettingsDestination.AdBlocking);
        Assert.DoesNotContain(SettingsDestination.FeatureFlags, limited.Trailing.Concat(limited.Leading)
            .SelectMany(row => row.SearchIn));
        Assert.DoesNotContain(SettingsDestination.AdBlocking, limited.Offered);
        Assert.DoesNotContain(SettingsDestination.Extensions, limited.Offered);
        Assert.DoesNotContain(SettingsDestination.FeatureFlags, limited.Offered);
        Assert.DoesNotContain(SettingsSpaceTab.Extensions, limited.SpaceTabs);
        var unavailable = limited.Paths.Single(path => path.Requested == SettingsDestination.Extensions);
        Assert.Equal(limited.Home, unavailable.Page);
        Assert.Null(unavailable.SpaceTab);

        using var withCapabilities = AppWithCapabilities(DevicePlatform.Desktop, [
            .. EngineCapability.Required,
            EngineCapability.ContentBlocking,
            EngineCapability.Extensions,
            EngineCapability.FeatureFlags
        ]);
        var full = withCapabilities.Query(new SettingsCatalog());

        Assert.Contains(full.Leading, row => row.Destination == SettingsDestination.AdBlocking);
        var advanced = full.Trailing.Concat(full.Leading).Single(row => row.Destination == SettingsDestination.Advanced);
        Assert.Contains(SettingsDestination.FeatureFlags, advanced.SearchIn);
        Assert.Equal([BrowserCommand.ShowSpaces, BrowserCommand.CustomizeLayout], full.OverWindow.Select(row => row.Command));
        Assert.Contains(SettingsDestination.AdBlocking, full.Offered);
        Assert.Contains(SettingsDestination.Extensions, full.Offered);
        Assert.Contains(SettingsDestination.FeatureFlags, full.Offered);
        Assert.Contains(SettingsSpaceTab.Extensions, full.SpaceTabs);
        Assert.Equal(SettingsSpaceTab.Extensions, full.Paths.Single(path => path.Requested == SettingsDestination.Extensions).SpaceTab);
        Assert.Equal(SettingsDestination.Advanced, full.Paths.Single(path => path.Requested == SettingsDestination.FeatureFlags).Sidebar);
    }

    #endregion

    #region Actions - Accessibility Identifiers

    [Fact]
    public void EveryDestinationFollowsShippedAccessibilityIdentifierContract() {
        Assert.All(SettingsDestination.All, destination => {
            Assert.Equal($"settings-{destination.Name}", destination.AccessibilityIdentifier);
            Assert.Equal($"settings-form-{destination.Name}", destination.FormAccessibilityIdentifier);
        });
    }

    #endregion

    #region Actions - Fixtures

    private static CrestApp AppWithCapabilities(DevicePlatform platform, IReadOnlyList<EngineCapability> capabilities) {
        var app = new CrestApp(new AppConfiguration(null, platform));
        app.RegisterEngine(new EngineRegistration(EngineKind.Chromium, capabilities, IsDefault: true), _ => { });
        return app;
    }

    #endregion
}
