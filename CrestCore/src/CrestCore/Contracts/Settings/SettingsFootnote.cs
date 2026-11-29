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

    public static IReadOnlyList<SettingsFootnote> All { get; } =
        [SpellingAppliesAfterRestart, LocalPages, TranslationLanguagesInSystemSettings, TranslationLanguagesInTranslateApp];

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
