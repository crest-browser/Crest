using CrestCore.Contracts;

namespace CrestCore.Domain;

/// The person's shortcut choices on this device: for each command's stored
/// name, the chord they gave it, or null when they left it without one, who
/// answers its keys while a focused page uses them too, and whether holding
/// them repeats it. A choice for a command this build does not know is carried
/// through, and one equal to the command's default is never kept.
///
/// `offered` is the ordered set of commands this device shows anywhere; only
/// they can hold or lose a chord. A chord the person gave a command always
/// beats a default, so a default added later never takes keys they chose; it
/// comes back once they give the chord up. Values are immutable: every change
/// answers a new one.
public sealed partial class ShortcutOverrides {
    #region Static Variables

    public const int MaximumOverrides = 256;
    public const int MaximumCommandLength = 64;

    public static readonly ShortcutOverrides None = new(Empty<ShortcutChord?>(), Empty<ShortcutPreference>(), Empty<bool>());

    #endregion

    #region Variables

    private readonly SortedDictionary<string, ShortcutChord?> chords;
    private readonly SortedDictionary<string, ShortcutPreference> preferences;
    private readonly SortedDictionary<string, bool> repeats;

    /// Every chord choice, by command name in ordinal order.
    public IEnumerable<KeyValuePair<string, ShortcutChord?>> Chords => chords;

    /// Every preference choice, by command name in ordinal order.
    public IEnumerable<KeyValuePair<string, ShortcutPreference>> Preferences => preferences;

    /// Every choice of whether holding the keys repeats the command, by command
    /// name in ordinal order.
    public IEnumerable<KeyValuePair<string, bool>> Repeats => repeats;

    /// Whether the person changed any shortcut, including one this device does not offer.
    public bool IsCustomized => chords.Count > 0 || preferences.Count > 0 || repeats.Count > 0;

    #endregion

    #region Constructors

    private ShortcutOverrides(SortedDictionary<string, ShortcutChord?> chords, SortedDictionary<string, ShortcutPreference> preferences,
        SortedDictionary<string, bool> repeats) {
        this.chords = chords;
        this.preferences = preferences;
        this.repeats = repeats;
    }

    /// The choices `stored`, `preferred` and `repeating` name, the first for
    /// each command name, leaving out names no command could have and anything
    /// past the limit.
    public static ShortcutOverrides Restore(IEnumerable<KeyValuePair<string, ShortcutChord?>> stored,
        IEnumerable<KeyValuePair<string, ShortcutPreference>>? preferred = null,
        IEnumerable<KeyValuePair<string, bool>>? repeating = null) {
        ArgumentNullException.ThrowIfNull(stored);
        return new(Kept(stored), Kept(preferred ?? []), Kept(repeating ?? []));
    }

    private static SortedDictionary<string, T> Empty<T>() => new(StringComparer.Ordinal);

    private static SortedDictionary<string, T> Kept<T>(IEnumerable<KeyValuePair<string, T>> stored) {
        var kept = Empty<T>();
        foreach (var (command, choice) in stored) {
            if (kept.Count >= MaximumOverrides) break;
            if (command.Length is 0 or > MaximumCommandLength) continue;
            kept.TryAdd(command, choice);
        }
        return kept;
    }

    #endregion

    #region Actions - Resolution

    /// Each offered command's keys and how they behave now, in `offered` order.
    public IReadOnlyList<ShortcutBinding> Bindings(IReadOnlyList<BrowserCommand> offered, DevicePlatform platform) =>
        [.. offered.Select(command => Binding(command, offered, platform))];

    /// A command bound to text editing keys leaves them to the page and the
    /// field, whatever it prefers, so it has no preference to choose.
    private ShortcutBinding Binding(BrowserCommand command, IReadOnlyList<BrowserCommand> offered, DevicePlatform platform) {
        var chord = Effective(command, offered, platform);
        bool editsText = chord?.EditsText == true;
        bool chooses = !command.IsReservedFromPages && !editsText;
        var preference = editsText ? ShortcutPreference.PreferWebsite
            : chooses ? preferences.GetValueOrDefault(command.Name) ?? command.DefaultPreference : command.DefaultPreference;
        return new(command, chord?.Keys, Caps(chord, platform), Alternates(command, chord, offered, platform),
            Caps(Default(command, platform), platform), chords.ContainsKey(command.Name) ? null : Taker(command, offered, platform),
            IsCustomizing(command), preference, chooses, editsText, repeats.GetValueOrDefault(command.Name, command.RepeatsWhileHeld));
    }

    /// The other chords `command` answers to while `chord`, the one it holds,
    /// is its default: those no other offered command holds.
    private IReadOnlyList<ShortcutAlternate> Alternates(BrowserCommand command, ShortcutChord? chord, IReadOnlyList<BrowserCommand> offered,
        DevicePlatform platform) => chord is null || chord != Default(command, platform) ? [] : [
        .. command.AlternateShortcuts.Where(alternate => alternate.Platform == platform
            && Holders(ShortcutChord.Of(alternate.Keys), command, offered, platform).Count == 0)
            .Select(alternate => new ShortcutAlternate(alternate.Keys, KeyCap.Of(alternate.Keys, platform)))
    ];

    private static IReadOnlyList<KeyCap> Caps(ShortcutChord? chord, DevicePlatform platform) =>
        chord is null ? [] : KeyCap.Of(chord.Keys, platform);

    /// The chord `command` answers to now: the person's own, or its default
    /// unless the person gave that to another command.
    public ShortcutChord? Effective(BrowserCommand command, IReadOnlyList<BrowserCommand> offered, DevicePlatform platform) {
        ArgumentNullException.ThrowIfNull(command);
        ArgumentNullException.ThrowIfNull(offered);
        if (chords.TryGetValue(command.Name, out var custom)) return custom;
        return Taker(command, offered, platform) is null ? Default(command, platform) : null;
    }

    /// The other offered commands that answer to `command`'s default chord now.
    public IReadOnlyList<BrowserCommand> DefaultHolders(BrowserCommand command, IReadOnlyList<BrowserCommand> offered,
        DevicePlatform platform) => Default(command, platform) is { } chord ? Holders(chord, command, offered, platform) : [];

    /// The other offered command the person gave `command`'s default chord to,
    /// or null while the default is free.
    private BrowserCommand? Taker(BrowserCommand command, IReadOnlyList<BrowserCommand> offered, DevicePlatform platform) =>
        Default(command, platform) is not { } chord ? null : offered.FirstOrDefault(other =>
            other != command && chords.TryGetValue(other.Name, out var taken) && taken == chord);

    /// The chord Crest gives `command` on `platform`, if any.
    internal static ShortcutChord? Default(BrowserCommand command, DevicePlatform platform) =>
        command.DefaultShortcut(platform) is { } fallback ? ShortcutChord.Of(fallback.Keys) : null;

    /// Whether the person made any choice for `command`.
    private bool IsCustomizing(BrowserCommand command) =>
        chords.ContainsKey(command.Name) || preferences.ContainsKey(command.Name) || repeats.ContainsKey(command.Name);

    /// The other offered commands that answer to `chord` now.
    public IReadOnlyList<BrowserCommand> Holders(ShortcutChord chord, BrowserCommand command, IReadOnlyList<BrowserCommand> offered,
        DevicePlatform platform) =>
        [.. offered.Where(other => other != command && Effective(other, offered, platform) == chord)];

    #endregion

    #region Actions - Fixed keys

    /// The keys `platform` keeps for itself, each as it stands now: without
    /// any where it gives them to an offered command that holds them.
    public IReadOnlyList<FixedShortcutBinding> Fixed(IReadOnlyList<BrowserCommand> offered, DevicePlatform platform) => [
        .. FixedShortcut.All.Select(shortcut => (Shortcut: shortcut, Keys: shortcut.Keys(platform))).Where(kept => kept.Keys is not null)
            .Select(kept => {
                var taker = kept.Shortcut.GivesWay
                    ? offered.FirstOrDefault(command => Effective(command, offered, platform) == ShortcutChord.Of(kept.Keys!)) : null;
                return new FixedShortcutBinding(kept.Shortcut, taker is null ? KeyCap.Of(kept.Keys!, platform) : [], taker);
            })
    ];

    #endregion

    #region Actions - Changes

    /// `command` answering to `chord`. Throws `Rejected` with `ShortcutInUse`
    /// naming every other offered command that answers to it.
    public ShortcutOverrides Assigning(BrowserCommand command, ShortcutChord chord, IReadOnlyList<BrowserCommand> offered,
        DevicePlatform platform) {
        var holders = Holders(chord, command, offered, platform);
        if (holders.Count > 0) throw new Rejected(new ShortcutInUse(holders));
        return Setting(command, chord, platform);
    }

    /// `command` answering to `chord`, which every other offered command that
    /// answered to it gives up.
    public ShortcutOverrides Reassigning(BrowserCommand command, ShortcutChord chord, IReadOnlyList<BrowserCommand> offered,
        DevicePlatform platform) {
        var revised = this;
        foreach (var holder in Holders(chord, command, offered, platform)) revised = revised.Setting(holder, null, platform);
        return revised.Setting(command, chord, platform);
    }

    /// `command` answering to no chord.
    public ShortcutOverrides Unassigning(BrowserCommand command, DevicePlatform platform) => Setting(command, null, platform);

    /// The choices with each chord that holds Shift and the symbol one of
    /// `digits` types under it named by that digit instead, as the catalog
    /// names ⇧⌘2. A chord whose digit the person gave another offered command
    /// keeps its symbol, so nothing they chose loses its keys.
    public ShortcutOverrides ReadingShiftedDigits(IReadOnlyList<ShiftedDigit> digits, IReadOnlyList<BrowserCommand> offered,
        DevicePlatform platform) {
        ArgumentNullException.ThrowIfNull(digits);
        var revised = this;
        foreach (var (name, chord) in chords) {
            if (chord is not { IsSpecial: false } held || (held.Modifiers & ShortcutChord.Shift) == 0
                || digits.FirstOrDefault(digit => digit.Symbol == held.Key) is not { } shifted) continue;
            var renamed = ShortcutChord.Character(shifted.Digit, held.Modifiers);
            if (BrowserCommand.Named(name) is not { } command) {
                revised = revised.Replacing(name, renamed);
                continue;
            }
            var candidate = revised.Setting(command, renamed, platform);
            if (candidate.Holders(renamed, command, offered, platform).Count == 0) revised = candidate;
        }
        return revised;
    }

    /// `command` back on its defaults. Throws `Rejected` with `ShortcutInUse`
    /// naming every other offered command that answers to its default chord.
    public ShortcutOverrides Resetting(BrowserCommand command, IReadOnlyList<BrowserCommand> offered, DevicePlatform platform) {
        var holders = DefaultHolders(command, offered, platform);
        if (holders.Count > 0) throw new Rejected(new ShortcutInUse(holders));
        return Forgetting(command);
    }

    /// `command` back on its defaults, its chord with them, which every other
    /// offered command that answered to it gives up.
    public ShortcutOverrides Reclaiming(BrowserCommand command, IReadOnlyList<BrowserCommand> offered, DevicePlatform platform) {
        var revised = this;
        foreach (var holder in DefaultHolders(command, offered, platform)) revised = revised.Setting(holder, null, platform);
        return revised.Forgetting(command);
    }

    /// The choices with none for `command`.
    private ShortcutOverrides Forgetting(BrowserCommand command) =>
        IsCustomizing(command) ? new(Without(chords, command), Without(preferences, command), Without(repeats, command)) : this;

    private static SortedDictionary<string, T> Without<T>(SortedDictionary<string, T> choices, BrowserCommand command) {
        var revised = new SortedDictionary<string, T>(choices, StringComparer.Ordinal);
        revised.Remove(command.Name);
        return revised;
    }

    /// The choices with `choice` for `command`, or without one where it is the
    /// command's `standard`.
    private static SortedDictionary<string, T> With<T>(SortedDictionary<string, T> choices, BrowserCommand command, T choice, T standard) {
        var revised = Without(choices, command);
        if (!EqualityComparer<T>.Default.Equals(choice, standard)) revised[command.Name] = choice;
        return revised;
    }

    /// `preference` answering `command`'s keys while a focused page uses them
    /// too; one equal to its default is no choice at all. A command reserved
    /// from pages keeps its own.
    public ShortcutOverrides Preferring(BrowserCommand command, ShortcutPreference preference) {
        ArgumentNullException.ThrowIfNull(command);
        ArgumentNullException.ThrowIfNull(preference);
        if (command.IsReservedFromPages) return this;
        return new(chords, With(preferences, command, preference, command.DefaultPreference), repeats);
    }

    /// Holding `command`'s keys repeating it, or running it once; what the
    /// command does by default is no choice at all.
    public ShortcutOverrides Repeating(BrowserCommand command, bool repeatsWhileHeld) {
        ArgumentNullException.ThrowIfNull(command);
        return new(chords, preferences, With(repeats, command, repeatsWhileHeld, command.RepeatsWhileHeld));
    }

    /// The choices with `chord` for the command stored as `name`, which this
    /// build does not know.
    private ShortcutOverrides Replacing(string name, ShortcutChord chord) =>
        new(new SortedDictionary<string, ShortcutChord?>(chords, StringComparer.Ordinal) { [name] = chord }, preferences, repeats);

    /// The choices with `chord` for `command`; one equal to its default is
    /// no choice at all.
    private ShortcutOverrides Setting(BrowserCommand command, ShortcutChord? chord, DevicePlatform platform) {
        ArgumentNullException.ThrowIfNull(command);
        ArgumentNullException.ThrowIfNull(platform);
        return new(With(chords, command, chord, Default(command, platform)), preferences, repeats);
    }

    #endregion

    #region Actions - Equality

    /// Whether `other` holds the same choices.
    public bool SameAs(ShortcutOverrides? other) => other is not null && Same(chords, other.chords)
        && Same(preferences, other.preferences) && Same(repeats, other.repeats);

    private static bool Same<T>(SortedDictionary<string, T> choices, SortedDictionary<string, T> other) =>
        choices.Count == other.Count && choices.All(choice => other.TryGetValue(choice.Key, out var value)
            && EqualityComparer<T>.Default.Equals(value, choice.Value));

    #endregion
}
