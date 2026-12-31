namespace CrestCore.Contracts;

/// A shortcut as Settings lists it. System keys have no recorder. A row
/// that differs in behavior alone offers reset without crossing out its keys.
public sealed record ShortcutSettingsRow(string Id, string Symbol, SettingsText Title, SettingsText? Detail,
    IReadOnlyList<KeyCap> Caps, IReadOnlyList<KeyCap> DefaultCaps, IReadOnlyList<ShortcutAlternate> Alternates,
    bool Differs, bool IsCustomized, bool IsLocked, ShortcutRecording? Recording) {
    #region Variables

    [Resolved]
    public bool HasKeys => Caps.Count > 0 || Differs;

    [Resolved]
    public bool ShowsDefault => IsCustomized && (Differs || !Caps.SequenceEqual(DefaultCaps));

    [Resolved]
    public ShortcutEdit? Reset => IsCustomized ? Recording?.Subject.Reset : null;

    #endregion

    #region Actions - Rows

    internal static ShortcutSettingsRow For(CommandMatch match, ShortcutBinding binding) =>
        new(match.Command.Name, match.Command.Symbol, new SettingsCommandText(match.Command), DetailOf(match),
            binding.Caps, binding.DefaultCaps, binding.Alternates, Differs: false, binding.IsCustomized, IsLocked: false,
            new ShortcutSubject(match.Command, AllNumbers: false).Recording);

    internal static ShortcutSettingsRow For(CommandMatch match, NumberedShortcuts numbers) =>
        new(numbers.Target.Name, match.Command.Symbol, new SettingsShortcutNumbersText(numbers.Target), DetailOf(match),
            numbers.Caps, numbers.DefaultCaps, [], numbers.Differs, numbers.IsCustomized, IsLocked: false,
            new ShortcutSubject(match.Command, AllNumbers: true).Recording);

    internal static ShortcutSettingsRow For(FixedShortcutBinding kept) =>
        new(kept.Shortcut.Name, kept.Shortcut.Symbol, new SettingsFixedShortcutText(kept.Shortcut),
            kept.TakenBy is { } command ? new SettingsLabelNamedText(SettingsLabel.UsedBy, new SettingsCommandText(command)) : null,
            kept.Caps, kept.Caps, [], Differs: false, IsCustomized: false, IsLocked: !kept.Shortcut.GivesWay, Recording: null);

    private static SettingsText? DetailOf(CommandMatch match) => match.FoundBy is { } word
        ? new SettingsLabelNamedText(SettingsLabel.FoundByWord, new SettingsLiteralText(word)) : null;

    #endregion
}
