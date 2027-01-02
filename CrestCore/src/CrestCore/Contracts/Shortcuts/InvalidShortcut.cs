using CrestCore.Application;

namespace CrestCore.Contracts;

/// The keys can never be a shortcut: they hold no supported modifier and are
/// not a function key, so a plain key would never reach the focused text
/// field, or they name no key.
public sealed record InvalidShortcut(KeyCombination Keys) : ShortcutIssue {
    #region Actions - Settings

    internal override ShortcutQuestion Ask(ShortcutEdit edit, Device device, IReadOnlyList<KeyCap> caps) =>
        edit.Invalid(device.Platform);

    #endregion
}
