using CrestCore.Application;

namespace CrestCore.Contracts;

/// Checks what pressing `Keys` for `Command` does: returns a commit to assign
/// or confirm replacing conflicting commands, or a localized validation warning
/// when the keys cannot be bound.
public sealed record CheckShortcutAssignment(BrowserCommand Command, KeyCombination Keys) : Query<ShortcutAssignment> {
    #region Actions - Answering

    internal override ShortcutAssignment Answer(CrestApp app) =>
        app.Device.CheckShortcutAssignment(Command, Keys, Engines.OfferedCommands(app.RegisteredEngines(), app.Device.Platform));

    #endregion
}
