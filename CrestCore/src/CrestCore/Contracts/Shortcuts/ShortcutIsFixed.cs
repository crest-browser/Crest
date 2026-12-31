using CrestCore.Application;

namespace CrestCore.Contracts;

/// The platform keeps the keys for `Shortcut`, so no command can have them.
public sealed record ShortcutIsFixed(FixedShortcut Shortcut) : ShortcutIssue {
    #region Actions - Settings

    internal override ShortcutQuestion Ask(ShortcutEdit edit, Device device, IReadOnlyList<KeyCap> caps) =>
        edit.Retry(caps, new SettingsLabelNamedText(SettingsLabel.KeptFor, new SettingsFixedShortcutText(Shortcut)));

    #endregion
}
