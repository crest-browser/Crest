using CrestCore.Contracts;

namespace CrestCore.Application;

/// What a menu's command rows, and the menu bar's own, act on: a window and
/// the page it shows, as the commands read them, with the keys every command
/// this device offers answers to. A menu makes one for all of its rows.
internal sealed class CommandMenuSubject {
    #region Variables

    /// The app the rows act in.
    internal CrestApp App { get; }

    /// The commands as they read the window and page.
    internal CommandExecution Commands { get; }

    /// The binding of every command the platform and its engines offer.
    private readonly Dictionary<ShortcutCommand, ShortcutBinding> bindings;
    private readonly CommandContext context;

    #endregion

    #region Constructors

    /// The rows over `context`. Reading them publishes nothing, so the
    /// commands read through a feed no turn publishes.
    internal CommandMenuSubject(CrestApp app, CommandContext context) {
        App = app;
        this.context = context;
        Commands = CommandExecution.Create(new CoreTurn(app, new ChangeFeed()), context);
        var offered = Engines.OfferedCommands(app.RegisteredEngines(), app.Device.Platform);
        lock (app.Device.Gate) bindings = app.Device.Shortcuts(offered).Bindings.ToDictionary(binding => binding.Command);
    }

    #endregion

    #region Actions - Reading

    /// Whether the device offers `command`, by its platform and the engines
    /// registered.
    internal bool Offers(ShortcutCommand command) => bindings.ContainsKey(command);

    #endregion

    #region Actions - Rows

    /// The row that runs `command`, titled as the command names itself in
    /// menus, with the keys it answers to on this device, enabled while the
    /// window could run it; or null where the device does not offer it.
    internal MenuRow? Row(ShortcutCommand command) => Row(command, new MenuCommandTitle(command));

    /// The row that runs `command` titled `title`, as `Row` makes it.
    internal MenuRow? Row(ShortcutCommand command, MenuTitle title) {
        if (!bindings.TryGetValue(command, out var binding)) return null;
        var choice = new MenuCommandChoice(command);
        if (command.PageToggle(App.Device.Platform, context.PageFacts, Commands.ShownPage?.Page) is { } toggle)
            return new MenuToggleRow(new MenuLiteralTitle(toggle.ActionTitle), new SymbolMenuIcon(toggle.Symbol),
                choice, toggle.IsActive, toggle.CanRun && Commands.Allows(command), binding.Keys);
        return new MenuActionRow(title, new SymbolMenuIcon(command.Symbol), choice, Commands.Allows(command),
            IsDestructive: false, binding.Keys, command.IsOptionAlternate);
    }

    #endregion
}
