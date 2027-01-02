using CrestCore.Application;

namespace CrestCore.Contracts;

/// The per-page developer toolbar, as BrowserPage's developer presentation shows it.
/// `DevelopmentHosts` are the sites the person named in their app preferences,
/// as the asker knows them. The persistent session's own come first, since a
/// private window is told of no workspace but its own.
public sealed record DeveloperToolbarVisibility(bool AutomaticallyShows, bool? Override, bool HasViewport,
    string? Scheme, string? Host, IReadOnlyList<string>? DevelopmentHosts = null) : Query<DeveloperToolbarReading> {
    #region Actions - Answering

    internal override DeveloperToolbarReading Answer(CrestApp app) =>
        (this with { DevelopmentHosts = app.Device.PersistentPreferences()?.DevelopmentHosts ?? DevelopmentHosts }).Read(app.Device.Platform);

    internal DeveloperToolbarReading Read(DevicePlatform platform) {
        bool automatic = AutomaticallyShows && new LocalDevelopmentAddress(Scheme, Host, DevelopmentHosts).IsLocal;
        return new(IsAutomatic: automatic, IsVisible: Override ?? (HasViewport || automatic),
            InspectorControls: DeveloperToolsMenu.InspectorControls(platform), CaptureControl: DeveloperCaptureMenu.Control(platform));
    }

    #endregion
}

/// The status shown in Site Settings and whether the page presents the toolbar.
public sealed record DeveloperToolbarReading(bool IsAutomatic, bool IsVisible, IReadOnlyList<DeveloperInspectorControl> InspectorControls,
    DeveloperCaptureControl? CaptureControl);

/// A toolbar action and the inspector panel it selects.
public sealed record DeveloperInspectorControl(SiteControlAction Action, InspectorPanel Panel);
