namespace CrestCore.Contracts;

/// How a control should respond to a command. A button set to hide can
/// leave its row while waiting, but an unsupported command stays dimmed.
public sealed class CommandAvailability {
    #region Static Variables

    public static readonly CommandAvailability Ready = new("ready", canRun: true, waits: false);
    public static readonly CommandAvailability Waiting = new("waiting", canRun: false, waits: true);
    public static readonly CommandAvailability Unsupported = new("unsupported", canRun: false, waits: false);

    public static IReadOnlyList<CommandAvailability> All { get; } = [Ready, Waiting, Unsupported];

    #endregion

    #region Variables

    public string Name { get; }
    public bool CanRun { get; }
    public bool Waits { get; }

    #endregion

    #region Constructors

    private CommandAvailability(string name, bool canRun, bool waits) {
        Name = name;
        CanRun = canRun;
        Waits = waits;
    }

    #endregion
}
