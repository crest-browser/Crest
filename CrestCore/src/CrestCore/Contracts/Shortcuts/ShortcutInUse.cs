using CrestCore.Application;

namespace CrestCore.Contracts;

/// Other offered commands answer to the keys already, or none does and the
/// platform has them for `Fixed`, which gives way once the person agrees.
public sealed record ShortcutInUse(IReadOnlyList<BrowserCommand> Commands, FixedShortcut? Fixed) : ShortcutIssue {
    #region Actions - Settings

    internal override ShortcutQuestion Ask(ShortcutEdit edit, Device device, IReadOnlyList<KeyCap> caps) =>
        new(edit.Subject.Recording, caps, new SettingsLabelNamedText(SettingsLabel.UsedBy, Holders()),
            new SettingsLabelText(SettingsLabel.ReplaceKeys), edit with { ConfirmedRevision = device.ShortcutRevision });

    /// Several numbers of the same target appear as one row in the question.
    private SettingsText Holders() {
        if (Fixed is not null) return new SettingsFixedShortcutText(Fixed);
        var grouped = Commands.Where(command => command.Selects is not null)
            .GroupBy(command => command.Selects!).Where(group => group.Count() > 1).Select(group => group.Key).ToHashSet();
        SettingsText Title(BrowserCommand command) => command.Selects is { } target && grouped.Contains(target)
            ? new SettingsShortcutNumbersText(target) : new SettingsCommandText(command);
        return new SettingsJoinedText(TextJoinStyle.Conjunction, [.. Commands.Select(Title).Distinct()]);
    }

    #endregion
}
