import type { ShellTransport } from "@crest/core-client";

/**
 * The window Crest's Chromium hosts this interface in, which only the shell
 * opens and closes, as the Mac's `BrowserMacWindows` does. A development
 * browser's window is the browser's own, so it does neither.
 */
export class HostWindow {
    // #region Variables

    private readonly shell: ShellTransport | null;

    // #endregion

    // #region Constructors

    public constructor(shell: ShellTransport | null) {
        this.shell = shell;
    }

    // #endregion

    // #region Actions - Windows

    /** Opens another browser window. */
    public openNew(): void {
        void this.shell?.window("new");
    }

    /** Asks the window to close, as Alt+F4 does: the window tells the core before it goes. */
    public requestClose(): void {
        void this.shell?.window("requestClose");
    }

    // #endregion
}
