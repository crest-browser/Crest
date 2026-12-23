using CrestCore.Contracts;

namespace CrestCore.Domain;

public sealed partial class ShortcutOverrides {
    #region Actions - Numbers

    /// The numbered shortcuts of each target `offered` holds commands for, as
    /// one row each.
    public IReadOnlyList<NumberedShortcuts> Numbered(IReadOnlyList<BrowserCommand> offered, DevicePlatform platform) => [
        .. NumberedSelectionTarget.All.Where(target => Members(target, offered).Count > 0)
            .Select(target => Numbered(target, offered, platform))
    ];

    private NumberedShortcuts Numbered(NumberedSelectionTarget target, IReadOnlyList<BrowserCommand> offered, DevicePlatform platform) {
        var members = Members(target, offered);
        var chords = members.Select(member => Effective(member, offered, platform)).ToList();
        var shared = Shared(members, chords);
        return new(target, shared, RangeCaps(members, shared, platform),
            RangeCaps(members, Shared(members, [.. members.Select(member => Default(member, platform))]), platform),
            Differs: shared is null && chords.Exists(chord => chord is not null), members.Any(IsCustomizing));
    }

    /// The modifiers every one of `members` holds with its own digit in
    /// `chords`, or null when they do not.
    private static ShortcutModifiers? Shared(List<BrowserCommand> members, List<ShortcutChord?> chords) =>
        chords[0]?.Keys.Modifiers is { } modifiers
            && members.Zip(chords).All(pair => pair.Second == ShortcutChord.Of(pair.First.NumberKeys(modifiers))) ? modifiers : null;

    /// `modifiers` held with the digits of `members`, which show as one key.
    private static IReadOnlyList<KeyCap> RangeCaps(List<BrowserCommand> members, ShortcutModifiers? modifiers, DevicePlatform platform) {
        if (modifiers is not { } held) return [];
        string range = $"{members[0].NumberKeys(ShortcutModifiers.None).Key}–{members[^1].NumberKeys(ShortcutModifiers.None).Key}";
        return KeyCap.Of(new(range, IsSpecialKey: false, held), platform);
    }

    /// Every number of `target` held with `modifiers`. Throws `Rejected` with
    /// `ShortcutInUse` naming the other offered commands that answer to one of
    /// those chords, unless `takesKeys`, when they give them up.
    public ShortcutOverrides AssigningNumbers(NumberedSelectionTarget target, ShortcutModifiers modifiers, bool takesKeys,
        IReadOnlyList<BrowserCommand> offered, DevicePlatform platform) {
        var chords = Members(target, offered).ToDictionary(member => member, member => {
            var keys = member.NumberKeys(modifiers);
            return ShortcutChord.Usable(keys, platform) ?? throw new Rejected(new InvalidShortcut(keys));
        });
        var revised = Releasing(target, chords.Values, takesKeys, offered, platform);
        foreach (var (member, chord) in chords) revised = revised.Setting(member, chord, platform);
        return revised;
    }

    /// Every number of `target` answering to no chord.
    public ShortcutOverrides UnassigningNumbers(NumberedSelectionTarget target, IReadOnlyList<BrowserCommand> offered,
        DevicePlatform platform) =>
        Members(target, offered).Aggregate(this, (revised, member) => revised.Setting(member, null, platform));

    /// Every number of `target` back on its defaults, taking those keys from
    /// other commands or refusing to as `AssigningNumbers` does.
    public ShortcutOverrides ResettingNumbers(NumberedSelectionTarget target, bool takesKeys, IReadOnlyList<BrowserCommand> offered,
        DevicePlatform platform) {
        var members = Members(target, offered);
        var revised = Releasing(target, members.Select(member => Default(member, platform)).OfType<ShortcutChord>(), takesKeys, offered,
            platform);
        return members.Aggregate(revised, (reset, member) => reset.Forgetting(member));
    }

    /// The choices once no offered command but `target`'s own answers to one
    /// of `chords`, which its holders give up only when `takesKeys`.
    private ShortcutOverrides Releasing(NumberedSelectionTarget target, IEnumerable<ShortcutChord> chords, bool takesKeys,
        IReadOnlyList<BrowserCommand> offered, DevicePlatform platform) {
        var taken = chords.ToHashSet();
        IReadOnlyList<BrowserCommand> holders = [
            .. offered.Where(other => other.Selects != target && Effective(other, offered, platform) is { } chord && taken.Contains(chord))
        ];
        if (holders.Count > 0 && !takesKeys) throw new Rejected(new ShortcutInUse(holders));
        return holders.Aggregate(this, (revised, holder) => revised.Setting(holder, null, platform));
    }

    private static List<BrowserCommand> Members(NumberedSelectionTarget target, IReadOnlyList<BrowserCommand> offered) =>
        [.. offered.Where(command => command.Selects == target).OrderBy(command => command.Number)];

    #endregion
}
