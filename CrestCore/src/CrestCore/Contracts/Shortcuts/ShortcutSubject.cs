namespace CrestCore.Contracts;

#region Types

/// A row waiting for the keys of its subject. A single number still records
/// in the row that holds all the numbers of its target.
public sealed record ShortcutRecording(string RowId, ShortcutSubject Subject, SettingsText Prompt);

#endregion

/// What receives the keys a person presses. Usually a whole row, sometimes
/// just one of its numbers, selected in the row's menu.
public sealed record ShortcutSubject(BrowserCommand Command, bool AllNumbers) {
    #region Variables

    internal NumberedSelectionTarget? Numbers => AllNumbers ? Command.Selects : null;

    internal ShortcutRecording Recording => new(Command.Selects?.Name ?? Command.Name, this,
        Numbers is not null ? new SettingsLabelText(SettingsLabel.PressNumber)
        : Command.Selects is not null ? new SettingsLabelNamedText(SettingsLabel.KeysFor, new SettingsCommandText(Command))
        : new SettingsLabelText(SettingsLabel.PressKeys));

    internal ShortcutIntent Clearing =>
        Numbers is { } target ? new UnassignNumberedShortcuts(target) : new UnassignShortcut(Command);

    internal ShortcutEdit Reset => new(this, Keys: null, RestoresDefault: true);

    #endregion

    #region Actions - Editing

    internal bool Offered(IReadOnlyList<BrowserCommand> offered) =>
        Command.OffersInShortcuts && offered.Contains(Command) && (!AllNumbers || Numbers is not null);

    /// The digit stands for every offered number, so it must be one of them.
    internal bool Accepts(KeyCombination keys, IReadOnlyList<BrowserCommand> offered) =>
        Numbers is not { } target || !keys.IsSpecialKey && offered.Any(command =>
            command.Selects == target && command.OffersInShortcuts && command.NumberKeys(keys.Modifiers) == keys);

    internal ShortcutIntent Assigning(KeyCombination keys, bool takesKeys) =>
        Numbers is { } target ? new AssignNumberedShortcuts(target, keys.Modifiers, takesKeys)
        : takesKeys ? new ReassignShortcut(Command, keys) : new AssignShortcut(Command, keys);

    internal ShortcutIntent Restoring(bool takesKeys) =>
        Numbers is { } target ? new ResetNumberedShortcuts(target, takesKeys)
        : takesKeys ? new ReclaimShortcut(Command) : new ResetShortcut(Command);

    internal IReadOnlyList<KeyCap> DefaultCaps(ShortcutsChanged shown) => Numbers is { } target
        ? shown.Numbered.Single(row => row.Target == target).DefaultCaps
        : shown.Bindings.Single(binding => binding.Command == Command).DefaultCaps;

    internal SettingsLabel UsableKeys(DevicePlatform platform) => platform.HasCommandKey
        ? Numbers is null ? SettingsLabel.UsableCommandKeys : SettingsLabel.UsableCommandNumbers
        : Numbers is null ? SettingsLabel.UsableShortcutKeys : SettingsLabel.UsableShortcutNumbers;

    #endregion
}
