// #region Types

/**
 * A transient message over the window's page, as the Mac's BrowserNotice is:
 * it asks nothing of the person, and reports a copy, a refusal or how to run
 * a command. A notice with a `key` can be put away early by that key once
 * what it reports no longer holds.
 */
export interface WindowNotice {
    readonly message: string;
    readonly symbol: string;
    readonly key?: string;
    /** What assistive technology reads where the message alone says too little, such as "Page zoom 125%". */
    readonly accessibilityLabel?: string;
}

export type NoticeEvent = { readonly shows: WindowNotice } | { readonly dismisses: string };

// #endregion

/** The notices posted by this window's interface. */
export class WindowNotices {
    // #region Static Variables

    /** The notice source shared by this window's actions and its notice layer. */
    public static readonly shared = new WindowNotices();

    // #endregion

    // #region Variables

    /** The notice layers listening in this document. */
    private readonly listeners = new Set<(event: NoticeEvent) => void>();

    // #endregion

    // #region Constructors

    /** Creates the document's notice source. */
    private constructor() {}

    // #endregion

    // #region Actions - Notices

    /** Shows `notice`, replacing any notice still showing. */
    public post(notice: WindowNotice): void {
        for (const listener of this.listeners) listener({ shows: notice });
    }

    /** Puts away the notice posted with `key`, if it is the one showing. */
    public dismiss(key: string): void {
        for (const listener of this.listeners) listener({ dismisses: key });
    }

    /** Tells the window's notice layer when an action posts or dismisses a notice. */
    public subscribe(listener: (event: NoticeEvent) => void): () => void {
        this.listeners.add(listener);
        return () => {
            this.listeners.delete(listener);
        };
    }

    /** An action that could not run, with `reason` saying why. */
    public failure(reason: string): WindowNotice {
        return { message: reason, symbol: "exclamationmark.triangle.fill" };
    }

    // #endregion
}
