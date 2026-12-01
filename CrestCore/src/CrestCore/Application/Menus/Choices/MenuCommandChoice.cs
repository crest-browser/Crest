using CrestCore.Application;

namespace CrestCore.Contracts;

/// A row that runs the command `Command`, as `PerformCommand` runs it, in the
/// window and page the choice names.
public sealed record MenuCommandChoice(ShortcutCommand Command) : MenuChoice {
    #region Actions - Menus

    /// The row that runs `command` in the window and page `context` names,
    /// titled as the command names itself in menus, with the keys it answers
    /// to on this device, enabled while the window could run it; or null where
    /// the device or its engines do not offer it.
    internal static MenuRow? Row(CrestApp app, CommandContext context, ShortcutCommand command) =>
        Row(app, context, command, new MenuCommandTitle(command));

    /// The row that runs `command` titled `title`, as `Row` makes it.
    internal static MenuRow? Row(CrestApp app, CommandContext context, ShortcutCommand command, MenuTitle title) {
        var engines = app.RegisteredEngines();
        if (!command.IsOffered(app.Device.Platform, engines.Offered.Contains)) return null;
        var keys = app.Device.ShortcutBinding(command, Engines.OfferedCommands(engines, app.Device.Platform))?.Keys;
        var run = CommandExecution.Create(app, context, new ChangeFeed());
        if (command == ShortcutCommand.ToggleReaderMode && app.Device.Platform.Pages.RequiresReaderFacts) {
            var reader = ReaderModeState.Of(context.PageFacts);
            return new MenuToggleRow(new MenuLiteralTitle(reader.ActionTitle), new SymbolMenuIcon(reader.Symbol),
                new MenuCommandChoice(command), reader.IsActive, reader.CanToggle && run.Allows(command), keys);
        }
        return new MenuActionRow(title, new SymbolMenuIcon(command.Symbol), new MenuCommandChoice(command), run.Allows(command),
            IsDestructive: false, keys, command.IsOptionAlternate);
    }

    #endregion

    #region Actions - Choosing

    internal override void Perform(MenuTurn turn) => turn.Perform(Command);

    #endregion
}
