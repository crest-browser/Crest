using CrestCore.Application;

namespace CrestCore.Contracts;

/// A shortcut rule can explain its refusal to a Settings row.
public abstract record ShortcutIssue : Rejection {
    #region Abstract Methods

    internal abstract ShortcutQuestion Ask(ShortcutEdit edit, Device device, IReadOnlyList<KeyCap> caps);

    #endregion
}
