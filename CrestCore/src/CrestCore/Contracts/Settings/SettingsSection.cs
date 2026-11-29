namespace CrestCore.Contracts;

/// One group of rows on a Settings page, with the heading the Mac gives it,
/// or none where the Mac draws the group without one. A group is known by its
/// section alone. A section travels as its index in `All`, so `All` is
/// append-only.
public sealed class SettingsSection {
    #region Static Variables

    // General

    public static readonly SettingsSection DefaultBrowser = new(name: "defaultBrowser", title: null);
    public static readonly SettingsSection Startup = new(name: "startup", title: "Startup");
    public static readonly SettingsSection Sidebar = new(name: "sidebar", title: "Sidebar");
    public static readonly SettingsSection Translation = new(name: "translation", title: "Translation");
    public static readonly SettingsSection TranslationLanguages = new(name: "translationLanguages",
        title: "Translate automatically from");
    public static readonly SettingsSection Webpages = new(name: "webpages", title: "Webpages");
    public static readonly SettingsSection PictureInPicture = new(name: "pictureInPicture", title: "Picture in Picture");
    public static readonly SettingsSection Developer = new(name: "developer", title: "Developer");
    public static readonly SettingsSection Quitting = new(name: "quitting", title: "Quitting");

    // Tabs

    public static readonly SettingsSection NewTabs = new(name: "newTabs", title: "New tabs");
    public static readonly SettingsSection PinnedAndSavedTabs = new(name: "pinnedAndSavedTabs", title: "Pinned and saved tabs");
    public static readonly SettingsSection SplitView = new(name: "splitView", title: "Split View");
    public static readonly SettingsSection Switching = new(name: "switching", title: "Switching");
    public static readonly SettingsSection Tidy = new(name: "tidy", title: "Tidy");
    public static readonly SettingsSection SidebarWidgets = new(name: "sidebarWidgets", title: "Sidebar widgets");

    // Links

    public static readonly SettingsSection ExternalLinks = new(name: "externalLinks", title: "Links from other apps");
    public static readonly SettingsSection QuickWindow = new(name: "quickWindow", title: "Quick Window");
    public static readonly SettingsSection Peek = new(name: "peek", title: "Peek");
    public static readonly SettingsSection Routing = new(name: "routing", title: "Routing");

    // About

    public static readonly SettingsSection AppIdentity = new(name: "appIdentity", title: null);
    public static readonly SettingsSection SoftwareUpdates = new(name: "softwareUpdates", title: "Software updates");
    public static readonly SettingsSection ReleaseNotes = new(name: "releaseNotes", title: null);
    public static readonly SettingsSection CommunityAndSupport = new(name: "communityAndSupport", title: "Community and support");

    // Advanced

    public static readonly SettingsSection Setup = new(name: "setup", title: "Setup");
    public static readonly SettingsSection FeatureFlags = new(name: "featureFlags", title: null);
    public static readonly SettingsSection ImportAndExport = new(name: "importAndExport", title: "Import and export");

    // Search

    public static readonly SettingsSection Search = new(name: "search", title: "Search");
    public static readonly SettingsSection Results = new(name: "results", title: "Results");
    public static readonly SettingsSection PaletteSections = new(name: "paletteSections", title: "Sections");
    public static readonly SettingsSection AlsoShow = new(name: "alsoShow", title: "Also show");
    public static readonly SettingsSection Typing = new(name: "typing", title: "Typing");
    public static readonly SettingsSection SearchProviders = new(name: "searchProviders", title: null);

    public static IReadOnlyList<SettingsSection> All { get; } = [
        DefaultBrowser, Startup, Sidebar, Translation, TranslationLanguages, Webpages, PictureInPicture, Developer, Quitting,
        NewTabs, PinnedAndSavedTabs, SplitView, Switching, Tidy, SidebarWidgets, ExternalLinks, QuickWindow, Peek, Routing,
        AppIdentity, SoftwareUpdates, ReleaseNotes, CommunityAndSupport, Setup, FeatureFlags, ImportAndExport,
        Search, Results, PaletteSections, AlsoShow, Typing, SearchProviders
    ];

    #endregion

    #region Variables

    public string Name { get; }

    /// The group's heading, or null where it has none.
    [Localized]
    public string? Title { get; }

    /// The group's heading as text, or null where it has none.
    internal SettingsText? TitleText => Title is null ? null : new SettingsSectionTitleText(this);

    #endregion

    #region Constructors

    private SettingsSection(string name, string? title) {
        Name = name;
        Title = title;
    }

    #endregion

    #region Actions - Lookup

    public static SettingsSection? Named(string? name) => All.FirstOrDefault(section => section.Name == name);

    #endregion
}
