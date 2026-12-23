using CrestCore.Application;

namespace CrestCore.Contracts;

/// The commands of the shortcut settings that `Text` finds, by name, by keys
/// or by having none, in the settings' order: all of them while it is empty.
[RefreshedBy(typeof(ShortcutsChanged))]
public sealed record FindShortcuts(string Text) : Query<ShortcutMatches> {
    #region Actions - Answering

    internal override ShortcutMatches Answer(CrestApp app) =>
        app.Device.FindShortcuts(Text, Engines.OfferedCommands(app.RegisteredEngines(), app.Device.Platform));

    #endregion
}
