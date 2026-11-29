// #region Types

/** What an engine notice says it is, as the Mac's `EngineNoticeKind` does. */
export type ShellNoticeKind = (typeof ShellEngineNoticeKind.all)[number]["name"];

// #endregion

/** The kind of toast `ShowEngineNotice` (`crest_desktop_host.cc`) forwards to the window. */
export class ShellEngineNoticeKind<Name extends string = string> {
    // #region Static Variables

    /** A copied-link notice. */
    public static readonly link = new ShellEngineNoticeKind("link");

    /** A general confirmation notice. */
    public static readonly confirmation = new ShellEngineNoticeKind("confirmation");

    /** Every engine notice kind the shell forwards. */
    public static readonly all = [ShellEngineNoticeKind.link, ShellEngineNoticeKind.confirmation] as const;

    // #endregion

    // #region Variables

    /** The wire spelling passed by `crestEngineNotice`. */
    public readonly name: Name;

    // #endregion

    // #region Constructors

    private constructor(name: Name) {
        this.name = name;
    }

    // #endregion
}
