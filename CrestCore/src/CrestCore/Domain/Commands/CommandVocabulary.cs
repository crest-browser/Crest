using System.Globalization;

using CrestCore.Contracts;

namespace CrestCore.Domain;

/// Every command and key under the names a person reads and the words that
/// find it, made once for a language so a search only reads it.
internal sealed class CommandVocabulary {
    #region Static Variables

    /// The words that find a command without keys.
    private const string Unassigned = "unassigned none no shortcut";

    /// The catalog's own names, which every language is searched by too.
    public static readonly CommandVocabulary English = new(words: null);

    #endregion

    #region Variables

    private readonly Dictionary<BrowserCommand, SearchedCommand> commands;
    private readonly Dictionary<KeyName, string> spoken;
    private readonly Dictionary<FixedShortcut, string> kept;
    private readonly string unassigned;

    /// What the person's language calls each Settings destination.
    public ILookup<string, SettingsWords> Settings { get; }

    /// `command` under its names.
    public SearchedCommand this[BrowserCommand command] => commands[command];

    #endregion

    #region Constructors

    /// The catalog under the names `words` gives it, or under its own.
    public CommandVocabulary(CatalogWords? words) {
        var named = (words?.Commands ?? []).ToLookup(entry => entry.Command);
        var tagged = (words?.Tags ?? []).ToLookup(entry => entry.Tag);
        commands = BrowserCommand.All.ToDictionary(command => command, command => {
            var tags = command.Tags.SelectMany(tag => tagged[tag].Select(words => $"{words.Title} {words.SearchTerms}")
                .Append($"{tag.Title} {tag.SearchTerms}"));
            string own = Joined([command.ShortTitle, command.SearchTerms, .. tags]);
            return named[command].FirstOrDefault() is { } translated
                ? new SearchedCommand(command, translated.Title, translated.SectionTitle,
                    Joined([translated.SearchTerms, command.NumberedTitle, own]), IsTranslated: true)
                : new SearchedCommand(command, command.NumberedTitle, command.Section.Title, own, IsTranslated: false);
        });
        var keys = (words?.Keys ?? []).ToLookup(entry => entry.Key);
        spoken = KeyName.All.ToDictionary(key => key, key =>
            string.Join(' ', [key.SpokenName, .. keys[key].Select(entry => entry.SpokenName)]));
        var fixedTitles = (words?.FixedShortcuts ?? []).ToLookup(entry => entry.Shortcut);
        kept = FixedShortcut.All.ToDictionary(shortcut => shortcut, shortcut =>
            Joined([.. fixedTitles[shortcut].Select(entry => entry.Title), shortcut.Title]));
        unassigned = words is null ? Unassigned : $"{Unassigned} {words.Unassigned}";
        Settings = (words?.Settings ?? []).ToLookup(entry => entry.Destination.Name);
    }

    #endregion

    #region Actions - Searching

    private static string Joined(IEnumerable<string?> texts) => string.Join(' ', texts.Where(text => !string.IsNullOrEmpty(text)));

    /// The commands of `bindings` that `text` finds, by their names, by their
    /// keys as written or read, or by having none, each with the word outside
    /// its title that found it.
    public IReadOnlyList<CommandMatch> Find(string text, IReadOnlyList<ShortcutBinding> bindings, DevicePlatform platform) {
        var query = new PaletteQuery(text);
        List<CommandMatch> found = [];
        foreach (var binding in bindings) {
            var command = this[binding.Command];
            if (Names(query, command)) found.Add(new(binding.Command, query.WordOutside(command.Title, command.Detail)));
            else if (NamesKeys(query, binding.Caps, platform)) found.Add(new(binding.Command, FoundBy: null));
        }
        return found;
    }

    /// Those of `bindings`, the keys the platform keeps, that `text` finds by
    /// what they do or as a command's keys are found.
    public IReadOnlyList<FixedShortcut> Find(string text, IReadOnlyList<FixedShortcutBinding> bindings, DevicePlatform platform) {
        var query = new PaletteQuery(text);
        return [
            .. bindings.Where(binding => query.IsEmpty || !query.IsOneKey && query.Score(kept[binding.Shortcut]) is not null
                || NamesKeys(query, binding.Caps, platform)).Select(binding => binding.Shortcut)
        ];
    }

    /// Whether `query` names `command`. One letter or digit means a key here,
    /// so it names only the command of that number, such as Select Tab 3.
    private static bool Names(PaletteQuery query, SearchedCommand command) => query.IsOneKey
        ? query.Text == command.Command.Number?.ToString(CultureInfo.InvariantCulture)
        : command.Score(query) is not null;

    /// Whether `query` names the keys `caps` show, or their absence, as they
    /// are written or read.
    private bool NamesKeys(PaletteQuery query, IReadOnlyList<KeyCap> caps, DevicePlatform platform) =>
        query.NamesKeys(KeyCap.Written(caps, platform), caps.Count == 0 ? unassigned
            : string.Join(' ', caps.Select(cap => cap.Name is { } name ? spoken[name] : cap.Text)));

    #endregion
}
