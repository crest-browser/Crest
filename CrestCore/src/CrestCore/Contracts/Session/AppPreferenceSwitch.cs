namespace CrestCore.Contracts;

/// One on-or-off choice of the app's behavior preferences, and where in
/// `AppPreferences` it lives, so a switch in Settings changes that one value
/// and two switches never undo each other. A switch travels as its index in
/// `All`, so `All` is append-only.
public sealed class AppPreferenceSwitch {
    #region Static Variables

    /// A page in another language offers to be translated.
    public static readonly AppPreferenceSwitch OffersTranslation = new(name: "offersTranslation",
        isOn: preferences => preferences.OffersTranslation,
        setting: (preferences, on) => preferences with { OffersTranslation = on });

    /// A page in a language the person chose translates without being asked.
    public static readonly AppPreferenceSwitch AutomaticallyTranslates = new(name: "automaticallyTranslates",
        isOn: preferences => preferences.AutomaticallyTranslates,
        setting: (preferences, on) => preferences with { AutomaticallyTranslates = on });

    /// Pages check spelling as the person types.
    public static readonly AppPreferenceSwitch ChecksSpelling = new(name: "checksSpelling",
        isOn: preferences => preferences.ChecksSpelling, setting: (preferences, on) => preferences with { ChecksSpelling = on });

    /// A playing video floats in picture in picture when the person switches
    /// away from its tab.
    public static readonly AppPreferenceSwitch AutomaticallyEntersPictureInPicture = new(
        name: "automaticallyEntersPictureInPicture", isOn: preferences => preferences.AutomaticallyEntersPictureInPicture,
        setting: (preferences, on) => preferences with { AutomaticallyEntersPictureInPicture = on });

    /// A playing video floats in picture in picture when the person switches
    /// to another app.
    public static readonly AppPreferenceSwitch FloatsVideoOnAppSwitch = new(name: "floatsVideoOnAppSwitch",
        isOn: preferences => preferences.FloatsVideoOnAppSwitch,
        setting: (preferences, on) => preferences with { FloatsVideoOnAppSwitch = on });

    /// A playing video floats in picture in picture when the person moves to
    /// another desktop.
    public static readonly AppPreferenceSwitch FloatsVideoOnDesktopSwitch = new(name: "floatsVideoOnDesktopSwitch",
        isOn: preferences => preferences.FloatsVideoOnDesktopSwitch,
        setting: (preferences, on) => preferences with { FloatsVideoOnDesktopSwitch = on });

    /// A video playing without sound floats too.
    public static readonly AppPreferenceSwitch FloatsMutedVideo = new(name: "floatsMutedVideo",
        isOn: preferences => preferences.FloatsMutedVideo, setting: (preferences, on) => preferences with { FloatsMutedVideo = on });

    /// A floating video returns to its page when its tab is shown again.
    public static readonly AppPreferenceSwitch RedocksVideoOnFocus = new(name: "redocksVideoOnFocus",
        isOn: preferences => preferences.RedocksVideoOnFocus,
        setting: (preferences, on) => preferences with { RedocksVideoOnFocus = on });

    /// A local page opens with the developer toolbar.
    public static readonly AppPreferenceSwitch AutomaticallyShowsDeveloperToolbar = new(
        name: "automaticallyShowsDeveloperToolbar", isOn: preferences => preferences.AutomaticallyShowsDeveloperToolbar,
        setting: (preferences, on) => preferences with { AutomaticallyShowsDeveloperToolbar = on });

    /// Quitting from the keyboard or the Quit menu item asks first.
    public static readonly AppPreferenceSwitch ConfirmsQuit = new(name: "confirmsQuit",
        isOn: preferences => preferences.ConfirmsQuit, setting: (preferences, on) => preferences with { ConfirmsQuit = on });

    /// A new tab opened from a tab in a folder opens in that folder.
    public static readonly AppPreferenceSwitch NewTabsJoinFolder = new(name: "newTabsJoinFolder",
        isOn: preferences => preferences.NewTabsJoinFolder,
        setting: (preferences, on) => preferences with { NewTabsJoinFolder = on });

    /// A saved tab stays in the sidebar when its page is unloaded, rather than
    /// offering to be deleted.
    public static readonly AppPreferenceSwitch UnloadedSavedTabsStay = new(name: "unloadedSavedTabsStay",
        isOn: preferences => preferences.UnloadedSavedTabsStay,
        setting: (preferences, on) => preferences with { UnloadedSavedTabsStay = on });

    /// Clicking a saved tab's favicon returns it to its saved URL.
    public static readonly AppPreferenceSwitch SavedTabFaviconReturnsToSavedUrl = new(
        name: "savedTabFaviconReturnsToSavedUrl", isOn: preferences => preferences.SavedTabFaviconReturnsToSavedUrl,
        setting: (preferences, on) => preferences with { SavedTabFaviconReturnsToSavedUrl = on });

    /// The page of a Split View the pointer moves over takes the focus.
    public static readonly AppPreferenceSwitch SplitFocusFollowsMouse = new(name: "splitFocusFollowsMouse",
        isOn: preferences => preferences.SplitFocusFollowsMouse,
        setting: (preferences, on) => preferences with { SplitFocusFollowsMouse = on });

    /// Holding a Most Recent Tab shortcut shows the recent tabs.
    public static readonly AppPreferenceSwitch ShowsRecentTabs = new(name: "showsRecentTabs",
        isOn: preferences => preferences.ShowsRecentTabs, setting: (preferences, on) => preferences with { ShowsRecentTabs = on });

    public static IReadOnlyList<AppPreferenceSwitch> All { get; } = [
        OffersTranslation, AutomaticallyTranslates, ChecksSpelling, AutomaticallyEntersPictureInPicture, FloatsVideoOnAppSwitch,
        FloatsVideoOnDesktopSwitch, FloatsMutedVideo, RedocksVideoOnFocus, AutomaticallyShowsDeveloperToolbar, ConfirmsQuit,
        NewTabsJoinFolder, UnloadedSavedTabsStay, SavedTabFaviconReturnsToSavedUrl, SplitFocusFollowsMouse, ShowsRecentTabs
    ];

    #endregion

    #region Variables

    public string Name { get; }

    private readonly Func<AppPreferences, bool> isOn;
    private readonly Func<AppPreferences, bool, AppPreferences> setting;

    #endregion

    #region Constructors

    private AppPreferenceSwitch(string name, Func<AppPreferences, bool> isOn, Func<AppPreferences, bool, AppPreferences> setting) {
        Name = name;
        this.isOn = isOn;
        this.setting = setting;
    }

    #endregion

    #region Actions - Lookup

    public static AppPreferenceSwitch? Named(string? name) => All.FirstOrDefault(choice => choice.Name == name);

    #endregion

    #region Actions - Values

    /// Whether `preferences` turn the switch on.
    internal bool IsOn(AppPreferences preferences) => isOn(preferences);

    /// `preferences` with the switch turned on or off.
    internal AppPreferences Setting(AppPreferences preferences, bool on) => setting(preferences, on);

    #endregion
}
