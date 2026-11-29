// #region Types

/** What a fetch is for: a filter list the core asked for, or the search engine's suggestions for what was typed. */
export type ShellFetchPurpose = (typeof ShellFetchKind.all)[number]["name"];

// #endregion

/**
 * The network policy category `DesktopBridge::FetchText` enforces for an
 * interface-initiated HTTPS fetch (`crest_desktop_ui.cc`).
 */
export class ShellFetchKind<Name extends string = string> {
    // #region Static Variables

    /** A filter list downloaded for ad blocking or Super Copy. */
    public static readonly filterList = new ShellFetchKind("filterList");

    /** Search suggestions requested for what the person typed in the command palette. */
    public static readonly searchSuggestions = new ShellFetchKind("searchSuggestions");

    /** Every fetch purpose accepted by the shell bridge. */
    public static readonly all = [ShellFetchKind.filterList, ShellFetchKind.searchSuggestions] as const;

    // #endregion

    // #region Variables

    /** The wire spelling `DesktopBridge::FetchText` matches on. */
    public readonly name: Name;

    // #endregion

    // #region Constructors

    private constructor(name: Name) {
        this.name = name;
    }

    // #endregion
}
