namespace CrestCore.Contracts;

/// The note under a group of Settings rows, spelled as the Mac spells it, and
/// the platforms whose group reads it, where the words differ by platform.
/// A footnote travels as its index in `All`, so `All` is append-only.
public sealed class SettingsFootnote {
    #region Static Variables

    public static readonly SettingsFootnote SpellingAppliesAfterRestart = new(name: "spellingAppliesAfterRestart",
        text: "Spelling changes apply after Crest restarts.", platforms: DevicePlatform.All);

    public static readonly SettingsFootnote LocalPages = new(name: "localPages",
        text: "Local pages are localhost, private network addresses, .local, .test and files.", platforms: DevicePlatform.All);

    /// Where the Mac downloads the languages pages translate between.
    public static readonly SettingsFootnote TranslationLanguagesInSystemSettings = new(name: "translationLanguagesInSystemSettings",
        text: "Add languages in System Settings › General › Language & Region.", platforms: [DevicePlatform.Desktop]);

    /// Where iPhone and iPad download the languages pages translate between.
    public static readonly SettingsFootnote TranslationLanguagesInTranslateApp = new(name: "translationLanguagesInTranslateApp",
        text: "Download languages in the Translate app.", platforms: [DevicePlatform.Mobile]);

    /// What the keys do to a clicked link on the Mac, where a link can also be
    /// dragged into Peek.
    public static readonly SettingsFootnote PeekClicksAndDrags = new(name: "peekClicksAndDrags",
        text: "Command-click opens a new tab, or Option-click when Command opens Peek. Hold Option to drag the link itself.",
        platforms: [DevicePlatform.Desktop]);

    /// What the keys do to a clicked link on iPhone and iPad.
    public static readonly SettingsFootnote PeekClicks = new(name: "peekClicks",
        text: "Command-click opens a new tab, or Option-click when Command opens Peek.", platforms: [DevicePlatform.Mobile]);

    /// What the keys do to a clicked link on Windows, whose engine reads Ctrl
    /// where the Mac reads Command and Alt where it reads Option.
    public static readonly SettingsFootnote PeekClicksWithCtrl = new(name: "peekClicksWithCtrl",
        text: "Ctrl-click opens a new tab, or Alt-click when Ctrl opens Peek.", platforms: [DevicePlatform.Windows]);

    public static readonly SettingsFootnote LinkRoutes = new(name: "linkRoutes",
        text: "Routes apply to links from other apps. The first matching route wins.", platforms: DevicePlatform.All);

    public static readonly SettingsFootnote RedditIsPublic = new(name: "redditIsPublic",
        text: "Reddit is public. Leave out private details.", platforms: DevicePlatform.All);

    public static readonly SettingsFootnote DataPortabilityExclusions = new(name: "dataPortabilityExclusions",
        text: "Exports never include passwords, cookies, website data or extensions.", platforms: DevicePlatform.All);

    public static readonly SettingsFootnote DefaultSearchPerDevice = new(name: "defaultSearchPerDevice",
        text: "Each device keeps its own default search. Search suggestions send what you type to the search engine.",
        platforms: DevicePlatform.All);

    /// How the palette's sections move on the Mac, iPhone and iPad, by dragging a row.
    public static readonly SettingsFootnote DragsPaletteSections = new(name: "dragsPaletteSections", text: "Drag to change the order.",
        platforms: [DevicePlatform.Desktop, DevicePlatform.Mobile]);

    /// How the palette's sections move on Windows, by the arrows on each row.
    public static readonly SettingsFootnote MovesPaletteSectionsWithArrows = new(name: "movesPaletteSectionsWithArrows",
        text: "Use the arrows to change the order.", platforms: [DevicePlatform.Windows]);

    public static readonly SettingsFootnote LearnedChoicesStay = new(name: "learnedChoicesStay", text: "Learned choices stay on this device.",
        platforms: DevicePlatform.All);

    public static readonly SettingsFootnote CustomFilterListsSubscribe = new(name: "customFilterListsSubscribe",
        text: "Subscribe to any list by its address. It updates with the built-in lists.", platforms: DevicePlatform.All);

    /// How My Filters explains its syntax on Apple platforms, which offer Block Element.
    public static readonly SettingsFootnote CustomFiltersWithBlockElement = new(name: "customFiltersWithBlockElement",
        text: "One rule per line, as filter lists write them. Block Element adds its rules here.",
        platforms: [DevicePlatform.Desktop, DevicePlatform.Mobile]);

    /// How My Filters explains its syntax on Windows, which does not offer Block Element.
    public static readonly SettingsFootnote CustomFiltersPlain = new(name: "customFiltersPlain",
        text: "One rule per line, as filter lists write them.", platforms: [DevicePlatform.Windows]);

    /// Where Apple platforms turn blocking off for a site.
    public static readonly SettingsFootnote BlockingSitesFromPageMenu = new(name: "blockingSitesFromPageMenu",
        text: "Turn blocking off for a site from its page menu. Ad blocking settings stay on this device.",
        platforms: [DevicePlatform.Desktop, DevicePlatform.Mobile]);

    /// Where Windows turns blocking off for a site.
    public static readonly SettingsFootnote BlockingSitesFromSiteControls = new(name: "blockingSitesFromSiteControls",
        text: "Turn blocking off for a site from its Site Controls. Ad blocking settings stay on this device.",
        platforms: [DevicePlatform.Windows]);

    /// What Super Copy does, under the Address field group that offers it.
    public static readonly SettingsFootnote SuperCopy = new(name: "superCopy",
        text: "With Super Copy, copying or sharing a link leaves out its trackers, using AdGuard's URL Tracking filter. Copying the selected address keeps everything.",
        platforms: DevicePlatform.All);

    /// That Appearance's choices are this device's alone, under Reset All.
    public static readonly SettingsFootnote LookAndFeelStaysOnDevice = new(name: "lookAndFeelStaysOnDevice",
        text: "Applies to every Space on this device. Doesn’t sync.", platforms: DevicePlatform.All);

    public static IReadOnlyList<SettingsFootnote> All { get; } = [
        SpellingAppliesAfterRestart, LocalPages, TranslationLanguagesInSystemSettings, TranslationLanguagesInTranslateApp,
        PeekClicksAndDrags, PeekClicks, PeekClicksWithCtrl, LinkRoutes, RedditIsPublic, DataPortabilityExclusions,
        DefaultSearchPerDevice, DragsPaletteSections, MovesPaletteSectionsWithArrows, LearnedChoicesStay,
        CustomFilterListsSubscribe, CustomFiltersWithBlockElement, CustomFiltersPlain,
        BlockingSitesFromPageMenu, BlockingSitesFromSiteControls, SuperCopy, LookAndFeelStaysOnDevice
    ];

    #endregion

    #region Variables

    public string Name { get; }

    /// The note's words.
    [Localized]
    public string Text { get; }

    /// The platforms whose group reads the note.
    private readonly IReadOnlyList<DevicePlatform> platforms;

    #endregion

    #region Constructors

    private SettingsFootnote(string name, string text, IReadOnlyList<DevicePlatform> platforms) {
        Name = name;
        Text = text;
        this.platforms = platforms;
    }

    #endregion

    #region Actions - Lookup

    public static SettingsFootnote? Named(string? name) => All.FirstOrDefault(footnote => footnote.Name == name);

    /// Whether a group on `platform` reads the note.
    internal bool ReadsOn(DevicePlatform platform) => platforms.Contains(platform);

    #endregion
}
