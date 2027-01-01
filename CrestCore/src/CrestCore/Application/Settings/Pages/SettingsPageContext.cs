using CrestCore.Contracts;

namespace CrestCore.Application;

/// One answer uses one session snapshot. The app holds its query lock throughout,
/// so each page can capture the device values it needs on first use and reuse them
/// across its rows without preparing the other pages.
internal sealed class SettingsPageContext {
    #region Variables

    private readonly CrestApp app;
    private Device Device => app.Device;
    private EngineRoster Engines => field ??= app.RegisteredEngines();
    private readonly SpaceState? space;
    private readonly IReadOnlyCollection<OperatingSystemFeature> systemFeatures;

    /// The device class the page is shown on.
    internal DevicePlatform Platform => Device.Platform;
    internal bool HasCustomShortcuts {
        get { lock (Device.Gate) return Device.ShortcutOverrides.IsCustomized; }
    }

    internal bool HasNativeLoginDevelopment => app.HasNativeLoginTestSession && WorkspaceKind.KeepsFile;

    /// The workspace the page is shown for.
    internal Guid WorkspaceId => Workspace.WorkspaceId;

    /// The session of that workspace.
    internal SessionState Session { get; }
    internal NativeSessionAuthority Workspace { get; }

    /// What kind of workspace it is: private, practice or persistent.
    internal WorkspaceKind WorkspaceKind => Workspace.Kind;

    /// The app's behavior preferences the workspace follows.
    internal AppPreferences Preferences => field ??= Workspace.Preferences(Session);

    private Guid? preferencesWorkspaceId;

    /// The workspace that keeps those preferences: the page's own, or, for a
    /// workspace that keeps none, the persistent one.
    internal Guid PreferencesWorkspaceId => preferencesWorkspaceId ??= Device.AppPreferenceOwner(Workspace);

    /// This device's link preferences.
    internal LinkPreferences Links => field ??= Device.Links;

    private bool? canShowRoutes;
    internal bool CanShowRoutes => canShowRoutes ??= !Links.Routes.Any(route =>
        Session.Space(route.DestinationSpaceId) is { } space && Workspace.IsLocked(space));

    /// How Crest looks on this device.
    internal DeviceAppearance Appearance => field ??= Device.Appearance;

    /// How this device lays out a window's chrome.
    internal DeviceLayout Layout => field ??= Device.Layout;

    private bool? wearsStartingLayout;

    /// Whether the window wears the layout a device starts with, where
    /// Settings offers the others.
    internal bool WearsStartingLayout => wearsStartingLayout ??= !Platform.ChoosesLayoutInSettings
        || Device.PresetOffer(LayoutPreset.Sidebar, Layout, Appearance).IsCurrent;

    /// The search providers this device offers, and its defaults.
    internal SearchCatalog Search => field ??= Device.SearchCatalog;

    /// Resolve the providers once for both default menus and their selections.
    internal IReadOnlyList<SearchProvider> DefaultSearchChoices => field ??= [.. Search.DefaultChoices];
    internal SearchProvider DefaultSearch => field ??= Search.Default;
    internal SearchProvider PrivateSearch => field ??= Search.PrivateDefault;

    /// Ad blocking on this device: the level, whether lists differ from it,
    /// built-in and custom lists, and the person's own filters.
    internal FilterLists FilterLists => field ??= app.Filters.States();

    /// How this device shows pages: default zoom, background activity and high
    /// frame rate.
    internal PagePreferences Pages => field ??= Device.Pages;

    /// The registered default engine, or null while no engine is registered.
    internal EngineKind? DefaultEngine => Engines.Engines.FirstOrDefault(engine => engine.IsDefault)?.Kind;

    /// The Spaces of the session that are not being deleted, in order.
    internal IReadOnlyList<SpaceState> Spaces => field ??= Session.StayingSpaces;

    /// The Space a launch opens.
    internal Guid? LaunchSpaceId => field ??= Window.LaunchSpace(Session)?.Id;

    /// The Space shown in the window asking for its page, where one was named.
    internal Guid? SelectedSpaceId { get; }

    /// Whether the page covers the window its choices change, as a sheet does.
    internal bool CoversWindow { get; }

    /// The Space whose page's tab is shown. Only a tab of a Space's page reads
    /// it; any other page asking for it is a programming error.
    internal SpaceState Space => space ?? throw new InvalidOperationException("Only a tab of a Space's page has a Space.");

    /// The Space's own provider, or null while it follows its workspace's default.
    internal SearchProvider? SpaceSearch => field ??= Space.Settings.BrowsingPreferences.FollowsDefaultSearch
        ? null
        : Search.For(Space.Settings.BrowsingPreferences, WorkspaceKind.IsPrivate);

    /// Where the downloads of the shown Space go on this device: the device's
    /// Downloads folder, asking nothing, while it keeps none of its own.
    internal SpaceDownloadPreferences SpaceDownloads => field ??= Device.DownloadsFor(Space.Id);

    /// The primary of the shown Space's group while the group holds other
    /// Spaces, whose sign-ins, history and site data they all share, or null
    /// for a Space on its own.
    internal SpaceState? SharingPrimary => field ??= Session.GroupOf(Space.Id) is { Members.Count: > 1 } group ? group.Primary : null;

    /// Whether each Space has a page of its own in Settings, which holds its
    /// lock, the way into Autofill and where its downloads go. Where Spaces
    /// have none, as on iPhone and iPad, the platform lays those out beside
    /// what the core describes.
    internal bool SpacesHavePages => Platform.ListsSpacesInSettings;

    private bool? hasSpacePermissions;

    /// Whether the group has any saved decisions that Reset All would clear.
    internal bool HasSpacePermissions => hasSpacePermissions ??= Device.HasPermissionRecords(Space.Id);

    #endregion

    #region Constructors

    private SettingsPageContext(CrestApp app, NativeSessionAuthority workspace, SessionState session,
        IReadOnlyList<OperatingSystemFeature> systemFeatures, SpaceState? space, Guid? selectedSpaceId, bool coversWindow) {
        this.app = app;
        this.space = space;
        this.systemFeatures = [.. systemFeatures];
        Workspace = workspace;
        Session = session;
        SelectedSpaceId = selectedSpaceId;
        CoversWindow = coversWindow;
    }

    #endregion

    #region Actions - Creation

    /// The context of a page shown for `workspaceId`, on a system that offers
    /// `systemFeatures`, or `UnknownWorkspace`; for a tab of a Space's page,
    /// the Space `spaceId` names, or `UnknownSpace` for one the workspace
    /// does not hold.
    internal static SettingsPageContext Create(CrestApp app, Guid workspaceId, IReadOnlyList<OperatingSystemFeature> systemFeatures,
        Guid? spaceId = null, Guid? windowId = null, bool coversWindow = false) {
        ArgumentNullException.ThrowIfNull(systemFeatures);
        var device = app.Device;
        var workspace = device.Workspace(workspaceId);
        var session = workspace.Current;
        var space = spaceId is { } id ? session.Space(id) ?? throw new Rejected(new UnknownSpace(id)) : null;
        var window = windowId is { } requestingWindow ? device.OpenWindow(requestingWindow) : null;
        return new(app, workspace, session, systemFeatures, space, window?.WorkspaceId == workspaceId ? window.ShownSpaceId : null, coversWindow);
    }

    #endregion

    #region Actions - Offering

    /// BlockingSiteSettings offers one row per origin, from the first Space that turned blocking off.
    internal bool Offers(SetSiteContentBlocking edit) =>
        BlockingSiteSettings.Sites(Device).FirstOrDefault(site => site.Origin == edit.Origin)?.SpaceId == edit.SpaceId;

    /// Whether this device's engines offer `capability`.
    internal bool Offers(EngineCapability capability) => Engines.Offered.Contains(capability);

    /// Whether this device's operating system offers `feature`.
    internal bool Offers(OperatingSystemFeature feature) => systemFeatures.Contains(feature);

    #endregion
}
