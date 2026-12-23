using CrestCore.Contracts;
using CrestCore.Domain;

namespace CrestCore.Application;

/// This device's shortcut choices, which the device store keeps. What a
/// choice binds is read on the device's platform, over the commands its
/// default engine offers.
internal sealed partial class Device {
    #region Variables

    private ShortcutOverrides shortcuts = ShortcutOverrides.None;
    internal ShortcutOverrides ShortcutOverrides { get => shortcuts; set => shortcuts = value; }

    #endregion

    #region Actions - Shortcut intents

    /// Runs one shortcut intent over the commands this device offers.
    public void Handle(ShortcutIntent intent, CoreTurn turn) => intent.Apply(this, turn);

    /// Keeps the overrides `revise` makes of the device's own, and publishes
    /// the bindings over the offered commands when any of them changed.
    internal void ReviseShortcuts(CoreTurn turn, Func<ShortcutOverrides, ShortcutOverrides> revise) {
        lock (gate) {
            var revised = revise(shortcuts);
            if (revised.SameAs(shortcuts)) return;
            var before = Shortcuts(turn.Offered);
            shortcuts = revised;
            storage?.EnqueueDevice(Records());
            var after = Shortcuts(turn.Offered);
            if (after.IsCustomized != before.IsCustomized || !after.Bindings.SequenceEqual(before.Bindings)) turn.Changes.Publish(after);
        }
    }

    /// The bindings over `offered` when the commands this device offers
    /// changed from `before`, or null when no binding differs.
    public ShortcutsChanged? ShortcutsAfter(IReadOnlyList<BrowserCommand> before, IReadOnlyList<BrowserCommand> offered) {
        lock (gate) {
            var previous = Shortcuts(before);
            var next = Shortcuts(offered);
            return next.Bindings.SequenceEqual(previous.Bindings) ? null : next;
        }
    }

    /// Every offered command's binding, in `offered` order: the first of two
    /// that hold the same keys runs, as when an earlier release stored one
    /// chord for both. The caller holds the device lock.
    internal ShortcutsChanged Shortcuts(IReadOnlyList<BrowserCommand> offered) =>
        new(shortcuts.Bindings([.. offered.Where(command => command.OffersInShortcuts)], platform), shortcuts.Numbered(offered, platform),
            shortcuts.Fixed(offered, platform), shortcuts.IsCustomized);

    /// The binding for one `command` over `offered`, or null when `command` is
    /// not offered. Takes the device lock.
    internal ShortcutBinding? ShortcutBinding(BrowserCommand command, IReadOnlyList<BrowserCommand> offered) {
        lock (gate) return Shortcuts(offered).Bindings.FirstOrDefault(binding => binding.Command == command);
    }

    /// What pressing `keys` for `command` does: an immediate assign commit, a
    /// confirmation commit when another offered command holds them, or a
    /// validation warning when the keys cannot be bound on this platform.
    internal ShortcutAssignment CheckShortcutAssignment(BrowserCommand command, KeyCombination keys,
        IReadOnlyList<BrowserCommand> offered) {
        ArgumentNullException.ThrowIfNull(command);
        ArgumentNullException.ThrowIfNull(keys);
        ArgumentNullException.ThrowIfNull(offered);
        var invalidMessage = new SettingsLabelText(platform.HasCommandKey
            ? SettingsLabel.InvalidShortcutWithCommand
            : SettingsLabel.InvalidShortcutWithCtrl);
        if (!platform.HasCommandKey && (keys.Modifiers & ShortcutModifiers.Control) != 0)
            return new ShortcutAssignmentRejected(invalidMessage);
        if (ShortcutChord.Usable(keys) is not { } chord) return new ShortcutAssignmentRejected(invalidMessage);
        if (FixedShortcut.Holding(chord, platform) is { GivesWay: false } kept)
            return new ShortcutAssignmentRejected(
                new SettingsLabelPairText(SettingsLabel.ShortcutReservedByCrest, Written(chord), kept.Title));
        IReadOnlyList<BrowserCommand> holders;
        lock (gate) holders = shortcuts.Holders(chord, command, offered, platform);
        return new ShortcutAssignmentAccepted(holders.Count == 0 ? new SettingsImmediateCommit(new AssignShortcut(command, keys))
            : Taking(chord, holders, new ReassignShortcut(command, keys)));
    }

    /// What putting `command` back on its defaults does: at once, or once the
    /// person confirms taking its default keys from the offered commands that
    /// hold them. Takes the device lock.
    internal SettingsCommit CheckShortcutReset(BrowserCommand command, IReadOnlyList<BrowserCommand> offered) {
        IReadOnlyList<BrowserCommand> holders;
        lock (gate) holders = shortcuts.DefaultHolders(command, offered, platform);
        return holders.Count > 0 && ShortcutOverrides.Default(command, platform) is { } chord
            ? Taking(chord, holders, new ReclaimShortcut(command)) : new SettingsImmediateCommit(new ResetShortcut(command));
    }

    /// The question asked before `intent` takes `chord` from `holders`, naming
    /// them.
    private SettingsConfirmedCommit Taking(ShortcutChord chord, IReadOnlyList<BrowserCommand> holders, ShortcutIntent intent) => new(
        new SettingsLabelText(SettingsLabel.ShortcutAlreadyInUse),
        new SettingsLabelPairText(holders.Count == 1 ? SettingsLabel.ShortcutAssignedSingle : SettingsLabel.ShortcutAssignedMultiple,
            Written(chord), string.Join(", ", holders.Select(holder => holder.NumberedTitle))),
        new SettingsLabelText(SettingsLabel.ReplaceExistingShortcut), IsDestructive: false, intent);

    /// `chord` as the platform writes it in text.
    private string Written(ShortcutChord chord) => KeyCap.Written(KeyCap.Of(chord.Keys, platform), platform);

    /// Who answers to `keys` over `offered`. Takes the device lock.
    internal ShortcutHolders ShortcutHolders(KeyCombination keys, IReadOnlyList<BrowserCommand> offered) {
        var caps = KeyCap.Of(keys, platform);
        if (ShortcutChord.Usable(keys) is not { } chord) return new(caps, [], Fixed: null);
        IReadOnlyList<ShortcutBinding> bindings;
        lock (gate) bindings = Shortcuts(offered).Bindings;
        IReadOnlyList<BrowserCommand> Answering(Func<ShortcutBinding, bool> answers) =>
            [.. bindings.Where(answers).Select(binding => binding.Command)];
        bool IsChord(KeyCombination? held) => held is not null && ShortcutChord.Of(held) == chord;
        var holders = Answering(binding => IsChord(binding.Keys));
        if (holders.Count == 0) holders = Answering(binding => binding.Alternates.Any(alternate => IsChord(alternate.Keys)));
        var kept = FixedShortcut.Holding(chord, platform);
        return new(caps, holders, kept is { GivesWay: true } && holders.Count > 0 ? null : kept);
    }

    /// The chord `keys` spell, `InvalidShortcut` for keys that can never be
    /// one, or `ShortcutIsFixed` for keys the platform keeps.
    internal ShortcutChord Chord(KeyCombination keys) {
        var chord = ShortcutChord.Usable(keys) ?? throw new Rejected(new InvalidShortcut(keys));
        return FixedShortcut.Holding(chord, platform) is { GivesWay: false } kept ? throw new Rejected(new ShortcutIsFixed(kept)) : chord;
    }

    #endregion
}
