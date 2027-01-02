using CrestCore.Application;

namespace CrestCore.Contracts;

/// A Settings row the platform draws by hand, because what it shows comes from
/// the system or changes faster than a page is asked for: the default browser
/// status, the downloaded translation languages, the picture-in-picture
/// preview, Tidy, the link routes, the palette's sections,
/// the search providers, and Appearance's preview, cards, accent well and app
/// icons. Each platform draws every member
/// through its visitor, so a member added here fails to compile until each
/// platform draws it. A surface travels as its index in `All`, so `All` is
/// append-only.
[HasVisitor]
public sealed class SettingsSurface {
    #region Static Variables

    /// Whether Crest is the default browser, checked again on request, and
    /// the platform's way to make it so.
    public static readonly SettingsSurface DefaultBrowser = new(name: "defaultBrowser");

    /// The languages the system has downloaded, each with the language it
    /// translates into without being asked, and the system's way to download
    /// more.
    public static readonly SettingsSurface TranslationLanguages = new(name: "translationLanguages", opensMacSheet: true);

    /// A picture-in-picture window as this device's appearance draws one.
    public static readonly SettingsSurface PictureInPicturePreview = new(name: "pictureInPicturePreview");

    /// Whether the sidebar offers Tidy, which can be turned on only where the
    /// system's model runs, with what Tidy is downloading or why it cannot run.
    public static readonly SettingsSurface TabTidying = new(name: "tabTidying");

    /// The routes that send matching links from other apps to a Space, each
    /// edited in place, moved or removed, and the way to add one.
    public static readonly SettingsSurface LinkRoutes = new(name: "linkRoutes", permits: (context, edit) =>
        context.CanShowRoutes && (edit is MoveLinkRoute { Offset: 1 or -1 } or RemoveLinkRoute or EditLinkRoute { DestinationSpaceId: null }
        || edit is EditLinkRoute { DestinationSpaceId: { } target } && context.Spaces.Any(space => space.Id == target)
        || edit is AddLinkRoute add && context.Spaces.Any(space => space.Id == add.DestinationSpaceId)));

    /// The running app's icon, name, version and build on About.
    public static readonly SettingsSurface AppIdentity = new(name: "appIdentity");

    /// Software update checks, channel and status on About, where the platform
    /// updates itself.
    public static readonly SettingsSurface SoftwareUpdates = new(name: "softwareUpdates", opensMacSheet: true);

    /// The link to this build's release notes on Crest's site, carrying the
    /// running version and release channel.
    public static readonly SettingsSurface ReleaseNotes = new(name: "releaseNotes");

    /// Importing and exporting browser data and bookmarks on Advanced, with
    /// the platform's file panels and locked-Space gates.
    public static readonly SettingsSurface DataPortability = new(name: "dataPortability", opensMacSheet: true);

    /// The kinds of result the palette shows as sections, in the person's
    /// order, each moved, shown or not, and given how many rows it shows.
    public static readonly SettingsSurface PaletteSections = new(name: "paletteSections", permits: (context, edit) =>
        edit is AppPreferenceIntent preference && preference.WorkspaceId == context.PreferencesWorkspaceId
        && preference is LimitPaletteSource or MovePaletteSection or SetPaletteSourceOffered);

    /// Every search provider by kind, each opened to its shortcuts and options
    /// and edited, and the ways to add one and to restore the built-ins.
    public static readonly SettingsSurface SearchProviders = new(name: "searchProviders", permits: (_, edit) =>
        edit is RemoveSearchProvider or SaveSearchProvider or SetSearchOption or SetSearchProviderEnabled or SetSearchShortcuts
            or ChooseDefaultSearch or ChoosePrivateSearch,
        confirming: (_, edit) => edit is ResetSearchProviders
            ? new SettingsConfirmedCommit(new SettingsLabelText(SettingsLabel.RestoreProvidersQuestion),
                new SettingsLabelText(SettingsLabel.RestoreProvidersMessage), new SettingsLabelText(SettingsLabel.RestoreDefaults),
                IsDestructive: true, edit)
            : null);

    /// Built-in Ads and Trackers filter lists, each with its own switch and failure note.
    public static readonly SettingsSurface AdsAndTrackersFilterLists = Lists("adsAndTrackersFilterLists", FilterListGroup.Ads);

    /// Built-in Regional filter lists, each with its own switch and failure note.
    public static readonly SettingsSurface RegionalFilterLists = Lists("regionalFilterLists", FilterListGroup.Regional);

    /// Built-in Annoyances filter lists, each with its own switch and failure note.
    public static readonly SettingsSurface AnnoyancesFilterLists = Lists("annoyancesFilterLists", FilterListGroup.Annoyances);

    /// When the filter lists were last updated, with the Update Now button.
    public static readonly SettingsSurface FilterListUpdates = new(name: "filterListUpdates", permits: (_, edit) => edit is RefreshFilterLists);

    /// The filter lists the person subscribes to by address, with the field that adds another.
    public static readonly SettingsSurface CustomFilterLists = new(name: "customFilterLists", permits: (context, edit) =>
        edit is AddCustomFilterList add && add.Id != Guid.Empty && !context.FilterLists.CustomLists.Any(state => state.List.Id == add.Id)
        || edit is SetCustomFilterList toggle && context.FilterLists.CustomLists.Any(state => state.List.Id == toggle.Id)
        || edit is RemoveCustomFilterList remove && context.FilterLists.CustomLists.Any(state => state.List.Id == remove.Id));

    /// The person's own filter rules editor, with Revert and Save.
    public static readonly SettingsSurface CustomFilters = new(name: "customFilters", permits: (_, edit) => edit is SetCustomFilters);

    /// The sites where Crest blocks nothing, with search over long lists and a button to turn blocking back on.
    public static readonly SettingsSurface BlockingSites = new(name: "blockingSites", permits: (context, edit) =>
        edit is SetSiteContentBlocking { Blocks: true } enable && context.Offers(enable));

    /// The keyboard shortcuts editor: search, Reset All, and grouped key recorders.
    public static readonly SettingsSurface Shortcuts = new(name: "shortcuts", confirming: (context, edit) =>
        edit is ResetShortcuts ? ReadShortcutSettings.ResetAll(context.HasCustomShortcuts) : null);

    /// The default engine's feature flag surface (WebKit's flag list on the Mac, Chromium's embedded flags page).
    public static readonly SettingsSurface EngineFeatureFlags = new(name: "engineFeatureFlags");

    /// The window Appearance's choices change, beside the form or in each
    /// group where there is no room, where Settings has no live sidebar beside
    /// it.
    public static readonly SettingsSurface LookAndFeelPreview = new(name: "lookAndFeelPreview");

    /// One preview card for each place the windows show a page's address,
    /// the chosen one marked, each choosing its place.
    public static readonly SettingsSurface AddressBarPlacement = new(name: "addressBarPlacement");

    /// One preview card for each layout the window starts from, drawn as this
    /// device would wear it, the one it wears marked, each choosing it.
    public static readonly SettingsSurface WindowLayout = new(name: "windowLayout");

    /// The layouts a touch device keeps, each opening its editor, where its
    /// bar stands and whether the bar leaves while a page scrolls.
    public static readonly SettingsSurface TouchLayout = new(name: "touchLayout");

    /// One small drawing for each way a touch device shows open tabs, the
    /// chosen one marked, each choosing its way.
    public static readonly SettingsSurface OpenTabsLook = new(name: "openTabsLook");

    /// One preview card for each way the Space switcher shows Spaces, the
    /// chosen one marked, each choosing its way.
    public static readonly SettingsSurface SpaceIconDisplay = new(name: "spaceIconDisplay");

    /// Whether tabs and the address field follow each Space's accent, and the
    /// color well that picks the one they wear instead, which keeps its place
    /// while the Space's accent is in charge.
    public static readonly SettingsSurface AppearanceAccent = new(name: "appearanceAccent", permits: (_, edit) => edit is SetAppearanceAccent);

    /// The app's icons to choose from, Crest's and the houses', as the system
    /// draws them.
    public static readonly SettingsSurface AppIcon = new(name: "appIcon", opensMacSheet: true);

    /// Where a Space's downloads land, the platform's folder panel that
    /// chooses another, the way back to the platform's own folder, and why
    /// the last choice failed.
    public static readonly SettingsSurface DownloadLocation = new(name: "downloadLocation", permits: (context, edit) =>
        edit is SetSpaceDownloadFolder choice && choice.SpaceId == context.Space.Id
        && (choice.Folder is null ? context.SpaceDownloads.Folder is not null : context.Platform.Downloads.AcceptsFolderFromSettings));

    /// Whether the device owner must authenticate before a Space shows, as
    /// the switch this device names for its own way of asking, and that the
    /// lock is changing while it does.
    public static readonly SettingsSurface SpaceLock = new(name: "spaceLock");

    /// What the operating system lets Crest reach, each with the way to ask
    /// for it or open the system's settings.
    public static readonly SettingsSurface SystemPermissions = new(name: "systemPermissions", opensMacSheet: true);

    /// A Space picked on the page and its privacy, where Spaces have no pages
    /// of their own in Settings.
    public static readonly SettingsSurface ChosenSpacePrivacy = new(name: "chosenSpacePrivacy");

    /// The live extensions registry and its controls for one Space.
    public static readonly SettingsSurface SpaceExtensions = new(name: "spaceExtensions");

    /// Each choice a Space saved for a site, with the menu that allows,
    /// blocks or forgets it, or that it saved none.
    public static readonly SettingsSurface SavedSitePermissions = new(name: "savedSitePermissions");

    /// The sites that keep data in a Space, as the engines list them: a
    /// field that finds one, Remove for each, Remove All, and what a removal
    /// or a listing left out.
    public static readonly SettingsSurface WebsiteData = new(name: "websiteData");

    /// Clearing what a Space browsed: the time range and the categories the
    /// person chooses, Clear, and how the last clearing went.
    public static readonly SettingsSurface ClearBrowsingData = new(name: "clearBrowsingData");

    /// The sites the person names as their own development work, each with
    /// the button that takes it off, and the field that adds another.
    public static readonly SettingsSurface DevelopmentSites = new(name: "developmentSites", permits: (context, edit) =>
        edit is SetDevelopmentSite site && site.WorkspaceId == context.PreferencesWorkspaceId);

    public static IReadOnlyList<SettingsSurface> All { get; } = [
        DefaultBrowser, TranslationLanguages, PictureInPicturePreview, TabTidying, LinkRoutes,
        AppIdentity, SoftwareUpdates, ReleaseNotes, DataPortability, PaletteSections, SearchProviders,
        AdsAndTrackersFilterLists, RegionalFilterLists, AnnoyancesFilterLists, FilterListUpdates,
        CustomFilterLists, CustomFilters, BlockingSites, Shortcuts, EngineFeatureFlags, LookAndFeelPreview,
        AddressBarPlacement, SpaceIconDisplay, AppearanceAccent, AppIcon, DownloadLocation, SpaceLock, SystemPermissions,
        ChosenSpacePrivacy, SpaceExtensions, SavedSitePermissions, WebsiteData, ClearBrowsingData, WindowLayout, TouchLayout, OpenTabsLook,
        DevelopmentSites
    ];

    #endregion

    #region Variables

    private readonly Func<SettingsPageContext, Intent, SettingsCommit?>? offer;
    public string Name { get; }

    /// The Mac opens the system controls in a sheet from the shared form.
    public bool OpensMacSheet { get; }

    /// The built-in lists this surface shows and lets the person change.
    public FilterListGroup? ListGroup { get; }

    #endregion

    #region Constructors

    private SettingsSurface(string name, Func<SettingsPageContext, Intent, bool>? permits = null, bool opensMacSheet = false,
        FilterListGroup? listGroup = null, Func<SettingsPageContext, Intent, SettingsConfirmedCommit?>? confirming = null) {
        offer = permits is null ? confirming : (context, edit) =>
            permits(context, edit) ? new SettingsImmediateCommit(edit) : confirming?.Invoke(context, edit);
        Name = name;
        OpensMacSheet = opensMacSheet;
        ListGroup = listGroup;
    }

    #endregion

    #region Actions - Lookup

    private static SettingsSurface Lists(string name, FilterListGroup group) => new(name, listGroup: group, permits: (context, edit) =>
        edit is SetFilterList choice && choice.List.Group == group && context.FilterLists.Lists.Any(state => state.List == choice.List));

    internal SettingsCommit? Offering(SettingsPageContext context, Intent edit) => offer?.Invoke(context, edit);

    public static SettingsSurface? Named(string? name) => All.FirstOrDefault(surface => surface.Name == name);

    #endregion
}
