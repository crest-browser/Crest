namespace CrestCore.Contracts;

/// The device class a rule answers for: desktop is the Mac, mobile is iPhone
/// and iPad, and windows is a Windows PC. A platform carries every budget that
/// differs by device, so a rule asks the platform rather than naming one.
/// `All` is append-only, since a platform travels as its index.
public sealed class DevicePlatform {
    #region Static Variables

    /// The Mac gives back one page under warning pressure and half of the
    /// eligible pages, at least one, under critical pressure. A page on screen
    /// is never taken. A manual setup left unfinished starts over at the next
    /// launch, setup asks which look its Spaces wear, and it imports from the
    /// browsers installed on it. First-run setup opens in a window of its own
    /// before any browser window. Agents the person runs on the Mac may use it.
    public static readonly DevicePlatform Desktop = new(name: "desktop", warningReleaseLimit: _ => 1,
        criticalReleaseLimit: eligible => Math.Max(1, (eligible + 1) / 2), keepsSetupDraft: false, choosesLook: true,
        importsBrowsers: true,
        sharesPagesAcrossWindows: true,
        forcesSetup: environment => environment.ForcesOnboardingWelcome || environment.ForcesDesktopSetup,
        setupHoldsFirstWindow: true, setupShowsOverWindow: false, showcaseOpensStartPage: false, offersAgents: true, filterConditions: [],
        engineConditions: ["env_chromium", "ext_ublock"],
        downloadDestinations: [DownloadDestination.Open, DownloadDestination.RevealInFinder],
        primaryDownloadDestination: DownloadDestination.RevealInFinder,
        byteSizeStyle: ByteSizeStyle.Decimal,
        supportsBlankWindows: true,
        supportsQuickWindows: true,
        supportsSystemShare: true,
        supportsTabSharing: true,
        supportsTabTidying: true,
        supportsMultipleWindows: true,
        supportsSplitView: true,
        offersSplitInSiteControls: true,
        supportsMenuBar: true,
        supportsMenuSelectionActions: false,
        supportsCompactHeaderActions: false,
        supportsDeveloperTools: true,
        supportsDeveloperToolbar: true,
        supportsPageCapture: true,
        supportsHardReload: true,
        supportsMultipleEngines: true,
        supportsHomeScreenShortcuts: false,
        supportsCollapsibleToolbar: false,
        supportsPrivateWindows: true,
        supportsLocalFiles: true,
        supportsElementBlocking: true,
        supportsPdfExport: true,
        supportsWebArchiveExport: true,
        supportsPrinting: true,
        supportsPageQrCode: true,
        supportsExtensionPopupCycling: true,
        supportsExtensionSidePanels: true,
        supportsShortcutCustomization: true,
        supportsCloudSync: true,
        supportsAutofill: true,
        supportsFeatureFlags: true,
        listsSpacesInSettings: true,
        supportsStartingOnNewTab: false,
        supportsCompactFloatingSidebar: false,
        supportsPageTranslation: true,
        supportsSpellChecking: true,
        supportsPictureInPictureWindow: true,
        supportsQuitConfirmation: true,
        supportsSeparatePinnedTabClose: true,
        supportsFaviconReturnToSavedUrl: true,
        supportsSplitFocusFollowingPointer: true,
        supportsRecentTabSwitcher: true,
        supportsSidebarWidgets: true,
        supportsDraggingLinksToPeek: true,
        supportsDimmingBehindPeek: true,
        supportsSizingPeek: true,
        supportsSamplePeek: true,
        hasCommandKey: true,
        supportsSoftwareUpdates: true,
        supportsReleaseNotes: true,
        supportsManualSetupEntry: true,
        supportsDataPortability: true,
        supportsPasteAndGo: true,
        supportsEditingSearchProviders: true,
        offersQuickWindowPaletteOpening: true,
        offersSplitPaletteOpening: true,
        supportsPagePerformanceSettings: true,
        drawsLookAndFeelPreview: true,
        offersDesktopWindowChoices: true,
        revealsSidebarOnSpaceShortcut: true,
        drawsSurfaceMaterial: true,
        shapesSidebarCorners: true,
        drawsTabColorTreatments: true,
        drawsTabStatusStyles: true,
        stylesAddressField: true,
        offersCopyUrlButton: true,
        stylesFoldersAndGroups: true,
        holdsToPreviewTabs: false,
        changesAppIcon: true,
        startsPagesAtDefaultZoom: true,
        keepsSplitProportions: false,
        publishesSiteControlDocuments: false,
        signInScope: KeptSignInScope,
        downloadMarking: PromptLabel.MacQuarantine,
        refusesStrandedPagePrompts: false,
        answersPromptsOnlyThroughWindows: false,
        requiresDownloadDestinationFilename: false,
        answersDownloadDestinationsAcrossSpaces: false,
        requiresOwningWindowToCancelPromptedDownloads: false,
        keepsEndedExtensionReviews: false,
        listsExtensionReviewsAcrossSpaces: false,
        describesPermissionDismissal: false,
        showsFullPermissionOrigins: false,
        asksWhereToSaveDownloads: true,
        choosesSpaceDownloadFolder: true,
        listsSystemPermissions: true,
        resetsUpdateChannelWhenRepackaged: true,
        refusesOlderDisplayedUpdate: true,
        defaultBrowserRequest: DefaultBrowserRequest.Direct,
        usesOptionKey: true,
        usesTouchGuide: false,
        dragsSplitCards: true,
        honorsOneTimePermissionDenials: false,
        prioritizesWaitingExtensionReviews: false,
        protectsEndedExtensionReviewSpaces: false);

    /// iPhone and iPad hold on under warning pressure and give back one page
    /// under critical pressure. Beyond that the system reclaims WebKit's page
    /// processes itself, as it does for every app's pages, and a reclaimed
    /// page comes back through crash recovery when it is shown. An unfinished manual setup
    /// waits for the next launch, since the system may end the app while it is
    /// in the background. Setup asks which look its Spaces wear. First-run
    /// setup covers the browser, which opens beneath it as the person chose. No
    /// agent uses it.
    public static readonly DevicePlatform Mobile = new(name: "mobile", warningReleaseLimit: _ => 0,
        criticalReleaseLimit: _ => 1, keepsSetupDraft: true, choosesLook: true, importsBrowsers: false,
        sharesPagesAcrossWindows: false,
        forcesSetup: environment => environment.ForcesOnboardingWelcome || environment.ForcesMobileSetup,
        setupHoldsFirstWindow: false, setupShowsOverWindow: false, showcaseOpensStartPage: true, offersAgents: false, filterConditions: ["env_mobile"],
        engineConditions: ["env_safari", "ext_ublock"],
        downloadDestinations: [DownloadDestination.QuickLook, DownloadDestination.Share, DownloadDestination.Files],
        primaryDownloadDestination: DownloadDestination.QuickLook,
        byteSizeStyle: ByteSizeStyle.Decimal,
        supportsBlankWindows: false,
        supportsQuickWindows: true,
        supportsSystemShare: true,
        supportsTabSharing: false,
        supportsTabTidying: true,
        supportsMultipleWindows: true,
        supportsSplitView: true,
        offersSplitInSiteControls: false,
        supportsMenuBar: false,
        supportsMenuSelectionActions: false,
        supportsCompactHeaderActions: true,
        supportsDeveloperTools: false,
        supportsDeveloperToolbar: false,
        supportsPageCapture: false,
        supportsHardReload: false,
        supportsMultipleEngines: false,
        supportsHomeScreenShortcuts: true,
        supportsCollapsibleToolbar: true,
        supportsPrivateWindows: true,
        supportsLocalFiles: true,
        supportsElementBlocking: true,
        supportsPdfExport: true,
        supportsWebArchiveExport: true,
        supportsPrinting: true,
        supportsPageQrCode: true,
        supportsExtensionPopupCycling: true,
        supportsExtensionSidePanels: true,
        supportsShortcutCustomization: false,
        supportsCloudSync: true,
        supportsAutofill: true,
        supportsFeatureFlags: false,
        listsSpacesInSettings: false,
        supportsStartingOnNewTab: true,
        supportsCompactFloatingSidebar: true,
        supportsPageTranslation: true,
        supportsSpellChecking: false,
        supportsPictureInPictureWindow: false,
        supportsQuitConfirmation: false,
        supportsSeparatePinnedTabClose: true,
        supportsFaviconReturnToSavedUrl: false,
        supportsSplitFocusFollowingPointer: false,
        supportsRecentTabSwitcher: false,
        supportsSidebarWidgets: true,
        supportsDraggingLinksToPeek: false,
        supportsDimmingBehindPeek: false,
        supportsSizingPeek: false,
        supportsSamplePeek: false,
        hasCommandKey: true,
        supportsSoftwareUpdates: false,
        supportsReleaseNotes: true,
        supportsManualSetupEntry: false,
        supportsDataPortability: true,
        supportsPasteAndGo: false,
        supportsEditingSearchProviders: true,
        offersQuickWindowPaletteOpening: false,
        offersSplitPaletteOpening: false,
        supportsPagePerformanceSettings: false,
        drawsLookAndFeelPreview: true,
        offersDesktopWindowChoices: false,
        revealsSidebarOnSpaceShortcut: false,
        drawsSurfaceMaterial: true,
        shapesSidebarCorners: true,
        drawsTabColorTreatments: true,
        drawsTabStatusStyles: true,
        stylesAddressField: true,
        offersCopyUrlButton: false,
        stylesFoldersAndGroups: true,
        holdsToPreviewTabs: true,
        changesAppIcon: true,
        startsPagesAtDefaultZoom: true,
        keepsSplitProportions: false,
        publishesSiteControlDocuments: false,
        signInScope: KeptSignInScope,
        downloadMarking: null,
        refusesStrandedPagePrompts: false,
        answersPromptsOnlyThroughWindows: false,
        requiresDownloadDestinationFilename: false,
        answersDownloadDestinationsAcrossSpaces: false,
        requiresOwningWindowToCancelPromptedDownloads: false,
        keepsEndedExtensionReviews: false,
        listsExtensionReviewsAcrossSpaces: false,
        describesPermissionDismissal: false,
        showsFullPermissionOrigins: false,
        asksWhereToSaveDownloads: false,
        choosesSpaceDownloadFolder: true,
        listsSystemPermissions: false,
        resetsUpdateChannelWhenRepackaged: false,
        refusesOlderDisplayedUpdate: false,
        defaultBrowserRequest: DefaultBrowserRequest.SystemSettings,
        usesOptionKey: true,
        usesTouchGuide: true,
        dragsSplitCards: false,
        honorsOneTimePermissionDenials: false,
        prioritizesWaitingExtensionReviews: false,
        protectsEndedExtensionReviewSpaces: false);

    /// A Windows PC runs Crest's Chromium as the Mac does, so it gives back
    /// pages under pressure as the Mac does and its windows share one set of
    /// pages. First-run setup opens before any browser window, as on the Mac.
    /// Setup doesn't offer to import other browsers yet, since reading their
    /// profiles is the Mac's alone so far, and no agent uses it.
    public static readonly DevicePlatform Windows = new(name: "windows", warningReleaseLimit: _ => 1,
        criticalReleaseLimit: eligible => Math.Max(1, (eligible + 1) / 2), keepsSetupDraft: false, choosesLook: true,
        importsBrowsers: false,
        sharesPagesAcrossWindows: true,
        forcesSetup: environment => environment.ForcesOnboardingWelcome || environment.ForcesDesktopSetup,
        setupHoldsFirstWindow: true, setupShowsOverWindow: true, showcaseOpensStartPage: false, offersAgents: false, filterConditions: [],
        engineConditions: ["env_chromium", "ext_ublock"],
        downloadDestinations: [DownloadDestination.Open, DownloadDestination.RevealInExplorer],
        primaryDownloadDestination: DownloadDestination.Open,
        byteSizeStyle: ByteSizeStyle.Binary,
        supportsBlankWindows: false,
        supportsQuickWindows: false,
        supportsSystemShare: false,
        supportsTabSharing: false,
        supportsTabTidying: false,
        supportsMultipleWindows: true,
        supportsSplitView: true,
        offersSplitInSiteControls: true,
        supportsMenuBar: false,
        supportsMenuSelectionActions: true,
        supportsCompactHeaderActions: false,
        supportsDeveloperTools: true,
        supportsDeveloperToolbar: false,
        supportsPageCapture: false,
        supportsHardReload: true,
        supportsMultipleEngines: false,
        supportsHomeScreenShortcuts: false,
        supportsCollapsibleToolbar: false,
        supportsPrivateWindows: false,
        supportsLocalFiles: false,
        supportsElementBlocking: false,
        supportsPdfExport: false,
        supportsWebArchiveExport: false,
        supportsPrinting: false,
        supportsPageQrCode: false,
        supportsExtensionPopupCycling: false,
        supportsExtensionSidePanels: false,
        supportsShortcutCustomization: true,
        supportsCloudSync: false,
        supportsAutofill: false,
        supportsFeatureFlags: true,
        listsSpacesInSettings: true,
        supportsStartingOnNewTab: false,
        supportsCompactFloatingSidebar: false,
        supportsPageTranslation: false,
        supportsSpellChecking: false,
        supportsPictureInPictureWindow: false,
        supportsQuitConfirmation: false,
        supportsSeparatePinnedTabClose: true,
        supportsFaviconReturnToSavedUrl: true,
        supportsSplitFocusFollowingPointer: true,
        supportsRecentTabSwitcher: true,
        supportsSidebarWidgets: false,
        supportsDraggingLinksToPeek: false,
        supportsDimmingBehindPeek: true,
        supportsSizingPeek: true,
        supportsSamplePeek: true,
        hasCommandKey: false,
        supportsSoftwareUpdates: true,
        supportsReleaseNotes: false,
        supportsManualSetupEntry: true,
        supportsDataPortability: false,
        supportsPasteAndGo: false,
        supportsEditingSearchProviders: false,
        offersQuickWindowPaletteOpening: false,
        offersSplitPaletteOpening: true,
        supportsPagePerformanceSettings: false,
        drawsLookAndFeelPreview: false,
        offersDesktopWindowChoices: true,
        revealsSidebarOnSpaceShortcut: false,
        drawsSurfaceMaterial: false,
        shapesSidebarCorners: false,
        drawsTabColorTreatments: false,
        drawsTabStatusStyles: false,
        stylesAddressField: false,
        offersCopyUrlButton: false,
        stylesFoldersAndGroups: false,
        holdsToPreviewTabs: false,
        changesAppIcon: false,
        startsPagesAtDefaultZoom: false,
        keepsSplitProportions: true,
        publishesSiteControlDocuments: true,
        signInScope: _ => PromptLabel.SignInScope,
        downloadMarking: PromptLabel.WindowsMarking,
        refusesStrandedPagePrompts: true,
        answersPromptsOnlyThroughWindows: true,
        requiresDownloadDestinationFilename: true,
        answersDownloadDestinationsAcrossSpaces: true,
        requiresOwningWindowToCancelPromptedDownloads: true,
        keepsEndedExtensionReviews: true,
        listsExtensionReviewsAcrossSpaces: true,
        describesPermissionDismissal: true,
        showsFullPermissionOrigins: true,
        asksWhereToSaveDownloads: false,
        choosesSpaceDownloadFolder: false,
        listsSystemPermissions: false,
        resetsUpdateChannelWhenRepackaged: true,
        refusesOlderDisplayedUpdate: true,
        defaultBrowserRequest: DefaultBrowserRequest.SystemSettings,
        usesOptionKey: false,
        usesTouchGuide: false,
        dragsSplitCards: false,
        honorsOneTimePermissionDenials: true,
        prioritizesWaitingExtensionReviews: true,
        protectsEndedExtensionReviewSpaces: true);

    public static IReadOnlyList<DevicePlatform> All { get; } = [Desktop, Mobile, Windows];

    #endregion

    #region Variables

    public string Name { get; }

    /// Whether the device store keeps an unfinished manual setup for the next
    /// launch.
    public bool KeepsSetupDraft { get; }

    /// Whether setup asks which look the Spaces it makes wear, on its way
    /// from the welcome. The core's own rule, which no platform reads.
    internal bool ChoosesLook { get; }

    /// Whether setup offers to import from other browsers installed here.
    /// Where it does not, setup goes from the welcome to setting up Spaces by
    /// hand.
    public bool ImportsBrowsers { get; }

    /// Whether the windows over one workspace share one set of pages, as the
    /// Mac's do; each iPad scene keeps pages of its own. The core's own rule,
    /// which no platform reads.
    internal bool SharesPagesAcrossWindows { get; }

    /// Whether the UI rechecks a Site Controls action against the published document.
    internal bool PublishesSiteControlDocuments { get; }

    /// Whether first-run setup holds the launch's first browser window back
    /// until it finishes, as the Mac's does, so that window opens on the tab
    /// the person left rather than their startup choice. The core's own rule,
    /// which no platform reads.
    internal bool SetupHoldsFirstWindow { get; }

    /// Whether setup opened from the app shows over the window it was opened
    /// from, as the Windows interface draws it, rather than in a window or
    /// cover of its own, so its welcome offers Cancel for a rerun. The core's
    /// own rule, which no platform reads.
    internal bool SetupShowsOverWindow { get; }

    /// Whether a launch that presents the showcase always opens on the Start
    /// Page, as the mobile showcase does, rather than where the launch would.
    /// The core's own rule, which no platform reads.
    internal bool ShowcaseOpensStartPage { get; }

    /// Whether agents the person runs on the device, such as coding agents,
    /// may use Crest. The core's own rule, which no platform reads.
    internal bool OffersAgents { get; }

    /// The `!#if` tokens that hold on this platform in the filter lists the
    /// core prepares, beside its engine's own. The core's own rule, which no
    /// platform reads.
    internal IReadOnlyList<string> FilterConditions { get; }

    /// The `!#if` tokens that hold for the filter the core checks requests and
    /// documents against: Chromium's where Chromium checks each request
    /// itself, WebKit's on iPhone and iPad. The core's own rule.
    internal IReadOnlyList<string> EngineConditions { get; }

    /// The destinations a finished download's menu offers on this platform, in order.
    public IReadOnlyList<DownloadDestination> DownloadDestinations { get; }

    /// Where clicking a finished download's row goes on this platform.
    public DownloadDestination PrimaryDownloadDestination { get; }

    /// The byte-size unit convention this platform uses for file sizes
    /// (decimal on Apple platforms, binary on Windows). The core's own rule.
    internal ByteSizeStyle ByteSizeStyle { get; }

    /// Whether the platform opens temporary blank windows.
    public bool SupportsBlankWindows { get; }

    /// Whether the platform opens floating Quick Windows.
    public bool SupportsQuickWindows { get; }

    /// Whether the platform offers the system share sheet for pages.
    public bool SupportsSystemShare { get; }

    /// Whether the platform offers live tab sharing.
    public bool SupportsTabSharing { get; }

    /// Whether the platform offers on-device tab tidying.
    public bool SupportsTabTidying { get; }

    /// Whether the platform opens more than one browser window at a time.
    public bool SupportsMultipleWindows { get; }

    /// Whether the platform offers side-by-side Split View controls.
    public bool SupportsSplitView { get; }

    /// Whether Site Controls offer Split With Next Tab.
    public bool OffersSplitInSiteControls { get; }

    /// Whether the platform has an application menu bar.
    public bool SupportsMenuBar { get; }

    /// Whether context menus include explicit sidebar multi-selection actions.
    public bool SupportsMenuSelectionActions { get; }

    /// Whether the Space header menu carries compact actions such as New
    /// Window, Close Private Tabs, and Settings.
    public bool SupportsCompactHeaderActions { get; }

    /// Whether the platform offers web inspector and developer-mode controls.
    public bool SupportsDeveloperTools { get; }

    /// Whether the platform offers the responsive-viewport developer toolbar.
    public bool SupportsDeveloperToolbar { get; }

    /// Whether the platform offers viewport region capture controls.
    public bool SupportsPageCapture { get; }

    /// Whether Site Controls offer Reload (Ignore Cache).
    public bool SupportsHardReload { get; }

    /// Whether the platform can host pages on more than one browsing engine.
    public bool SupportsMultipleEngines { get; }

    /// Whether the platform offers Add to Home Screen for web pages.
    public bool SupportsHomeScreenShortcuts { get; }

    /// Whether the platform offers a collapsible compact page toolbar.
    public bool SupportsCollapsibleToolbar { get; }

    /// Whether the platform opens private browsing windows.
    public bool SupportsPrivateWindows { get; }

    /// Whether the platform opens local files in tabs through a file picker.
    public bool SupportsLocalFiles { get; }

    /// Whether the platform offers an interactive element-blocking picker on pages.
    public bool SupportsElementBlocking { get; }

    /// Whether the platform exports pages as PDF documents.
    public bool SupportsPdfExport { get; }

    /// Whether the platform saves pages as Web Archives.
    public bool SupportsWebArchiveExport { get; }

    /// Whether the platform opens a print sheet for pages.
    public bool SupportsPrinting { get; }

    /// Whether the platform shows a QR code for the active page's address.
    public bool SupportsPageQrCode { get; }

    /// Whether the platform cycles through toolbar extension popups.
    public bool SupportsExtensionPopupCycling { get; }

    /// Whether the platform hosts extension side panels in a window.
    public bool SupportsExtensionSidePanels { get; }

    /// Whether a person can rebind keyboard shortcuts on the platform, in Settings.
    public bool SupportsShortcutCustomization { get; }

    /// Whether the platform syncs browsing data through iCloud.
    public bool SupportsCloudSync { get; }

    /// Whether the platform offers Crest's passwords, passkeys, addresses, and
    /// payment cards autofill.
    public bool SupportsAutofill { get; }

    /// Whether the platform hosts an engine feature-flags settings page.
    public bool SupportsFeatureFlags { get; }

    /// Whether Settings lists each Space in its sidebar between the leading
    /// and trailing destination groups and opens a Space on tabbed pages,
    /// rather than listing Spaces and Extensions as rows in one destination list.
    public bool ListsSpacesInSettings { get; }

    /// Whether a person chooses between a launch opening on a new tab in the
    /// default Space and on the Start Page, which is a phone's tab viewer,
    /// rather than between the Start Page and the tab that was active when
    /// Crest last quit. The core's own rule, which no platform reads.
    internal bool SupportsStartingOnNewTab { get; }

    /// Whether a narrow window may float its sidebar over the page instead of
    /// showing the full-screen tab viewer. The core's own rule, which no
    /// platform reads.
    internal bool SupportsCompactFloatingSidebar { get; }

    /// Whether the platform translates whole pages through the system's own
    /// translation, with rules for each language. The core's own rule, which
    /// no platform reads.
    internal bool SupportsPageTranslation { get; }

    /// Whether Crest checks spelling as a person types in pages, by their
    /// choice. The core's own rule, which no platform reads.
    internal bool SupportsSpellChecking { get; }

    /// Whether Crest floats a playing video in a picture-in-picture window of
    /// its own, which wears the window border and opens when the person
    /// leaves the video's tab, the app or Crest's desktop. The core's own
    /// rule, which no platform reads.
    internal bool SupportsPictureInPictureWindow { get; }

    /// Whether quitting from the keyboard or the Quit menu item can ask first.
    /// The core's own rule, which no platform reads.
    internal bool SupportsQuitConfirmation { get; }

    /// Whether a person chooses where a closed pinned tab opens apart from a
    /// closed saved tab. The core's own rule, which no platform reads.
    internal bool SupportsSeparatePinnedTabClose { get; }

    /// Whether clicking a saved tab's favicon can return it to its saved URL.
    /// The core's own rule, which no platform reads.
    internal bool SupportsFaviconReturnToSavedUrl { get; }

    /// Whether the page of a Split View the pointer moves over can take the
    /// focus. The core's own rule, which no platform reads.
    internal bool SupportsSplitFocusFollowingPointer { get; }

    /// Whether holding a Most Recent Tab shortcut can show the recent tabs to
    /// switch between. The core's own rule, which no platform reads.
    internal bool SupportsRecentTabSwitcher { get; }

    /// Whether the sidebar shows widgets, such as Now Playing, that a person
    /// turns on or off. The core's own rule, which no platform reads.
    internal bool SupportsSidebarWidgets { get; }

    /// Whether dragging a link out of a page can open it in Peek, which a
    /// person turns on or off. A pointer gesture the Mac alone has built. The
    /// core's own rule, which no platform reads.
    internal bool SupportsDraggingLinksToPeek { get; }

    /// Whether a person chooses if the page behind Peek is dimmed, where Peek
    /// floats over a page it lets show around it. The core's own rule, which
    /// no platform reads.
    internal bool SupportsDimmingBehindPeek { get; }

    /// Whether a person chooses how much of the room beside the sidebar Peek
    /// takes, where it floats in that room rather than filling the screen.
    /// The core's own rule, which no platform reads.
    internal bool SupportsSizingPeek { get; }

    /// Whether Settings can float a sample Peek over itself, where Settings is
    /// a tab a Peek can open over, so a person can try the Peek they chose.
    /// The core's own rule, which no platform reads.
    internal bool SupportsSamplePeek { get; }

    /// Whether the keyboard's modifier keys are Command and Option, which
    /// Settings writes with their symbols, as the Mac's and an iPad's
    /// keyboards have them; elsewhere they are Ctrl and Alt. The core's own
    /// rule, which no platform reads.
    internal bool HasCommandKey { get; }

    /// Whether Crest checks for and installs its own updates on this platform,
    /// as the Mac and Windows do; on iPhone and iPad, the App Store and
    /// TestFlight deliver updates. The core's own rule, which no platform reads.
    internal bool SupportsSoftwareUpdates { get; }

    /// Whether About links to this build's release notes on Crest's site,
    /// where the platform ships a release-notes channel. The core's own rule,
    /// which no platform reads.
    internal bool SupportsReleaseNotes { get; }

    /// Whether Advanced Settings offers opening setup directly on Spaces
    /// review and customization alongside rerunning onboarding from the start.
    /// The core's own rule, which no platform reads.
    internal bool SupportsManualSetupEntry { get; }

    /// Whether Advanced Settings offers importing and exporting browser data
    /// and bookmarks files. The core's own rule, which no platform reads.
    internal bool SupportsDataPortability { get; }

    /// Whether the palette offers the address a person copied when it opens,
    /// which a person turns on or off, where the platform reads its
    /// pasteboard as the palette opens. The core's own rule, which no
    /// platform reads.
    internal bool SupportsPasteAndGo { get; }

    /// Whether Settings lists every search provider, each opened to its
    /// shortcuts and options and edited, with the ways to add one and to
    /// restore the built-ins. The core's own rule, which no platform reads.
    internal bool SupportsEditingSearchProviders { get; }

    /// The Mac offers Quick Window in BrowserRootCommandPaletteLayer.swift:44.
    /// Mobile has only here and tabs in MobileBrowserCommandPaletteLayer.swift:42.
    /// Windows offers only tab and split alternates in palette-model.ts:220–224.
    internal bool OffersQuickWindowPaletteOpening { get; }

    /// The Mac offers Split View in BrowserRootCommandPaletteLayer.swift:44.
    /// Mobile has only here and tabs in MobileBrowserCommandPaletteLayer.swift:42.
    /// Windows offers split with a source tab in palette-model.ts:223.
    internal bool OffersSplitPaletteOpening { get; }

    /// Whether Feature Flags offers the WebKit performance settings (background
    /// tab activity and Allow 120 FPS) above the engine's flag list, as the Mac
    /// does when WebKit is the default engine. The core's own rule, which no
    /// platform reads.
    internal bool SupportsPagePerformanceSettings { get; }

    /// Whether Appearance draws a preview of the window its choices change,
    /// where Settings has no live sidebar beside it to show them. The Mac pins
    /// one beside the form in BrowserLookAndFeelSettingsPane.swift:33, and
    /// iPhone and iPad show the same shared pane. Windows draws none: its
    /// Settings is a tab beside the window's live sidebar, and
    /// AppearancePane.svelte never drew a preview. The core's own rule, which
    /// no platform reads.
    internal bool DrawsLookAndFeelPreview { get; }

    /// Whether Appearance offers the window choices only the desktop has:
    /// light or dark, dimming Space colors in dark, and the hidden sidebar's
    /// hover area, delay, slide time and full-screen hover. The Mac adds them
    /// in CrestMac's BrowserPlatformAppearanceSettingsSection.swift:37-52;
    /// iPhone and iPad add only Space page motion in CrestMobile's
    /// BrowserPlatformAppearanceSettingsSection.swift:14-17. Windows reads
    /// each in WindowAppearance.svelte.ts:32-45 and SidebarSlot.svelte:259,
    /// 283 and 664. The core's own rule, which no platform reads.
    internal bool OffersDesktopWindowChoices { get; }

    /// Whether a shortcut that moves the window to another Space shows a
    /// hidden sidebar for a moment, as the Mac's does by choice
    /// (CrestMac's BrowserPlatformAppearanceSettingsSection.swift:116-124).
    /// iPhone and iPad have no hidden sidebar to show, and nothing on Windows
    /// reads the choice. The core's own rule, which no platform reads.
    internal bool RevealsSidebarOnSpaceShortcut { get; }

    /// Whether the sidebar is drawn on a material whose thickness and color
    /// the person chooses, as the Mac and iPhone and iPad draw it
    /// (BrowserWindowAppearanceGroup.swift:47-65). Windows draws no material
    /// and reads neither choice. The core's own rule, which no platform reads.
    internal bool DrawsSurfaceMaterial { get; }

    /// Whether the person chooses how round tabs, pins and the sidebar's
    /// other rows are, as on the Mac and iPhone and iPad
    /// (BrowserTabAppearanceGroup.swift:27-34). Windows draws its rows at one
    /// radius and never reads the choice. The core's own rule, which no
    /// platform reads.
    internal bool ShapesSidebarCorners { get; }

    /// Whether tabs and pins wear the color treatments the person chooses:
    /// borders, the selected tab's outline, pinned fill, the selected tab's
    /// glow and the hover tint, as on the Mac and iPhone and iPad
    /// (BrowserTabAppearanceGroup.swift:76-136). Windows reads none of them.
    /// The core's own rule, which no platform reads.
    internal bool DrawsTabColorTreatments { get; }

    /// Whether the person chooses how tabs show what their pages are doing,
    /// as a badge or in place of the icon, and whether sound shows bars, as
    /// on the Mac and iPhone and iPad (BrowserTabStatusAppearanceGroup.swift:
    /// 18-33). Windows reads neither. The core's own rule, which no platform
    /// reads.
    internal bool DrawsTabStatusStyles { get; }

    /// Whether the person styles the address field, its fill, border, how
    /// much of the address it shows and its outline while edited, and the
    /// palette's selected row in the Space's accent, as on the Mac and iPhone
    /// and iPad (BrowserAddressAppearanceGroup.swift:29-68). Windows reads
    /// none of them. The core's own rule, which no platform reads.
    internal bool StylesAddressField { get; }

    /// Whether the address field can offer a button that copies its address,
    /// which the Mac alone draws (BrowserAddressAppearanceGroup.swift:69-75,
    /// `#if os(macOS)`). The core's own rule, which no platform reads.
    internal bool OffersCopyUrlButton { get; }

    /// Whether the person chooses how folders and groups read: icon-only
    /// folders, tinted titles, highlights, tab counts and borders, as on the
    /// Mac and iPhone and iPad (BrowserFolderAppearanceGroup.swift:28-60,
    /// BrowserGroupAppearanceGroup.swift:18-43). Windows reads none of them.
    /// The core's own rule, which no platform reads.
    internal bool StylesFoldersAndGroups { get; }

    /// Whether a finger holding a sidebar row previews it as the pointer
    /// resting on it does, so Appearance names the group Previews rather than
    /// Preview hover: iPhone and iPad host previews on hover and hold
    /// (MobileBrowserSettingsView.swift:41), the Mac on hover alone
    /// (BrowserSettingsView.swift:67), and Windows on hover alone
    /// (TabPreview.svelte:56-65). The core's own rule, which no platform reads.
    internal bool HoldsToPreviewTabs { get; }

    /// Whether the person chooses the app's icon from Crest's and the houses',
    /// as the Mac does for the Dock (CrestMac's
    /// BrowserPlatformAppIconSettingsSection.swift:13-27) and iPhone and iPad
    /// for the Home Screen (CrestMobile's BrowserPlatformAppIconSettingsSection
    /// .swift). Windows has no icon to change. The core's own rule, which no
    /// platform reads.
    internal bool ChangesAppIcon { get; }

    /// Whether every page starts at the zoom the person chose for this device,
    /// as on the Mac and iPhone and iPad
    /// (BrowserDefaultPageZoomSettingsSection.swift:24-43). Windows opens
    /// pages at the engine's own zoom: neither its shell nor its interface
    /// reads the default when a page opens. The core's own rule, which no
    /// platform reads.
    internal bool StartsPagesAtDefaultZoom { get; }

    /// Whether a Split View's resized columns keep their proportions when a
    /// column joins, leaves or moves; where false they return to equal widths,
    /// as the Mac and iPad draw them until they adopt the rule. The core's own
    /// rule, which no platform reads.
    internal bool KeepsSplitProportions { get; }

    /// Whether a Space's Browsing settings offer to ask where each download
    /// is saved, which the platform's download panel then asks: the Mac does
    /// (CrestMac's BrowserSpaceDownloadSettingsModel.swift:33-37). iPhone and
    /// iPad offer no such switch (MobileSpaceDownloadSettingsModel.swift:32
    /// passes none), and nothing on Windows reads the preference: neither its
    /// interface nor its shell reads `SpaceDownloadPreferences`, so Chromium
    /// saves where its own preference says. The core's own rule, which no
    /// platform reads.
    internal bool AsksWhereToSaveDownloads { get; }

    /// Whether a Space's Browsing settings show where its downloads land,
    /// with a way to choose another folder and to go back: the Mac does
    /// (CrestMac's BrowserSpaceDownloadSettingsModel.swift:38-42), and iPhone
    /// and iPad do with the Files picker (MobileSpaceDownloadSettingsModel
    /// .swift:31-39). Windows has no folder of a Space's own to show: nothing
    /// on Windows reads `SpaceDownloadPreferences`. The core's own rule,
    /// which no platform reads.
    internal bool ChoosesSpaceDownloadFolder { get; }

    /// Whether the Privacy page lists what the operating system lets Crest
    /// reach, each with the way to ask for it or open the system's settings,
    /// as the Mac's does (CrestMac's BrowserSystemPrivacySettingsPane.swift:11).
    /// iPhone and iPad show a Space's privacy there instead
    /// (BrowserSettingsDestinationRouter.swift:94-99), and Windows never drew
    /// such rows (PrivacyPane.svelte:20-33). The core's own rule, which no
    /// platform reads.
    internal bool ListsSystemPermissions { get; }

    /// Whether the updater forgets the channel the person chose when a build
    /// packaged for another channel replaces the one they chose it in, and
    /// follows the new build's channel, as the Mac's
    /// `BrowserSoftwareUpdateService.launchChannel` does
    /// (BrowserSoftwareUpdateService.swift:155-178). Windows follows the Mac;
    /// iPhone and iPad have no updater (`SupportsSoftwareUpdates`). The core's
    /// own rule, which no platform reads.
    internal bool ResetsUpdateChannelWhenRepackaged { get; }

    /// Whether the updater refuses a release whose shown version is not
    /// newer than the running one's, where both spell comparable versions,
    /// even when its build number is greater, as the Mac's
    /// `BrowserSoftwareUpdateUserDriver.isNewerThanRunning` refuses a stale
    /// offer (BrowserSoftwareUpdateUserDriver.swift:350-358). Windows follows
    /// the Mac; iPhone and iPad have no updater. The core's own rule, which no
    /// platform reads.
    internal bool RefusesOlderDisplayedUpdate { get; }

    /// How Crest asks to become the default browser here: the Mac asks the
    /// system directly (CrestMac's BrowserPlatformDefaultBrowserSystem.swift:6),
    /// iPhone and iPad open the system's Settings (CrestMobile's
    /// BrowserPlatformDefaultBrowserSystem.swift:12), and so does Windows,
    /// whose Default apps only the person may change (shell-transport.ts's
    /// `openDefaultApps`). The core's own rule, which no platform reads.
    internal DefaultBrowserRequest DefaultBrowserRequest { get; }

    /// Whether the platform's modifier key for Clear All is Option rather than
    /// Alt, so the Getting Started Clear lesson names Option on Apple platforms
    /// and Alt on Windows. The Mac names Option in
    /// `CrestShared/Features/GettingStarted/BrowserGettingStartedState.swift:120`
    /// and holds Option in
    /// `CrestShared/Features/Sidebar/Components/BrowserSidebarTabList/Components/BrowserCurrentTabsDivider.swift:5,45`;
    /// iPhone and iPad hardware keyboards carry Option (`DevicePlatform.cs:162`);
    /// Windows names Alt in `CrestDesktop/ui/app/src/guide/guide.ts:77` and holds
    /// Alt in `CrestDesktop/ui/app/src/shell/Sidebar/CurrentTabsDivider.svelte:25`.
    public bool UsesOptionKey { get; }

    /// Whether Getting Started presents its touch lessons and touch buttons
    /// rather than the pointer guide. The Mac presents the pointer guide in
    /// `CrestMac/Features/GettingStarted/BrowserGettingStartedView.swift:139-140`
    /// (`BrowserGettingStartedPracticeWindow.swift:14`, `supportsTouch: false`);
    /// iPhone and iPad present the touch guide in
    /// `CrestMobile/Features/GettingStarted/BrowserMobileGettingStartedView.swift:90,105-106`;
    /// Windows presents the pointer guide in
    /// `CrestDesktop/ui/app/src/guide/GettingStartedView.svelte:201-202`.
    public bool UsesTouchGuide { get; }

    /// Whether holding Shift+Command lets a person drag Split View cards to
    /// rearrange them, which the Split View practice card describes only where
    /// the platform implements it. The Mac installs its pointer monitor in
    /// `CrestMac/Features/SplitView/Components/BrowserSplitCardPointerMonitor.swift:4`
    /// and mentions it in
    /// `CrestMac/Features/GettingStarted/BrowserGettingStartedPracticeWindow.swift:144`;
    /// iPhone and iPad do not ship that monitor (`CrestMac/` only); Windows only
    /// drags column dividers (`CrestDesktop/ui/app/src/shell/PageColumns.svelte:239`)
    /// and omits the card-drag sentence (`CrestDesktop/ui/app/src/guide/PracticeWindow.svelte:163`).
    public bool DragsSplitCards { get; }

    /// The most pages pressure at each level may take back, from the number of
    /// eligible pages.
    private readonly IReadOnlyDictionary<MemoryPressureLevel, Func<int, int>> releaseLimits;

    /// Whether a launch environment forces first-run setup on this platform,
    /// whatever the device completed.
    private readonly Func<LaunchEnvironment, bool> forcesSetup;

    /// What a sign-in question says about whose sign-in it is, over a
    /// connection that is secure or not: on the Mac, iPhone and iPad, which
    /// keep sign-ins, whether Crest may save it; on Windows, which keeps
    /// none, only its Space. The core's own rule, which no platform reads.
    private readonly Func<bool, PromptLabel> signInScope;

    /// What the question whether to go on with a dangerous download says the
    /// system does with the finished file: macOS quarantines it, Windows marks
    /// it as from the internet, and iPhone and iPad say nothing. The core's
    /// own rule, which no platform reads.
    internal PromptLabel? DownloadMarking { get; }

    /// Whether a page's question that can no longer be answered where it was
    /// asked is refused: once its page moves to another window or Space, the
    /// engine still waiting hears the question's refusal; once the window it
    /// belongs to closes while its page lives on, the same; and once its
    /// engine's binding retires, it settles, since no engine waits. True on
    /// Windows, whose questions belong to the window and Space that show them
    /// (`WindowPromptQueue`). False on the Mac, iPhone and iPad, where a
    /// question follows its page wherever it lives and waits as it always has:
    /// `BrowserPage.dialogWindow` attaches it to the page's window wherever
    /// that is (`CrestMac/Infrastructure/Pages/BrowserPage+Prompts.swift:52-55`),
    /// and only the core's `PromptSettled` closes it
    /// (`CrestShared/Application/BrowserPrompts/BrowserPromptDismissal.swift:3-7`).
    /// The core's own rule, which no platform reads.
    internal bool RefusesStrandedPagePrompts { get; }

    /// Whether a question is answered only from the window that shows it,
    /// and an extension installs only through a review a window shows: an
    /// answer or a cancel that reaches the core bare, rather than inside
    /// `AnswerWindowPrompt` or as `CancelExtensionReview`, is refused, and so
    /// is `InstallExtension`, whose way in is `BeginExtensionReview`. True on
    /// Windows, whose interface answers what its window's `WindowPromptQueue`
    /// lists. False on the Mac, iPhone and iPad, which send the bare answers
    /// and installs: `AnswerScriptDialog`
    /// (`CrestMac/Infrastructure/Pages/BrowserPage+Prompts.swift:23`),
    /// `AnswerAuthentication` and `AnswerPermission`
    /// (`CrestShared/Infrastructure/Pages/PlatformPage+Prompts.swift:13,21,40-41`),
    /// `AnswerDownloadApproval` (`CrestShared/Infrastructure/Downloads/DownloadPrompts.swift:101`),
    /// `AnswerDownloadDestination`
    /// (`CrestShared/Infrastructure/Downloads/BrowserDownloadDestinationChosen.swift:15`),
    /// and `InstallExtension`, `AnswerExtensionInstall` and `CancelExtensionInstall`
    /// (`CrestEngines/Chromium/Apple/Extensions/ChromiumExtensionStore.swift:592,637,682,695`).
    /// The core's own rule, which no platform reads.
    internal bool AnswersPromptsOnlyThroughWindows { get; }

    /// Whether a non-null download destination must end in a filename.
    /// True on Windows, where the shell answers with a path from its Save
    /// chooser or a free path in Downloads. The Apple apps keep their
    /// existing path handling. The core's own rule, which no platform reads.
    internal bool RequiresDownloadDestinationFilename { get; }

    /// Whether the window that owns a download destination question may
    /// answer it after showing another Space, while the download's Space
    /// remains accessible. True on Windows, where the shell's chooser can
    /// return after a Space change. The core's own rule, which no platform reads.
    internal bool AnswersDownloadDestinationsAcrossSpaces { get; }

    /// Whether cancelling a download with a waiting question requires its
    /// owning window. True on Windows, where download rows send choices in
    /// their window's command context. The Apple apps also cancel with a
    /// bare intent. The core's own rule, which no platform reads.
    internal bool RequiresOwningWindowToCancelPromptedDownloads { get; }

    /// Keeps an ended install available for the reviewing window to acknowledge.
    /// True on Windows, which reads the core's prompt queue. False on the Apple
    /// platforms, whose own presenters handle this. The core's own rule.
    internal bool KeepsEndedExtensionReviews { get; }

    /// Lists installs for the reviewing window across its Spaces, including their consent.
    /// True on Windows, which reads the core's prompt queue. False on the Apple
    /// platforms, whose own presenters handle this. The core's own rule.
    internal bool ListsExtensionReviewsAcrossSpaces { get; }

    /// Describes the denial that closes a waiting permission and marks Allow as prominent.
    /// True on Windows, which reads the core's prompt queue. False on the Apple
    /// platforms, whose own presenters handle this. The core's own rule.
    internal bool DescribesPermissionDismissal { get; }

    /// Whether the waiting permission shows the whole, cleaned origin within
    /// SiteOrigin's bounds. True on Windows, whose panel wraps the address.
    /// Apple presentations keep their own formatting. The core's own rule.
    internal bool ShowsFullPermissionOrigins { get; }

    /// Keeps an unremembered denial one-time even if a persistent block was
    /// saved while the request waited. True on Windows, which uses a one-time
    /// denial to dismiss its request. The core's own rule.
    internal bool HonorsOneTimePermissionDenials { get; }

    /// Lists a review waiting on consent ahead of older reviews. True on
    /// Windows, whose presenter shows the first review the queue lists.
    internal bool PrioritizesWaitingExtensionReviews { get; }

    /// Hides ended reviews while their Space is locked and releases them as
    /// it goes away. True on Windows, which keeps ended reviews in the core.
    internal bool ProtectsEndedExtensionReviewSpaces { get; }

    #endregion

    #region Constructors

    private DevicePlatform(string name, Func<int, int> warningReleaseLimit, Func<int, int> criticalReleaseLimit,
        bool keepsSetupDraft, bool choosesLook, bool importsBrowsers, bool sharesPagesAcrossWindows,
        Func<LaunchEnvironment, bool> forcesSetup, bool setupHoldsFirstWindow, bool setupShowsOverWindow, bool showcaseOpensStartPage, bool offersAgents,
        IReadOnlyList<string> filterConditions, IReadOnlyList<string> engineConditions,
        IReadOnlyList<DownloadDestination> downloadDestinations, DownloadDestination primaryDownloadDestination,
        ByteSizeStyle byteSizeStyle,
        bool supportsBlankWindows, bool supportsQuickWindows, bool supportsSystemShare, bool supportsTabSharing,
        bool supportsTabTidying, bool supportsMultipleWindows, bool supportsSplitView, bool offersSplitInSiteControls,
        bool supportsMenuBar, bool supportsMenuSelectionActions, bool supportsCompactHeaderActions, bool supportsDeveloperTools,
        bool supportsDeveloperToolbar, bool supportsPageCapture, bool supportsHardReload, bool supportsMultipleEngines,
        bool supportsHomeScreenShortcuts, bool supportsCollapsibleToolbar, bool supportsPrivateWindows, bool supportsLocalFiles,
        bool supportsElementBlocking, bool supportsPdfExport, bool supportsWebArchiveExport, bool supportsPrinting,
        bool supportsPageQrCode, bool supportsExtensionPopupCycling, bool supportsExtensionSidePanels,
        bool supportsShortcutCustomization, bool supportsCloudSync, bool supportsAutofill, bool supportsFeatureFlags,
        bool listsSpacesInSettings, bool supportsStartingOnNewTab, bool supportsCompactFloatingSidebar,
        bool supportsPageTranslation, bool supportsSpellChecking, bool supportsPictureInPictureWindow,
        bool supportsQuitConfirmation, bool supportsSeparatePinnedTabClose, bool supportsFaviconReturnToSavedUrl,
        bool supportsSplitFocusFollowingPointer, bool supportsRecentTabSwitcher, bool supportsSidebarWidgets,
        bool supportsDraggingLinksToPeek, bool supportsDimmingBehindPeek, bool supportsSizingPeek, bool supportsSamplePeek,
        bool hasCommandKey, bool supportsSoftwareUpdates, bool supportsReleaseNotes, bool supportsManualSetupEntry,
        bool supportsDataPortability, bool supportsPasteAndGo, bool supportsEditingSearchProviders,
        bool offersQuickWindowPaletteOpening, bool offersSplitPaletteOpening, bool supportsPagePerformanceSettings,
        bool drawsLookAndFeelPreview, bool offersDesktopWindowChoices, bool revealsSidebarOnSpaceShortcut,
        bool drawsSurfaceMaterial, bool shapesSidebarCorners, bool drawsTabColorTreatments, bool drawsTabStatusStyles,
        bool stylesAddressField, bool offersCopyUrlButton, bool stylesFoldersAndGroups, bool holdsToPreviewTabs,
        bool changesAppIcon, bool startsPagesAtDefaultZoom, bool keepsSplitProportions, bool publishesSiteControlDocuments,
        Func<bool, PromptLabel> signInScope, PromptLabel? downloadMarking, bool refusesStrandedPagePrompts,
        bool answersPromptsOnlyThroughWindows, bool requiresDownloadDestinationFilename,
        bool answersDownloadDestinationsAcrossSpaces, bool requiresOwningWindowToCancelPromptedDownloads,
        bool keepsEndedExtensionReviews, bool listsExtensionReviewsAcrossSpaces, bool describesPermissionDismissal,
        bool showsFullPermissionOrigins,
        bool asksWhereToSaveDownloads, bool choosesSpaceDownloadFolder, bool listsSystemPermissions,
        bool resetsUpdateChannelWhenRepackaged, bool refusesOlderDisplayedUpdate,
        DefaultBrowserRequest defaultBrowserRequest,
        bool usesOptionKey, bool usesTouchGuide, bool dragsSplitCards, bool honorsOneTimePermissionDenials,
        bool prioritizesWaitingExtensionReviews, bool protectsEndedExtensionReviewSpaces) {
        Name = name;
        PublishesSiteControlDocuments = publishesSiteControlDocuments;
        KeepsSetupDraft = keepsSetupDraft;
        ChoosesLook = choosesLook;
        ImportsBrowsers = importsBrowsers;
        SharesPagesAcrossWindows = sharesPagesAcrossWindows;
        SetupHoldsFirstWindow = setupHoldsFirstWindow;
        SetupShowsOverWindow = setupShowsOverWindow;
        ShowcaseOpensStartPage = showcaseOpensStartPage;
        OffersAgents = offersAgents;
        FilterConditions = filterConditions;
        EngineConditions = engineConditions;
        DownloadDestinations = downloadDestinations;
        PrimaryDownloadDestination = primaryDownloadDestination;
        ByteSizeStyle = byteSizeStyle;
        SupportsBlankWindows = supportsBlankWindows;
        SupportsQuickWindows = supportsQuickWindows;
        SupportsSystemShare = supportsSystemShare;
        SupportsTabSharing = supportsTabSharing;
        SupportsTabTidying = supportsTabTidying;
        SupportsMultipleWindows = supportsMultipleWindows;
        SupportsSplitView = supportsSplitView;
        OffersSplitInSiteControls = offersSplitInSiteControls;
        SupportsMenuBar = supportsMenuBar;
        SupportsMenuSelectionActions = supportsMenuSelectionActions;
        SupportsCompactHeaderActions = supportsCompactHeaderActions;
        SupportsDeveloperTools = supportsDeveloperTools;
        SupportsDeveloperToolbar = supportsDeveloperToolbar;
        SupportsPageCapture = supportsPageCapture;
        SupportsHardReload = supportsHardReload;
        SupportsMultipleEngines = supportsMultipleEngines;
        SupportsHomeScreenShortcuts = supportsHomeScreenShortcuts;
        SupportsCollapsibleToolbar = supportsCollapsibleToolbar;
        SupportsPrivateWindows = supportsPrivateWindows;
        SupportsLocalFiles = supportsLocalFiles;
        SupportsElementBlocking = supportsElementBlocking;
        SupportsPdfExport = supportsPdfExport;
        SupportsWebArchiveExport = supportsWebArchiveExport;
        SupportsPrinting = supportsPrinting;
        SupportsPageQrCode = supportsPageQrCode;
        SupportsExtensionPopupCycling = supportsExtensionPopupCycling;
        SupportsExtensionSidePanels = supportsExtensionSidePanels;
        SupportsShortcutCustomization = supportsShortcutCustomization;
        SupportsCloudSync = supportsCloudSync;
        SupportsAutofill = supportsAutofill;
        SupportsFeatureFlags = supportsFeatureFlags;
        ListsSpacesInSettings = listsSpacesInSettings;
        SupportsStartingOnNewTab = supportsStartingOnNewTab;
        SupportsCompactFloatingSidebar = supportsCompactFloatingSidebar;
        SupportsPageTranslation = supportsPageTranslation;
        SupportsSpellChecking = supportsSpellChecking;
        SupportsPictureInPictureWindow = supportsPictureInPictureWindow;
        SupportsQuitConfirmation = supportsQuitConfirmation;
        SupportsSeparatePinnedTabClose = supportsSeparatePinnedTabClose;
        SupportsFaviconReturnToSavedUrl = supportsFaviconReturnToSavedUrl;
        SupportsSplitFocusFollowingPointer = supportsSplitFocusFollowingPointer;
        SupportsRecentTabSwitcher = supportsRecentTabSwitcher;
        SupportsSidebarWidgets = supportsSidebarWidgets;
        SupportsDraggingLinksToPeek = supportsDraggingLinksToPeek;
        SupportsDimmingBehindPeek = supportsDimmingBehindPeek;
        SupportsSizingPeek = supportsSizingPeek;
        SupportsSamplePeek = supportsSamplePeek;
        HasCommandKey = hasCommandKey;
        SupportsSoftwareUpdates = supportsSoftwareUpdates;
        SupportsReleaseNotes = supportsReleaseNotes;
        SupportsManualSetupEntry = supportsManualSetupEntry;
        SupportsDataPortability = supportsDataPortability;
        SupportsPasteAndGo = supportsPasteAndGo;
        SupportsEditingSearchProviders = supportsEditingSearchProviders;
        SupportsPagePerformanceSettings = supportsPagePerformanceSettings;
        DrawsLookAndFeelPreview = drawsLookAndFeelPreview;
        OffersDesktopWindowChoices = offersDesktopWindowChoices;
        RevealsSidebarOnSpaceShortcut = revealsSidebarOnSpaceShortcut;
        DrawsSurfaceMaterial = drawsSurfaceMaterial;
        ShapesSidebarCorners = shapesSidebarCorners;
        DrawsTabColorTreatments = drawsTabColorTreatments;
        DrawsTabStatusStyles = drawsTabStatusStyles;
        StylesAddressField = stylesAddressField;
        OffersCopyUrlButton = offersCopyUrlButton;
        StylesFoldersAndGroups = stylesFoldersAndGroups;
        HoldsToPreviewTabs = holdsToPreviewTabs;
        ChangesAppIcon = changesAppIcon;
        StartsPagesAtDefaultZoom = startsPagesAtDefaultZoom;
        this.forcesSetup = forcesSetup;
        releaseLimits = new Dictionary<MemoryPressureLevel, Func<int, int>> {
            [MemoryPressureLevel.Warning] = warningReleaseLimit,
            [MemoryPressureLevel.Critical] = criticalReleaseLimit
        };
        OffersQuickWindowPaletteOpening = offersQuickWindowPaletteOpening;
        OffersSplitPaletteOpening = offersSplitPaletteOpening;
        KeepsSplitProportions = keepsSplitProportions;
        this.signInScope = signInScope;
        DownloadMarking = downloadMarking;
        RefusesStrandedPagePrompts = refusesStrandedPagePrompts;
        AnswersPromptsOnlyThroughWindows = answersPromptsOnlyThroughWindows;
        RequiresDownloadDestinationFilename = requiresDownloadDestinationFilename;
        AnswersDownloadDestinationsAcrossSpaces = answersDownloadDestinationsAcrossSpaces;
        RequiresOwningWindowToCancelPromptedDownloads = requiresOwningWindowToCancelPromptedDownloads;
        KeepsEndedExtensionReviews = keepsEndedExtensionReviews;
        ListsExtensionReviewsAcrossSpaces = listsExtensionReviewsAcrossSpaces;
        DescribesPermissionDismissal = describesPermissionDismissal;
        ShowsFullPermissionOrigins = showsFullPermissionOrigins;
        AsksWhereToSaveDownloads = asksWhereToSaveDownloads;
        ChoosesSpaceDownloadFolder = choosesSpaceDownloadFolder;
        ListsSystemPermissions = listsSystemPermissions;
        ResetsUpdateChannelWhenRepackaged = resetsUpdateChannelWhenRepackaged;
        RefusesOlderDisplayedUpdate = refusesOlderDisplayedUpdate;
        DefaultBrowserRequest = defaultBrowserRequest;
        UsesOptionKey = usesOptionKey;
        UsesTouchGuide = usesTouchGuide;
        DragsSplitCards = dragsSplitCards;
        HonorsOneTimePermissionDenials = honorsOneTimePermissionDenials;
        PrioritizesWaitingExtensionReviews = prioritizesWaitingExtensionReviews;
        ProtectsEndedExtensionReviewSpaces = protectsEndedExtensionReviewSpaces;
    }

    #endregion

    #region Actions - Lookup

    public static DevicePlatform? Named(string? name) => All.FirstOrDefault(platform => platform.Name == name);

    #endregion

    #region Actions - Prompts

    /// What a sign-in over a `secure` connection or not says about whose
    /// sign-in it is.
    internal PromptLabel SignInScope(bool secure) => signInScope(secure);

    /// Whose sign-in it is where Crest keeps sign-ins, as the Mac's
    /// `BrowserDialogPresenter.authenticationMessage` says it: Crest saves one
    /// only from a secure connection.
    private static PromptLabel KeptSignInScope(bool secure) => secure ? PromptLabel.SignInKept : PromptLabel.SignInNotKept;

    #endregion

    #region Actions - Setup

    /// Whether `environment` forces first-run setup on this platform, whatever
    /// the device completed.
    internal bool ForcesSetup(LaunchEnvironment environment) {
        ArgumentNullException.ThrowIfNull(environment);
        return forcesSetup(environment);
    }

    #endregion

    #region Actions - Memory pressure

    /// How many of `eligiblePageCount` pages pressure at `level` may take back.
    public int ReleaseLimit(MemoryPressureLevel level, int eligiblePageCount) => releaseLimits[level](eligiblePageCount);

    #endregion
}
