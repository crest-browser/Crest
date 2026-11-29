// #region Types

/** What the interface asks of its window (`DesktopBridge::Answer` `"window"`). */
export type ShellWindowAction = (typeof ShellWindowCommand.actions)[number]["name"];

// #endregion

/**
 * A window operation handled by `DesktopBridge::Answer` (`"window"`): the
 * parameterless actions exposed as `ShellWindowAction` plus the saved-window
 * operations (`adopt`, `open`, `focus`).
 */
export class ShellWindowCommand<Name extends string = string> {
    // #region Static Variables

    public static readonly minimize = new ShellWindowCommand("minimize");
    public static readonly maximize = new ShellWindowCommand("maximize");
    public static readonly openNew = new ShellWindowCommand("new");
    /** Asks the window to close, as Alt+F4 does; the interface hears `onCloseRequested`. */
    public static readonly requestClose = new ShellWindowCommand("requestClose");
    /** Closes the window once the interface has told the core. */
    public static readonly close = new ShellWindowCommand("close");
    public static readonly adopt = new ShellWindowCommand("adopt");
    public static readonly reopen = new ShellWindowCommand("open");
    public static readonly focus = new ShellWindowCommand("focus");

    /** The parameterless window actions accepted by `ShellTransport.window`. */
    public static readonly actions = [
        ShellWindowCommand.minimize,
        ShellWindowCommand.maximize,
        ShellWindowCommand.openNew,
        ShellWindowCommand.requestClose,
        ShellWindowCommand.close,
    ] as const;

    /** Every window command the shell bridge understands. */
    public static readonly all: readonly ShellWindowCommand[] = [
        ...ShellWindowCommand.actions,
        ShellWindowCommand.adopt,
        ShellWindowCommand.reopen,
        ShellWindowCommand.focus,
    ];

    // #endregion

    // #region Variables

    /** The wire spelling sent to `DesktopBridge::Answer` under `"window"`. */
    public readonly name: Name;

    // #endregion

    // #region Constructors

    private constructor(name: Name) {
        this.name = name;
    }

    // #endregion
}
