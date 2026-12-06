namespace CrestCore.Contracts;

/// One group of rows on a Settings page, with the heading the Mac gives it,
/// or none where the Mac draws the group without one. A group is known by its
/// section alone. A section travels as its index in `All`, so `All` is
/// append-only.
public sealed class SettingsSection {
    #region Static Variables

    // General

    public static readonly SettingsSection DefaultBrowser = new(name: "defaultBrowser", title: null,
        searchTerms: "make Crest the default check again");
    public static readonly SettingsSection Startup = new(name: "startup", title: "Startup",
        searchTerms: "launch restore when Crest opens");
    public static readonly SettingsSection Sidebar = new(name: "sidebar", title: "Sidebar",
        searchTerms: "floating sidebar narrow window");
    public static readonly SettingsSection Translation = new(name: "translation", title: "Translation",
        searchTerms: "translate languages");
    public static readonly SettingsSection TranslationLanguages = new(name: "translationLanguages",
        title: "Translate automatically from",
        searchTerms: "languages download translate");
    public static readonly SettingsSection Webpages = new(name: "webpages", title: "Webpages",
        searchTerms: "spelling spell check typing text editing");
    public static readonly SettingsSection PictureInPicture = new(name: "pictureInPicture", title: "Picture in Picture",
        searchTerms: "video floating PiP");
    public static readonly SettingsSection Developer = new(name: "developer", title: "Developer",
        searchTerms: "localhost local pages developer toolbar");
    public static readonly SettingsSection Quitting = new(name: "quitting", title: "Quitting",
        searchTerms: "quit confirm");

    // Tabs

    public static readonly SettingsSection NewTabs = new(name: "newTabs", title: "New tabs",
        searchTerms: "focus switch Shift Command-click middle-click move between Spaces position folder");
    public static readonly SettingsSection PinnedAndSavedTabs = new(name: "pinnedAndSavedTabs", title: "Pinned and saved tabs",
        searchTerms: "pinned saved close resume restore root URL favicon unload unloading return");
    public static readonly SettingsSection SplitView = new(name: "splitView", title: "Split View",
        searchTerms: "pointer mouse focus");
    public static readonly SettingsSection Switching = new(name: "switching", title: "Switching",
        searchTerms: "recent tabs switcher Control-Tab");
    public static readonly SettingsSection Tidy = new(name: "tidy", title: "Tidy",
        searchTerms: "organize sort open tabs into groups by topic Apple Intelligence");
    public static readonly SettingsSection SidebarWidgets = new(name: "sidebarWidgets", title: "Sidebar widgets",
        searchTerms: "widgets Now Playing media cards");

    // Links

    public static readonly SettingsSection ExternalLinks = new(name: "externalLinks", title: "Links from other apps",
        searchTerms: "external apps open in Space default links");
    public static readonly SettingsSection QuickWindow = new(name: "quickWindow", title: "Quick Window",
        searchTerms: "auto-archive remember Space site");
    public static readonly SettingsSection Peek = new(name: "peek", title: "Peek",
        searchTerms: "cross-site links pinned saved modifier animation preview");
    public static readonly SettingsSection Routing = new(name: "routing", title: "Routing",
        searchTerms: "routes rules sites open in Space new route");

    // About

    public static readonly SettingsSection AppIdentity = new(name: "appIdentity", title: null,
        searchTerms: "version build");
    public static readonly SettingsSection SoftwareUpdates = new(name: "softwareUpdates", title: "Software updates",
        searchTerms: "updates update channel check for updates automatically download install Stable Nightly Development Experimental");
    public static readonly SettingsSection ReleaseNotes = new(name: "releaseNotes", title: null,
        searchTerms: "what's new changelog release notes");
    public static readonly SettingsSection CommunityAndSupport = new(name: "communityAndSupport", title: "Community and support",
        searchTerms: "feedback Reddit GitHub issues report roadmap support community");

    // Advanced

    public static readonly SettingsSection Setup = new(name: "setup", title: "Setup",
        searchTerms: "onboarding again");
    public static readonly SettingsSection FeatureFlags = new(name: "featureFlags", title: null,
        searchTerms: "experimental");
    public static readonly SettingsSection ImportAndExport = new(name: "importAndExport", title: "Import and export",
        searchTerms: "import export backup bookmarks HTML another browser data");

    // Search

    public static readonly SettingsSection Search = new(name: "search", title: "Search",
        searchTerms: "default search engine Google private windows suggestions Tab Space providers");
    public static readonly SettingsSection Results = new(name: "results", title: "Results",
        searchTerms: "command palette layout top hit open tabs match reasons blended");
    public static readonly SettingsSection PaletteSections = new(name: "paletteSections", title: "Sections",
        searchTerms: "sections order reset results shown");
    public static readonly SettingsSection AlsoShow = new(name: "alsoShow", title: "Also show",
        searchTerms: "settings pages scope filters calculator paste and go");
    public static readonly SettingsSection Typing = new(name: "typing", title: "Typing",
        searchTerms: "sites before search complete addresses inline autocomplete learn clear learned choices");
    public static readonly SettingsSection SearchProviders = new(name: "searchProviders", title: null,
        searchTerms: "site searches providers shortcuts keywords YouTube Wikipedia scopes add provider restore defaults");

    // Ad Blocking

    public static readonly SettingsSection ContentBlockingLevel = new(name: "contentBlockingLevel", title: null,
        searchTerms: "ads trackers content blocking level strict balanced off customized");
    public static readonly SettingsSection AdsAndTrackers = new(name: "adsAndTrackers", title: "Ads and Trackers",
        searchTerms: "filter lists EasyList EasyPrivacy");
    public static readonly SettingsSection RegionalFilterLists = new(name: "regionalFilterLists", title: "Regional",
        searchTerms: "filter lists regional languages");
    public static readonly SettingsSection AnnoyancesFilterLists = new(name: "annoyancesFilterLists", title: "Annoyances",
        searchTerms: "filter lists cookie notices annoyances");
    public static readonly SettingsSection FilterListUpdates = new(name: "filterListUpdates", title: null,
        searchTerms: "update now filter lists");
    public static readonly SettingsSection CustomFilterLists = new(name: "customFilterLists", title: "Your Lists",
        searchTerms: "subscribe custom filter lists address URL add list");
    public static readonly SettingsSection CustomFilters = new(name: "customFilters", title: "My Filters",
        searchTerms: "custom rules block element");
    public static readonly SettingsSection BlockingSites = new(name: "blockingSites", title: "Sites with Blocking Off",
        searchTerms: "sites allowlist exceptions turn on blocking");

    // Shortcuts

    public static readonly SettingsSection Shortcuts = new(name: "shortcuts", title: null,
        searchTerms: "keyboard keys commands rebind remap hotkeys");

    // Feature Flags

    public static readonly SettingsSection Performance = new(name: "performance", title: "Performance",
        searchTerms: "background tabs frame rate");
    public static readonly SettingsSection EngineFeatureFlags = new(name: "engineFeatureFlags", title: null,
        searchTerms: "WebKit Chromium experimental preview testable developer stable runtime flags features");

    // Appearance

    public static readonly SettingsSection LookAndFeelPreview = new(name: "lookAndFeelPreview", title: null);
    public static readonly SettingsSection AddressBar = new(name: "addressBar", title: "Address bar",
        searchTerms: "toolbar position layout");
    public static readonly SettingsSection SpaceIcons = new(name: "spaceIcons", title: "Space icons",
        searchTerms: "sidebar dots");
    public static readonly SettingsSection Window = new(name: "window", title: "Window",
        searchTerms: "theme accent color sidebar left right fullscreen interface");
    public static readonly SettingsSection TabsAndPins = new(name: "tabsAndPins", title: "Tabs and pins",
        searchTerms: "corner radius spacing padding density pin layout rows accent");
    public static readonly SettingsSection TabStatus = new(name: "tabStatus", title: "Tab status",
        searchTerms: "badge replace icon audio");
    public static readonly SettingsSection AddressField = new(name: "addressField", title: "Address field",
        searchTerms: "one line two lines site only accent outline editing copy URL");
    public static readonly SettingsSection Folders = new(name: "folders", title: "Folders");
    public static readonly SettingsSection Groups = new(name: "groups", title: "Groups");

    /// Which sidebar rows preview themselves, where only the pointer resting on one does.
    public static readonly SettingsSection HoverPreviews = new(name: "hoverPreviews", title: "Preview hover",
        searchTerms: "hover preview tabs folders cards");

    /// Which sidebar rows preview themselves, where a finger holding one does too.
    public static readonly SettingsSection HoldPreviews = new(name: "holdPreviews", title: "Previews",
        searchTerms: "preview tabs folders cards");

    public static readonly SettingsSection Page = new(name: "page", title: "Page",
        searchTerms: "default page zoom percentage scale");
    public static readonly SettingsSection AppIcon = new(name: "appIcon", title: "App icon",
        searchTerms: "Dock alternate icon");
    public static readonly SettingsSection MoreCustomization = new(name: "moreCustomization", title: null,
        searchTerms: "animation motion fine tuning");
    public static readonly SettingsSection LookAndFeelReset = new(name: "lookAndFeelReset", title: null,
        searchTerms: "reset appearance defaults");

    // A Space's Browsing

    /// What a Space searches with, its suggestions and when it archives tabs.
    public static readonly SettingsSection SpaceBrowsing = new(name: "spaceBrowsing", title: "Browsing",
        searchTerms: "search engine suggestions archive tabs cleanup");
    /// The way into Autofill from a Space's Browsing.
    public static readonly SettingsSection SpaceAutofill = new(name: "spaceAutofill", title: null,
        searchTerms: "passwords autofill");
    /// Whether a group's Spaces show their own pinned tabs.
    public static readonly SettingsSection SpacePinnedTabs = new(name: "spacePinnedTabs", title: null,
        searchTerms: "separate pinned tabs group");
    /// Where a Space's downloads go.
    public static readonly SettingsSection SpaceDownloads = new(name: "spaceDownloads", title: "Downloads",
        searchTerms: "downloads folder save location ask where to save");

    // A Space's Privacy

    /// Whether a Space asks the device owner before it shows.
    public static readonly SettingsSection SpaceLock = new(name: "spaceLock", title: "Lock",
        searchTerms: "Touch ID Face ID password private protect");
    /// How long a Space keeps each kind of record.
    public static readonly SettingsSection Keep = new(name: "keep", title: "Keep",
        searchTerms: "history retention records archive downloads delete older");

    // Privacy

    /// What the operating system lets Crest reach.
    public static readonly SettingsSection SystemPermissions = new(name: "systemPermissions", title: "System permissions",
        searchTerms: "access camera microphone location notifications passkeys files folders downloads allow blocked repair");
    /// Each Space, opening its own Privacy.
    public static readonly SettingsSection SpacesPrivacy = new(name: "spacesPrivacy", title: "Spaces",
        searchTerms: "each Space history site permissions privacy");

    /// A Space picked on the page itself and its privacy, where Spaces have no pages of their own in Settings.
    public static readonly SettingsSection ChosenSpacePrivacy = new(name: "chosenSpacePrivacy", title: null,
        searchTerms: "choose Space privacy");

    /// The live extensions registry and its controls for one Space.
    public static readonly SettingsSection SpaceExtensions = new(name: "spaceExtensions", title: null,
        searchTerms: "extensions add-ons Chrome Web Store install remove installed Chromium extension manager shortcuts permissions copies");

    /// The choices a Space saved for sites.
    public static readonly SettingsSection SitePermissions = new(name: "sitePermissions", title: "Site permissions",
        searchTerms: "camera microphone location notifications reset");

    /// The sites that keep data in a Space.
    public static readonly SettingsSection WebsiteData = new(name: "websiteData", title: "Website data",
        searchTerms: "cookies cache storage remove signed out");

    /// Clearing what a Space browsed within a time range.
    public static readonly SettingsSection ClearBrowsingData = new(name: "clearBrowsingData", title: "Clear browsing data",
        searchTerms: "history cache time range");

    /// The note that a group's Spaces share a Space's privacy, on its own after the other groups.
    public static readonly SettingsSection SpaceGroupSharing = new(name: "spaceGroupSharing", title: null);

    // Pages the platforms still draw themselves, which search finds by the
    // sections listed here.

    // Engines

    public static readonly SettingsSection DefaultEngine = new(name: "defaultEngine", title: "Default engine",
        searchTerms: "Chromium WebKit hybrid recommended browser engine");
    public static readonly SettingsSection EngineRules = new(name: "engineRules", title: "Website rules",
        searchTerms: "websites rules site engine protected video DRM compatibility");

    // Sync

    public static readonly SettingsSection ICloud = new(name: "iCloud", title: "iCloud",
        searchTerms: "CloudKit sync status account upload download errors");
    public static readonly SettingsSection SyncScope = new(name: "syncScope", title: "What syncs",
        searchTerms: "Spaces tabs history passwords cookies website data");
    public static readonly SettingsSection SyncDiagnostics = new(name: "syncDiagnostics", title: null,
        searchTerms: "diagnostics monitor pending records");

    // Autofill

    public static readonly SettingsSection CrestPasswords = new(name: "crestPasswords", title: "Crest Passwords",
        searchTerms: "passwords credentials autofill iCloud Keychain");
    public static readonly SettingsSection SavedPasswords = new(name: "savedPasswords", title: "Saved passwords",
        searchTerms: "search sort import export select one-time codes authenticator two-factor");
    public static readonly SettingsSection SystemPasskeys = new(name: "systemPasskeys", title: "System passkeys",
        searchTerms: "passkeys access");
    public static readonly SettingsSection Addresses = new(name: "addresses", title: "Addresses",
        searchTerms: "autofill address");
    public static readonly SettingsSection PaymentCards = new(name: "paymentCards", title: "Payment cards",
        searchTerms: "credit card autofill");

    // Agents

    public static readonly SettingsSection AgentAccess = new(name: "agentAccess", title: null,
        searchTerms: "AI MCP model context protocol coding agents automation Claude Codex Cursor");
    public static readonly SettingsSection AgentConnection = new(name: "agentConnection", title: "Connect an Agent",
        searchTerms: "connect command line terminal setup");
    public static readonly SettingsSection AgentSpaces = new(name: "agentSpaces", title: "Spaces",
        searchTerms: "agent Spaces allowed");
    public static readonly SettingsSection AgentScripts = new(name: "agentScripts", title: null,
        searchTerms: "scripts pages");
    public static readonly SettingsSection AgentSessions = new(name: "agentSessions", title: "Connected",
        searchTerms: "connected agents sessions activity disconnect");
    public static readonly SettingsSection AllowedAgents = new(name: "allowedAgents", title: "Allowed agents",
        searchTerms: "forget remove agents");

    // A Space's Appearance

    /// Crest Studio, which shapes a Space's name, crest and colors.
    public static readonly SettingsSection SpaceAppearance = new(name: "spaceAppearance", title: null,
        searchTerms: "Crest Studio name icon emblem colors theme banner background pattern gradient accent intensity light dark");

    public static IReadOnlyList<SettingsSection> All { get; } = [
        DefaultBrowser, Startup, Sidebar, Translation, TranslationLanguages, Webpages, PictureInPicture, Developer, Quitting,
        NewTabs, PinnedAndSavedTabs, SplitView, Switching, Tidy, SidebarWidgets, ExternalLinks, QuickWindow, Peek, Routing,
        AppIdentity, SoftwareUpdates, ReleaseNotes, CommunityAndSupport, Setup, FeatureFlags, ImportAndExport,
        Search, Results, PaletteSections, AlsoShow, Typing, SearchProviders,
        ContentBlockingLevel, AdsAndTrackers, RegionalFilterLists, AnnoyancesFilterLists, FilterListUpdates,
        CustomFilterLists, CustomFilters, BlockingSites, Shortcuts, Performance, EngineFeatureFlags,
        LookAndFeelPreview, AddressBar, SpaceIcons, Window, TabsAndPins, TabStatus, AddressField, Folders, Groups,
        HoverPreviews, HoldPreviews, Page, AppIcon, MoreCustomization, LookAndFeelReset, SpaceBrowsing, SpaceAutofill, SpacePinnedTabs,
        SpaceDownloads, SpaceLock, Keep, SystemPermissions, SpacesPrivacy, ChosenSpacePrivacy, SpaceExtensions,
        SitePermissions, WebsiteData, ClearBrowsingData, SpaceGroupSharing, DefaultEngine, EngineRules, ICloud, SyncScope,
        SyncDiagnostics, CrestPasswords, SavedPasswords, SystemPasskeys, Addresses, PaymentCards,
        AgentAccess, AgentConnection, AgentSpaces, AgentScripts, AgentSessions, AllowedAgents, SpaceAppearance
    ];

    #endregion

    #region Variables

    public string Name { get; }

    /// The group's heading, or null where it has none.
    [Localized]
    public string? Title { get; }

    /// Words that find the group from the Settings search field beyond its
    /// heading and its rows' titles, or null where those say it all.
    [Localized]
    public string? SearchTerms { get; }

    /// The group's heading as text, or null where it has none.
    internal SettingsText? TitleText => Title is null ? null : new SettingsSectionTitleText(this);

    /// The group's search words as text, or null where it has none.
    internal SettingsText? SearchTermsText => SearchTerms is null ? null : new SettingsSectionSearchTermsText(this);

    #endregion

    #region Constructors

    private SettingsSection(string name, string? title, string? searchTerms = null) {
        Name = name;
        Title = title;
        SearchTerms = searchTerms;
    }

    #endregion

    #region Actions - Lookup

    public static SettingsSection? Named(string? name) => All.FirstOrDefault(section => section.Name == name);

    #endregion
}
