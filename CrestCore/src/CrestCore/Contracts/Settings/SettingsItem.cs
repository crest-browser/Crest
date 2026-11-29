namespace CrestCore.Contracts;

/// One row of a Settings page, as the Mac draws it: its title and subtitle,
/// spelled as the Mac spells them, and the accessibility identifier the Mac's
/// control ships with, where it has one. A row is known by its item alone.
/// An item travels as its index in `All`, so `All` is append-only.
public sealed class SettingsItem {
    #region Static Variables

    // General

    /// Whether Crest is the default browser, and the way to make it so.
    public static readonly SettingsItem DefaultBrowser = new(name: "defaultBrowser", title: "Default browser");

    /// What a new window shows first.
    public static readonly SettingsItem StartupBehavior = new(name: "startupBehavior", title: "When Crest opens");

    /// Whether a launch opens on a new tab rather than the Start Page.
    public static readonly SettingsItem StartsOnNewTab = new(name: "startsOnNewTab", title: "Start on new tab",
        accessibilityIdentifier: "start-on-new-tab");

    /// The Space a launch opens.
    public static readonly SettingsItem DefaultSpace = new(name: "defaultSpace", title: "Default Space",
        accessibilityIdentifier: "default-space-picker");

    /// Whether a narrow window may float its sidebar over the page.
    public static readonly SettingsItem AllowsFloatingSidebar = new(name: "allowsFloatingSidebar", title: "Allow floating sidebar",
        accessibilityIdentifier: "allow-floating-sidebar");

    public static readonly SettingsItem OffersTranslation = new(name: "offersTranslation", title: "Offer to translate pages");

    public static readonly SettingsItem AutomaticallyTranslates = new(name: "automaticallyTranslates",
        title: "Translate automatically", accessibilityIdentifier: "automatic-translation-toggle");

    /// The downloaded languages a page translates from without being asked,
    /// each with the language it translates into.
    public static readonly SettingsItem TranslationLanguages = new(name: "translationLanguages",
        title: "Translate automatically from");

    public static readonly SettingsItem ChecksSpelling = new(name: "checksSpelling", title: "Check spelling",
        accessibilityIdentifier: "continuous-spell-checking-toggle");

    /// A picture-in-picture window as the switches below it draw one.
    public static readonly SettingsItem PictureInPicturePreview = new(name: "pictureInPicturePreview",
        title: "Picture in Picture preview");

    public static readonly SettingsItem ShowsPictureInPictureBorder = new(name: "showsPictureInPictureBorder", title: "Show border",
        accessibilityIdentifier: "picture-in-picture-window-border");

    public static readonly SettingsItem UsesSquarePictureInPictureCorners = new(name: "usesSquarePictureInPictureCorners",
        title: "Square corners", accessibilityIdentifier: "picture-in-picture-square-corners");

    public static readonly SettingsItem AutomaticallyEntersPictureInPicture = new(name: "automaticallyEntersPictureInPicture",
        title: "When switching tabs", accessibilityIdentifier: "automatic-picture-in-picture-toggle");

    public static readonly SettingsItem FloatsVideoOnAppSwitch = new(name: "floatsVideoOnAppSwitch", title: "When switching apps");

    public static readonly SettingsItem FloatsVideoOnDesktopSwitch = new(name: "floatsVideoOnDesktopSwitch",
        title: "When leaving Crest’s desktop");

    public static readonly SettingsItem FloatsMutedVideo = new(name: "floatsMutedVideo", title: "Float muted videos",
        accessibilityIdentifier: "picture-in-picture-muted-video");

    public static readonly SettingsItem RedocksVideoOnFocus = new(name: "redocksVideoOnFocus",
        title: "Return video when its tab regains focus");

    public static readonly SettingsItem AutomaticallyShowsDeveloperToolbar = new(name: "automaticallyShowsDeveloperToolbar",
        title: "Developer toolbar on local pages", accessibilityIdentifier: "automatic-developer-toolbar-toggle");

    public static readonly SettingsItem ConfirmsQuit = new(name: "confirmsQuit", title: "Ask before quitting",
        accessibilityIdentifier: "ask-before-quitting");

    // Tabs

    public static readonly SettingsItem FocusesNewTabs = new(name: "focusesNewTabs", title: "Switch to tabs opened from links",
        subtitle: "Hold Shift as you open a link to do the opposite.",
        accessibilityIdentifier: "focus-new-tabs-opened-from-links-toggle");

    public static readonly SettingsItem FollowsMovedTabs = new(name: "followsMovedTabs", title: "Follow tabs moved to another Space",
        accessibilityIdentifier: "follow-tabs-moved-to-another-space-toggle");

    public static readonly SettingsItem NewTabPosition = new(name: "newTabPosition", title: "Open new tabs at",
        accessibilityIdentifier: "new-tab-position");

    public static readonly SettingsItem NewTabsJoinFolder = new(name: "newTabsJoinFolder", title: "Open new tabs in the current folder",
        accessibilityIdentifier: "new-tabs-join-folder-toggle");

    public static readonly SettingsItem PinnedTabClose = new(name: "pinnedTabClose", title: "Pinned tabs after closing",
        accessibilityIdentifier: "pinned-tab-close-policy");

    public static readonly SettingsItem SavedTabClose = new(name: "savedTabClose", title: "Saved tabs after closing",
        accessibilityIdentifier: "saved-tab-close-policy");

    public static readonly SettingsItem UnloadedSavedTabsStay = new(name: "unloadedSavedTabsStay", title: "Keep saved tabs after unloading",
        accessibilityIdentifier: "saved-tab-unload-keeps-tab");

    public static readonly SettingsItem SavedTabFaviconReturnsToSavedUrl = new(name: "savedTabFaviconReturnsToSavedUrl",
        title: "Click the favicon to return to the saved URL", accessibilityIdentifier: "saved-tab-favicon-root-return");

    public static readonly SettingsItem SplitFocusFollowsMouse = new(name: "splitFocusFollowsMouse", title: "Focus follows pointer");

    public static readonly SettingsItem ShowsRecentTabs = new(name: "showsRecentTabs", title: "Show recent tabs while switching");

    /// Whether the sidebar offers Tidy, and what Tidy needs to run here.
    public static readonly SettingsItem TabTidying = new(name: "tabTidying", title: "Offer Tidy for open tabs",
        accessibilityIdentifier: "offer-tab-tidying-toggle");

    /// The sidebar widgets a person turns on or off.
    public static readonly SettingsItem SidebarWidgets = new(name: "sidebarWidgets", title: "Sidebar widgets");

    // Links

    /// Where a link from another app opens when no route takes it.
    public static readonly SettingsItem ExternalLinkDestination = new(name: "externalLinkDestination", title: "Open in",
        accessibilityIdentifier: "external-link-destination");

    /// The Space a link from another app opens in, for a destination that asks for one.
    public static readonly SettingsItem ExternalLinkSpace = new(name: "externalLinkSpace", title: "Space");

    public static readonly SettingsItem QuickWindowArchivePolicy = new(name: "quickWindowArchivePolicy", title: "Auto-archive");

    public static readonly SettingsItem RemembersSpaceBySite = new(name: "remembersSpaceBySite",
        title: "Remember the chosen Space for each site");

    public static readonly SettingsItem OpensPeekAutomatically = new(name: "opensPeekAutomatically",
        title: "Open cross-site links from pinned and saved tabs in Peek", accessibilityIdentifier: "automatic-peek");

    public static readonly SettingsItem PeekModifier = new(name: "peekModifier", title: "Open Peek with",
        accessibilityIdentifier: "peek-click-modifier");

    public static readonly SettingsItem DragsLinksToPeek = new(name: "dragsLinksToPeek", title: "Drag links to Peek",
        accessibilityIdentifier: "drag-links-to-peek-toggle");

    public static readonly SettingsItem DimsPageBehindPeek = new(name: "dimsPageBehindPeek", title: "Dim the page behind Peek",
        accessibilityIdentifier: "dim-page-behind-peek-toggle");

    public static readonly SettingsItem PeekSize = new(name: "peekSize", title: "Peek size", accessibilityIdentifier: "peek-size");

    public static readonly SettingsItem PeekOpenLength = new(name: "peekOpenLength", title: "Peek animation time",
        accessibilityIdentifier: "peek-animation-time");

    /// A sample Peek floated over Settings, so a person can try the Peek they chose.
    public static readonly SettingsItem TestPeek = new(name: "testPeek", title: "Test Peek", accessibilityIdentifier: "test-peek");

    /// The routes that send matching links from other apps to a Space, in the order they are tried.
    public static readonly SettingsItem LinkRoutes = new(name: "linkRoutes", title: "Routing");

    // About

    /// The running app's icon, name, version and build.
    public static readonly SettingsItem AppIdentity = new(name: "appIdentity", title: "Crest Browser");

    /// Software update checks, channel and status.
    public static readonly SettingsItem SoftwareUpdates = new(name: "softwareUpdates", title: "Software updates");

    /// The link to this build's release notes on Crest's site.
    public static readonly SettingsItem ReleaseNotes = new(name: "releaseNotes", title: "What's New",
        accessibilityIdentifier: "about-whats-new-link");

    /// The link to Crest's Reddit community.
    public static readonly SettingsItem ShareFeedback = new(name: "shareFeedback", title: "Share Feedback on r/CrestBrowser",
        accessibilityIdentifier: "about-feedback-link");

    /// The link to Crest's issue tracker.
    public static readonly SettingsItem ReportIssue = new(name: "reportIssue", title: "Report an Issue",
        accessibilityIdentifier: "about-issues-link");

    /// The link to Crest's public roadmap.
    public static readonly SettingsItem ViewRoadmap = new(name: "viewRoadmap", title: "View the Roadmap",
        accessibilityIdentifier: "about-roadmap-link");

    // Advanced

    /// Starts Crest Setup over from the welcome screen.
    public static readonly SettingsItem RerunOnboarding = new(name: "rerunOnboarding", title: "Rerun onboarding");

    /// Opens Crest Setup directly on Spaces review and customization.
    public static readonly SettingsItem ReviewAndCustomizeSetup = new(name: "reviewAndCustomizeSetup",
        title: "Review & Customize Setup…");

    /// Opens Crest Setup to import tabs and Spaces from another browser.
    public static readonly SettingsItem ImportFromAnotherBrowser = new(name: "importFromAnotherBrowser",
        title: "Import from Another Browser…");

    /// Opens the Feature Flags subpage.
    public static readonly SettingsItem FeatureFlags = new(name: "featureFlags", title: "Feature Flags",
        accessibilityIdentifier: "settings-featureFlags");

    /// Importing and exporting browser data and bookmarks.
    public static readonly SettingsItem DataPortability = new(name: "dataPortability", title: "Import and export");

    // Search

    /// The search every Space follows unless it chose its own.
    public static readonly SettingsItem DefaultSearch = new(name: "defaultSearch", title: "Default search",
        accessibilityIdentifier: "default-search");

    /// The search a private window's Space follows unless it chose its own.
    public static readonly SettingsItem PrivateSearch = new(name: "privateSearch", title: "Private windows",
        accessibilityIdentifier: "private-search");

    public static readonly SettingsItem SearchSuggestions = new(name: "searchSuggestions", title: "Search suggestions",
        accessibilityIdentifier: "default-search-suggestions");

    public static readonly SettingsItem TabToSearchProviders = new(name: "tabToSearchProviders", title: "Tab to search providers",
        subtitle: "Type a provider’s name or shortcut and press Tab.", accessibilityIdentifier: "palette-tab-to-search");

    /// When a space after a provider's shortcut searches that provider; the
    /// line under it is what a person types for the choice made now.
    public static readonly SettingsItem SpaceToSearchProviders = new(name: "spaceToSearchProviders",
        title: "Space to search providers", accessibilityIdentifier: "palette-space-to-search");

    /// Whether the palette keeps rows under a header for their kind or blends them into one list.
    public static readonly SettingsItem ResultsLayout = new(name: "resultsLayout", title: "Layout", accessibilityIdentifier: "palette-layout");

    public static readonly SettingsItem ShowsTopHit = new(name: "showsTopHit", title: "Top Hit", accessibilityIdentifier: "palette-top-hit");

    public static readonly SettingsItem PrefersOpenTabs = new(name: "prefersOpenTabs", title: "Prefer open tabs",
        accessibilityIdentifier: "palette-prefer-open-tabs");

    public static readonly SettingsItem ShowsMatchReasons = new(name: "showsMatchReasons", title: "Show match reasons",
        subtitle: "Notes why each result is there, such as “Often visited” or “Already open”.",
        accessibilityIdentifier: "palette-shows-reasons");

    /// The kinds of result the palette shows as sections, in their order, each
    /// with how many rows it shows and whether it shows.
    public static readonly SettingsItem PaletteSections = new(name: "paletteSections", title: "Sections");

    /// Puts the palette's sections back in their default order.
    public static readonly SettingsItem ResetPaletteSectionOrder = new(name: "resetPaletteSectionOrder", title: "Reset Order",
        accessibilityIdentifier: "palette-reset-order");

    public static readonly SettingsItem ShowsSettingsPages = new(name: "showsSettingsPages", title: "Settings Pages",
        subtitle: "Finds Settings pages by name.", accessibilityIdentifier: "palette-source-settingsPages");

    public static readonly SettingsItem ShowsScopeFilters = new(name: "showsScopeFilters", title: "@ Filters",
        subtitle: "Type @tabs, @saved, @history, @actions or @spaces, then a space or Tab, to show only that kind.",
        accessibilityIdentifier: "palette-source-scopes");

    public static readonly SettingsItem ShowsCalculator = new(name: "showsCalculator", title: "Calculator",
        subtitle: "Answers arithmetic such as 24 * 7. Return copies the answer.", accessibilityIdentifier: "palette-source-calculator");

    public static readonly SettingsItem ShowsPasteAndGo = new(name: "showsPasteAndGo", title: "Paste and Go",
        subtitle: "Offers the address you copied when the palette opens.", accessibilityIdentifier: "palette-source-pasteAndGo");

    public static readonly SettingsItem PrefersSitesOverSearch = new(name: "prefersSitesOverSearch", title: "Sites before search",
        subtitle: "Type a space after a word to search it.", accessibilityIdentifier: "palette-prefers-sites");

    public static readonly SettingsItem CompletesInline = new(name: "completesInline", title: "Complete addresses inline",
        accessibilityIdentifier: "palette-completes-inline");

    public static readonly SettingsItem LearnsChoices = new(name: "learnsChoices", title: "Learn from my choices",
        accessibilityIdentifier: "palette-learns-choices");

    /// Forgets which results the person chose for what they typed, once they confirm.
    public static readonly SettingsItem ClearLearnedChoices = new(name: "clearLearnedChoices", title: "Clear Learned Choices…",
        accessibilityIdentifier: "palette-clear-learned");

    /// Every search provider by kind, each opened to its shortcuts and options
    /// and edited, and the ways to add one and restore the built-ins.
    public static readonly SettingsItem SearchProviders = new(name: "searchProviders", title: "Search providers");

    // Ad Blocking

    /// How much Crest blocks on every page in every Space: Off, Balanced or Strict.
    public static readonly SettingsItem ContentBlockingLevel = new(name: "contentBlockingLevel", title: "Blocking",
        accessibilityIdentifier: "ad-blocking-level");

    /// Restores the built-in filter lists to what the chosen blocking level turns on.
    public static readonly SettingsItem ResetContentBlockingLevel = new(name: "resetContentBlockingLevel",
        title: "Reset to Default");

    /// Built-in filter lists that block ads, trackers, badware and breakages.
    public static readonly SettingsItem AdsAndTrackersFilterLists = new(name: "adsAndTrackersFilterLists",
        title: "Ads and Trackers");

    /// Built-in regional filter lists by language.
    public static readonly SettingsItem RegionalFilterLists = new(name: "regionalFilterLists", title: "Regional");

    /// Built-in filter lists that hide cookie notices and other annoyances.
    public static readonly SettingsItem AnnoyancesFilterLists = new(name: "annoyancesFilterLists", title: "Annoyances");

    /// When the filter lists were last brought up to date, and the button that updates them now.
    public static readonly SettingsItem FilterListUpdates = new(name: "filterListUpdates", title: "Updated",
        accessibilityIdentifier: "ad-blocking-update-now");

    /// The filter lists the person subscribes to by address, and the field that adds another.
    public static readonly SettingsItem CustomFilterLists = new(name: "customFilterLists", title: "Your Lists");

    /// The person's own filter rules, one per line.
    public static readonly SettingsItem CustomFilters = new(name: "customFilters", title: "My Filters");

    /// The sites where Crest blocks nothing, each with a way to block on it again.
    public static readonly SettingsItem BlockingSites = new(name: "blockingSites", title: "Sites with Blocking Off");

    // Shortcuts

    /// Search, reset and grouped key recorders for every keyboard command.
    public static readonly SettingsItem Shortcuts = new(name: "shortcuts", title: "Shortcuts");

    // Feature Flags

    /// What a page in a tab out of sight keeps doing, as WebKit schedules it.
    public static readonly SettingsItem BackgroundTabActivity = new(name: "backgroundTabActivity",
        title: "Background tab activity",
        subtitle: "Throttle keeps background tabs working and uses more power. Applies to new tabs.",
        accessibilityIdentifier: "webkit-performance-background-tab-activity");

    /// Whether WebKit pages may draw faster than 60 frames a second.
    public static readonly SettingsItem AllowsHighFrameRate = new(name: "allowsHighFrameRate", title: "Allow 120 FPS",
        accessibilityIdentifier: "webkit-performance-allow-120-fps");

    /// The default engine's runtime feature flags list or embedded flags page.
    public static readonly SettingsItem EngineFeatureFlags = new(name: "engineFeatureFlags", title: "Feature Flags");

    public static IReadOnlyList<SettingsItem> All { get; } = [
        DefaultBrowser, StartupBehavior, StartsOnNewTab, DefaultSpace, AllowsFloatingSidebar, OffersTranslation,
        AutomaticallyTranslates, TranslationLanguages, ChecksSpelling, PictureInPicturePreview, ShowsPictureInPictureBorder,
        UsesSquarePictureInPictureCorners, AutomaticallyEntersPictureInPicture, FloatsVideoOnAppSwitch, FloatsVideoOnDesktopSwitch,
        FloatsMutedVideo, RedocksVideoOnFocus, AutomaticallyShowsDeveloperToolbar, ConfirmsQuit, FocusesNewTabs, FollowsMovedTabs,
        NewTabPosition, NewTabsJoinFolder, PinnedTabClose, SavedTabClose, UnloadedSavedTabsStay, SavedTabFaviconReturnsToSavedUrl,
        SplitFocusFollowsMouse, ShowsRecentTabs, TabTidying, SidebarWidgets, ExternalLinkDestination, ExternalLinkSpace,
        QuickWindowArchivePolicy, RemembersSpaceBySite, OpensPeekAutomatically, PeekModifier, DragsLinksToPeek, DimsPageBehindPeek,
        PeekSize, PeekOpenLength, TestPeek, LinkRoutes, AppIdentity, SoftwareUpdates, ReleaseNotes, ShareFeedback, ReportIssue,
        ViewRoadmap, RerunOnboarding, ReviewAndCustomizeSetup, ImportFromAnotherBrowser, FeatureFlags, DataPortability,
        DefaultSearch, PrivateSearch, SearchSuggestions, TabToSearchProviders,
        SpaceToSearchProviders, ResultsLayout, ShowsTopHit, PrefersOpenTabs, ShowsMatchReasons, PaletteSections, ResetPaletteSectionOrder,
        ShowsSettingsPages, ShowsScopeFilters, ShowsCalculator, ShowsPasteAndGo, PrefersSitesOverSearch, CompletesInline, LearnsChoices,
        ClearLearnedChoices, SearchProviders,
        ContentBlockingLevel, ResetContentBlockingLevel, AdsAndTrackersFilterLists, RegionalFilterLists, AnnoyancesFilterLists,
        FilterListUpdates, CustomFilterLists, CustomFilters, BlockingSites, Shortcuts, BackgroundTabActivity, AllowsHighFrameRate,
        EngineFeatureFlags
    ];

    #endregion

    #region Variables

    public string Name { get; }

    /// What the row is called.
    [Localized]
    public string Title { get; }

    /// The line under the row's title, where it has one.
    [Localized]
    public string? Subtitle { get; }

    /// The accessibility identifier the Mac's control for the row ships with,
    /// or null where it has none.
    public string? AccessibilityIdentifier { get; }

    /// The row's title.
    internal SettingsText TitleText => new SettingsItemTitleText(this);

    /// The row's subtitle, or null where it has none.
    internal SettingsText? SubtitleText => Subtitle is null ? null : new SettingsItemSubtitleText(this);

    #endregion

    #region Constructors

    private SettingsItem(string name, string title, string? subtitle = null, string? accessibilityIdentifier = null) {
        Name = name;
        Title = title;
        Subtitle = subtitle;
        AccessibilityIdentifier = accessibilityIdentifier;
    }

    #endregion

    #region Actions - Lookup

    public static SettingsItem? Named(string? name) => All.FirstOrDefault(item => item.Name == name);

    #endregion
}
