using CrestCore.Application;

namespace CrestCore.Contracts;

/// What resetting `Command`'s shortcut does: a commit that puts it back on its
/// defaults, at once or, while another command holds its default keys, once
/// the person confirms taking them.
public sealed record CheckShortcutReset(BrowserCommand Command) : Query<SettingsCommit> {
    #region Actions - Answering

    internal override SettingsCommit Answer(CrestApp app) =>
        app.Device.CheckShortcutReset(Command, Engines.OfferedCommands(app.RegisteredEngines(), app.Device.Platform));

    #endregion
}
