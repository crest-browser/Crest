using CrestCore.Contracts;

namespace CrestCore.Application;

/// What a Settings page's descriptions may read while the core answers it: the
/// device's platform, what its engines and operating system offer, the app's
/// preferences and the workspace that keeps them, the device's link
/// preferences and appearance, the session of the workspace the page is
/// shown for, and the device's search providers. It is made once for each answer; nothing here is named for one
/// row or one page.
internal sealed class SettingsPageContext {
    #region Variables

    /// The device class the page is shown on.
    internal DevicePlatform Platform { get; }

    /// The workspace the page is shown for.
    internal Guid WorkspaceId { get; }

    /// The session of that workspace.
    internal SessionState Session { get; }

    /// The app's behavior preferences the workspace follows.
    internal AppPreferences Preferences { get; }

    /// The workspace that keeps those preferences: the page's own, or, for a
    /// workspace that keeps none, the persistent one.
    internal Guid PreferencesWorkspaceId { get; }

    /// This device's link preferences.
    internal LinkPreferences Links { get; }

    /// How Crest looks on this device.
    internal DeviceAppearance Appearance { get; }

    /// The search providers this device offers, and its defaults.
    internal SearchCatalog Search { get; }

    /// Ad blocking on this device: the level, whether lists differ from it,
    /// built-in and custom lists, and the person's own filters.
    internal FilterLists FilterLists { get; }

    /// How this device shows pages: default zoom, background activity and high
    /// frame rate.
    internal PagePreferences Pages { get; }

    /// The registered default engine, or null while no engine is registered.
    internal EngineKind? DefaultEngine { get; }

    /// The Spaces of the session that are not being deleted, in order.
    internal IReadOnlyList<SpaceState> Spaces => Session.StayingSpaces;

    /// The Space a launch opens.
    internal Guid? LaunchSpaceId => Window.LaunchSpace(Session)?.Id;

    private readonly IReadOnlyCollection<EngineCapability> capabilities;
    private readonly IReadOnlyCollection<OperatingSystemFeature> systemFeatures;

    #endregion

    #region Constructors

    private SettingsPageContext(DevicePlatform platform, Guid workspaceId, SessionState session, AppPreferences preferences,
        Guid preferencesWorkspaceId, LinkPreferences links, DeviceAppearance appearance,
        IReadOnlyCollection<EngineCapability> capabilities, IReadOnlyCollection<OperatingSystemFeature> systemFeatures,
        SearchCatalog search, FilterLists filterLists, PagePreferences pages, EngineKind? defaultEngine) {
        Platform = platform;
        WorkspaceId = workspaceId;
        Session = session;
        Preferences = preferences;
        PreferencesWorkspaceId = preferencesWorkspaceId;
        Links = links;
        Appearance = appearance;
        this.capabilities = capabilities;
        this.systemFeatures = systemFeatures;
        Search = search;
        FilterLists = filterLists;
        Pages = pages;
        DefaultEngine = defaultEngine;
    }

    #endregion

    #region Actions - Creation

    /// The context of a page shown for `workspaceId`, on a system that offers
    /// `systemFeatures`, or `UnknownWorkspace`.
    internal static SettingsPageContext Create(CrestApp app, Guid workspaceId, IReadOnlyList<OperatingSystemFeature> systemFeatures) {
        ArgumentNullException.ThrowIfNull(systemFeatures);
        var device = app.Device;
        var workspace = device.Workspace(workspaceId);
        var session = workspace.Current;
        Guid owner = workspace.Kind.KeepsAppPreferences ? workspaceId : device.PersistentWorkspace ?? workspaceId;
        var engines = app.RegisteredEngines();
        var defaultEngine = engines.Engines.FirstOrDefault(engine => engine.IsDefault)?.Kind;
        return new(device.Platform, workspaceId, session, workspace.Preferences(session), owner, device.Links, device.Appearance,
            engines.Offered, [.. systemFeatures], device.SearchCatalog, app.Filters.States(), device.Pages, defaultEngine);
    }

    #endregion

    #region Actions - Offering

    /// Whether this device's engines offer `capability`.
    internal bool Offers(EngineCapability capability) => capabilities.Contains(capability);

    /// Whether this device's operating system offers `feature`.
    internal bool Offers(OperatingSystemFeature feature) => systemFeatures.Contains(feature);

    #endregion
}
